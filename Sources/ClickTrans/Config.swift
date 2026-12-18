import Foundation
import AppKit

struct LanguageOption {
    let code: String
    let name: String
}

enum Languages {
    static let all: [LanguageOption] = [
        LanguageOption(code: "zh-Hans", name: "简体中文"),
        LanguageOption(code: "zh-Hant", name: "繁體中文"),
        LanguageOption(code: "en", name: "English"),
        LanguageOption(code: "ja", name: "日本語"),
        LanguageOption(code: "ko", name: "한국어"),
        LanguageOption(code: "fr", name: "Français"),
        LanguageOption(code: "de", name: "Deutsch"),
        LanguageOption(code: "es", name: "Español"),
        LanguageOption(code: "ru", name: "Русский"),
        LanguageOption(code: "pt", name: "Português"),
        LanguageOption(code: "it", name: "Italiano"),
        LanguageOption(code: "ar", name: "العربية"),
    ]

    static func name(for code: String) -> String {
        all.first { $0.code == code }?.name ?? code
    }
}

enum AIAction: String {
    case translate
    case explain
}

struct Config: Codable {
    var baseURL: String
    var apiKey: String
    var model: String
    var nativeLanguage: String
    var secondLanguage: String
    var triggerOnSelection: Bool
    var hotkeyEnabled: Bool
    /// "ask" | "translate" | "explain"
    var autoAction: String
    var fontSize: Double
    var lineSpacing: Double
    /// Hex RGB, e.g. "0A84FF"
    var accentColor: String
    var blacklist: [String]
    var maxTokens: Int?

    static func defaultConfig() -> Config {
        let env = ProcessInfo.processInfo.environment
        let token: String
        if let t = env["ANTHROPIC_AUTH_TOKEN"], !t.isEmpty {
            token = t
        } else if let k = env["ANTHROPIC_API_KEY"], !k.isEmpty {
            token = k
        } else {
            token = ""
        }
        let base = (env["ANTHROPIC_BASE_URL"].flatMap { $0.isEmpty ? nil : $0 }) ?? "https://api.anthropic.com"
        let model = (env["ANTHROPIC_MODEL"].flatMap { $0.isEmpty ? nil : $0 }) ?? "claude-opus-5-5"

        let sysLang = Locale.preferredLanguages.first ?? "zh-Hans"
        let native: String
        if sysLang.hasPrefix("zh-Hans") || sysLang.hasPrefix("zh-CN") {
            native = "zh-Hans"
        } else if sysLang.hasPrefix("zh") {
            native = "zh-Hant"
        } else if sysLang.hasPrefix("ja") {
            native = "ja"
        } else if sysLang.hasPrefix("ko") {
            native = "ko"
        } else {
            native = "en"
        }
        let second = native.hasPrefix("zh") ? "en" : "zh-Hans"

        return Config(
            baseURL: base,
            apiKey: token,
            model: model,
            nativeLanguage: native,
            secondLanguage: second,
            triggerOnSelection: true,
            hotkeyEnabled: true,
            autoAction: "ask",
            fontSize: 14.5,
            lineSpacing: 5.0,
            accentColor: "0A84FF",
            blacklist: [],
            maxTokens: 4096
        )
    }
}

final class ConfigManager {
    static let shared = ConfigManager()
    static let didChange = Notification.Name("ClickTransConfigDidChange")

    private(set) var config: Config
    let fileURL: URL

    private init() {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("clicktrans", isDirectory: true)
        fileURL = dir.appendingPathComponent("config.json")
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(Config.self, from: data) {
            config = decoded
            // Backfill credentials from environment if the config has none.
            if config.apiKey.isEmpty, let envToken = Self.envToken() {
                config.apiKey = envToken
            }
            if config.maxTokens == nil { config.maxTokens = 4096 }
        } else {
            config = Config.defaultConfig()
            save()
        }
    }

    private static func envToken() -> String? {
        let env = ProcessInfo.processInfo.environment
        if let t = env["ANTHROPIC_AUTH_TOKEN"], !t.isEmpty { return t }
        if let k = env["ANTHROPIC_API_KEY"], !k.isEmpty { return k }
        return nil
    }

    func update(_ newConfig: Config) {
        config = newConfig
        save()
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    private func save() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(config) else { return }
        try? data.write(to: fileURL, options: .atomic)
        // The config contains the API key: keep it readable only by the owner.
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
    }

    var effectiveMaxTokens: Int { config.maxTokens ?? 4096 }
}

enum PromptBuilder {
    /// Rough script check: does the text look like it is written in the user's native language?
    static func looksLikeNative(_ text: String, native: String) -> Bool {
        var han = 0
        var kana = 0
        var hangul = 0
        var latin = 0
        for scalar in text.unicodeScalars {
            let v = scalar.value
            switch v {
            case 0x4E00...0x9FFF, 0x3400...0x4DBF, 0x20000...0x2A6DF:
                han += 1
            case 0x3040...0x30FF:
                kana += 1
            case 0xAC00...0xD7AF, 0x1100...0x11FF:
                hangul += 1
            case 0x0041...0x005A, 0x0061...0x007A, 0x00C0...0x024F:
                latin += 1
            default:
                break
            }
        }
        if native.hasPrefix("zh") { return (han + kana) > 0 && hangul == 0 }
        if native.hasPrefix("ja") { return (han + kana) > 0 }
        if native.hasPrefix("ko") { return hangul > 0 }
        // Latin-script native language
        return latin > 0 && (han + kana + hangul) == 0
    }

    /// Two-way translation: text in native language -> second language, otherwise -> native language.
    static func targetLanguage(for text: String, config: Config) -> String {
        if looksLikeNative(text, native: config.nativeLanguage) {
            return config.secondLanguage
        }
        return config.nativeLanguage
    }

    static func systemPrompt(for action: AIAction, text: String, config: Config) -> String {
        switch action {
        case .translate:
            let target = Languages.name(for: targetLanguage(for: text, config: config))
            return """
            You are a precise professional translator. Translate the user's text into \(target). Preserve the original meaning, tone and formatting. Output ONLY the translation — no explanations, no quotation marks, no extra notes.
            """
        case .explain:
            let lang = Languages.name(for: config.nativeLanguage)
            return """
            You are a concise, knowledgeable assistant. Explain the user's selected text in \(lang). Keep it brief and clear: a short paragraph or a few bullet points. If it is a person, term, or concept, give the essential facts. If it is code or a technical snippet, explain what it does. Output plain text with minimal Markdown.
            """
        }
    }
}

extension NSColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let value = UInt32(s, radix: 16) else { return nil }
        self.init(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255.0,
            green: CGFloat((value >> 8) & 0xFF) / 255.0,
            blue: CGFloat(value & 0xFF) / 255.0,
            alpha: 1.0
        )
    }

    var hexString: String {
        guard let c = usingColorSpace(.sRGB) else { return "0A84FF" }
        let r = Int(round(c.redComponent * 255))
        let g = Int(round(c.greenComponent * 255))
        let b = Int(round(c.blueComponent * 255))
        return String(format: "%02X%02X%02X", r, g, b)
    }
}
