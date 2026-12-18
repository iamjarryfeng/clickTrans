import Foundation

enum AIError: LocalizedError {
    case missingAPIKey
    case invalidURL(String)
    case server(status: Int, message: String)
    case emptyResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "未配置 API Key，请在「设置」中填写。"
        case .invalidURL(let s):
            return "Base URL 无效：\(s)"
        case .server(let status, let message):
            return "请求失败（HTTP \(status)）：\(message)"
        case .emptyResponse:
            return "模型没有返回内容，请重试。"
        case .transport(let message):
            return "网络错误：\(message)"
        }
    }
}

/// Minimal streaming client for the Anthropic Messages API (also works with
/// Anthropic-compatible endpoints such as DeepSeek's /anthropic endpoint).
final class AIClient {
    static let shared = AIClient()

    private var currentTask: Task<Void, Never>?

    func cancel() {
        currentTask?.cancel()
        currentTask = nil
    }

    @discardableResult
    func stream(
        action: AIAction,
        text: String,
        onDelta: @escaping (String) -> Void,
        onComplete: @escaping (Result<String, Error>) -> Void
    ) -> Task<Void, Never> {
        currentTask?.cancel()
        let config = ConfigManager.shared.config
        let system = PromptBuilder.systemPrompt(for: action, text: text, config: config)

        let task = Task.detached(priority: .userInitiated) { [weak self] in
            let finish: (Result<String, Error>) -> Void = { result in
                DispatchQueue.main.async { onComplete(result) }
            }
            do {
                guard !config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw AIError.missingAPIKey
                }
                var base = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
                while base.hasSuffix("/") { base.removeLast() }
                let endpoint = base.hasSuffix("/v1") ? base + "/messages" : base + "/v1/messages"
                guard let url = URL(string: endpoint) else { throw AIError.invalidURL(config.baseURL) }

                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.timeoutInterval = 90
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
                let host = (url.host ?? "").lowercased()
                if host.contains("anthropic.com") || config.apiKey.hasPrefix("sk-ant-") {
                    request.setValue(config.apiKey, forHTTPHeaderField: "x-api-key")
                } else {
                    request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
                }

                let body: [String: Any] = [
                    "model": config.model,
                    "max_tokens": ConfigManager.shared.effectiveMaxTokens,
                    "stream": true,
                    "system": system,
                    "messages": [
                        ["role": "user", "content": text]
                    ]
                ]
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                let (bytes, response) = try await URLSession.shared.bytes(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw AIError.transport("无效的响应")
                }
                if http.statusCode >= 400 {
                    var raw = ""
                    for try await line in bytes.lines {
                        raw += line
                        if raw.count > 4096 { break }
                    }
                    let message = Self.extractErrorMessage(from: raw) ?? raw
                    throw AIError.server(status: http.statusCode, message: message.isEmpty ? HTTPURLResponse.localizedString(forStatusCode: http.statusCode) : message)
                }

                var full = ""
                for try await line in bytes.lines {
                    try Task.checkCancellation()
                    guard line.hasPrefix("data:") else { continue }
                    let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    if payload.isEmpty || payload == "[DONE]" { continue }
                    guard let data = payload.data(using: .utf8),
                          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                    let type = json["type"] as? String ?? ""
                    if type == "content_block_delta",
                       let delta = json["delta"] as? [String: Any],
                       delta["type"] as? String == "text_delta",
                       let piece = delta["text"] as? String, !piece.isEmpty {
                        full += piece
                        DispatchQueue.main.async { onDelta(piece) }
                    } else if type == "error" {
                        let err = json["error"] as? [String: Any]
                        let msg = err?["message"] as? String ?? "未知错误"
                        throw AIError.server(status: http.statusCode, message: msg)
                    }
                }
                try Task.checkCancellation()
                if full.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw AIError.emptyResponse
                }
                finish(.success(full))
            } catch is CancellationError {
                // Silently ignore: the user closed the popup or started a new request.
            } catch let error as AIError {
                finish(.failure(error))
            } catch {
                if Task.isCancelled { return }
                finish(.failure(AIError.transport(error.localizedDescription)))
            }
            _ = self
        }
        currentTask = task
        return task
    }

    /// Validates unsaved settings from the Settings window by sending a tiny
    /// non-streaming request with the given credentials.
    static func testConnection(
        baseURL: String,
        apiKey: String,
        model: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            completion(.failure(AIError.missingAPIKey))
            return
        }
        var base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = "https://api.anthropic.com" }
        while base.hasSuffix("/") { base.removeLast() }
        let endpoint = base.hasSuffix("/v1") ? base + "/messages" : base + "/v1/messages"
        guard let url = URL(string: endpoint) else {
            completion(.failure(AIError.invalidURL(baseURL)))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        let host = (url.host ?? "").lowercased()
        if host.contains("anthropic.com") || key.hasPrefix("sk-ant-") {
            request.setValue(key, forHTTPHeaderField: "x-api-key")
        } else {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        let modelName = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let body: [String: Any] = [
            "model": modelName.isEmpty ? "claude-opus-5-5" : modelName,
            "max_tokens": 16,
            "messages": [["role": "user", "content": "ping"]],
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        Task.detached(priority: .userInitiated) {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw AIError.transport("无效的响应")
                }
                if http.statusCode >= 400 {
                    let raw = String(data: data, encoding: .utf8) ?? ""
                    let message = Self.extractErrorMessage(from: raw) ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
                    throw AIError.server(status: http.statusCode, message: message)
                }
                let reply = Self.extractReplyText(from: data)
                DispatchQueue.main.async { completion(.success(reply)) }
            } catch let error as AIError {
                DispatchQueue.main.async { completion(.failure(error)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(AIError.transport(error.localizedDescription))) }
            }
        }
    }

    private static func extractReplyText(from data: Data) -> String {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "" }
        if let content = json["content"] as? [[String: Any]] {
            return content.compactMap { $0["text"] as? String }.joined()
        }
        return ""
    }

    private static func extractErrorMessage(from raw: String) -> String? {
        guard let data = raw.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return raw.isEmpty ? nil : String(raw.prefix(300))
        }
        if let err = json["error"] as? [String: Any], let message = err["message"] as? String {
            return message
        }
        if let message = json["message"] as? String { return message }
        return String(raw.prefix(300))
    }
}

func runCLIAction(_ action: AIAction, text: String) -> Never {
    AIClient.shared.stream(action: action, text: text, onDelta: { piece in
        FileHandle.standardOutput.write(Data(piece.utf8))
    }, onComplete: { result in
        switch result {
        case .success:
            print("")
            exit(0)
        case .failure(let error):
            FileHandle.standardError.write(Data(("Error: \(error.localizedDescription)\n").utf8))
            exit(1)
        }
    })
    // Callbacks are delivered on the main queue.
    RunLoop.main.run()
    exit(0)
}
