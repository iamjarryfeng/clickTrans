import AppKit

final class SettingsWindowController: NSWindowController {
    private let baseURLField = NSTextField()
    private let apiKeyField = NSSecureTextField()
    private let modelField = NSTextField()
    private let testButton = NSButton(title: "测试连接", target: nil, action: nil)
    private let testStatusLabel = NSTextField(labelWithString: "")
    private let nativePopup = NSPopUpButton()
    private let secondPopup = NSPopUpButton()
    private let triggerCheck = NSButton(checkboxWithTitle: "选中文字后弹出操作栏", target: nil, action: nil)
    private let hotkeyCheck = NSButton(checkboxWithTitle: "启用全局快捷键 ⌥⌘T", target: nil, action: nil)
    private let autoPopup = NSPopUpButton()
    private let fontSizeSlider = NSSlider()
    private let fontValueLabel = NSTextField(labelWithString: "")
    private let lineSpacingSlider = NSSlider()
    private let lineValueLabel = NSTextField(labelWithString: "")
    private let accentWell = NSColorWell()
    private let blacklistField = NSTextField()

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 700),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "ClickTrans 设置"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show() {
        loadValues()
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - UI construction

    private func buildUI() {
        guard let root = window?.contentView else { return }
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20)
        ])

        // AI service
        stack.addArrangedSubview(sectionTitle("AI 服务"))
        baseURLField.placeholderString = "https://api.anthropic.com"
        baseURLField.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(row("Base URL", baseURLField))

        apiKeyField.placeholderString = "sk-… 或兼容端点 Token"
        apiKeyField.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(row("API Key", apiKeyField))

        modelField.placeholderString = "claude-opus-5-5 / deepseek-flash"
        modelField.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(row("模型", modelField))

        let apiHint = hint("支持 Anthropic Messages API 及兼容端点（如 DeepSeek 的 https://api.deepseek.com/anthropic）。\nAPI Key 保存在 ~/.config/clicktrans/config.json（仅当前用户可读）。")
        apiHint.widthAnchor.constraint(equalToConstant: 510).isActive = true
        stack.addArrangedSubview(apiHint)

        testButton.bezelStyle = .rounded
        testButton.target = self
        testButton.action = #selector(testConnection)
        testStatusLabel.font = .systemFont(ofSize: 12)
        testStatusLabel.textColor = .secondaryLabelColor
        testStatusLabel.lineBreakMode = .byTruncatingTail
        testStatusLabel.widthAnchor.constraint(equalToConstant: 320).isActive = true
        testStatusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        stack.addArrangedSubview(row("", horizontal([testButton, testStatusLabel])))

        // Language
        stack.addArrangedSubview(sectionTitle("语言"))
        for option in Languages.all {
            nativePopup.addItem(withTitle: option.name)
            nativePopup.lastItem?.representedObject = option.code
            secondPopup.addItem(withTitle: option.name)
            secondPopup.lastItem?.representedObject = option.code
        }
        nativePopup.widthAnchor.constraint(equalToConstant: 190).isActive = true
        secondPopup.widthAnchor.constraint(equalToConstant: 190).isActive = true
        stack.addArrangedSubview(row("母语", nativePopup))
        stack.addArrangedSubview(row("第二语言", secondPopup))
        let langHint = hint("双向翻译：选中文本不是母语 → 翻译成母语；是母语 → 翻译成第二语言。")
        langHint.widthAnchor.constraint(equalToConstant: 510).isActive = true
        stack.addArrangedSubview(langHint)

        // Trigger
        stack.addArrangedSubview(sectionTitle("触发与行为"))
        stack.addArrangedSubview(row("", triggerCheck))
        stack.addArrangedSubview(row("", hotkeyCheck))
        autoPopup.addItems(withTitles: ["显示「翻译 / 解释」按钮", "自动翻译", "自动解释"])
        autoPopup.widthAnchor.constraint(equalToConstant: 240).isActive = true
        stack.addArrangedSubview(row("选中文字后", autoPopup))
        let triggerHint = hint("也可以选中文字后按 ⌥⌘T，直接弹出操作栏。")
        triggerHint.widthAnchor.constraint(equalToConstant: 510).isActive = true
        stack.addArrangedSubview(triggerHint)

        // Appearance
        stack.addArrangedSubview(sectionTitle("外观"))
        fontSizeSlider.minValue = 11
        fontSizeSlider.maxValue = 22
        fontSizeSlider.isContinuous = true
        fontSizeSlider.target = self
        fontSizeSlider.action = #selector(sliderChanged)
        fontSizeSlider.widthAnchor.constraint(equalToConstant: 220).isActive = true
        fontValueLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        fontValueLabel.textColor = .secondaryLabelColor
        fontValueLabel.widthAnchor.constraint(equalToConstant: 44).isActive = true
        stack.addArrangedSubview(row("字号", horizontal([fontSizeSlider, fontValueLabel])))

        lineSpacingSlider.minValue = 0
        lineSpacingSlider.maxValue = 14
        lineSpacingSlider.isContinuous = true
        lineSpacingSlider.target = self
        lineSpacingSlider.action = #selector(sliderChanged)
        lineSpacingSlider.widthAnchor.constraint(equalToConstant: 220).isActive = true
        lineValueLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        lineValueLabel.textColor = .secondaryLabelColor
        lineValueLabel.widthAnchor.constraint(equalToConstant: 44).isActive = true
        stack.addArrangedSubview(row("行距", horizontal([lineSpacingSlider, lineValueLabel])))

        accentWell.widthAnchor.constraint(equalToConstant: 48).isActive = true
        accentWell.heightAnchor.constraint(equalToConstant: 24).isActive = true
        stack.addArrangedSubview(row("强调色", accentWell))

        // Blacklist
        stack.addArrangedSubview(sectionTitle("禁用应用"))
        blacklistField.placeholderString = "com.example.game, com.apple.Photos"
        blacklistField.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(row("Bundle ID", blacklistField))
        let blackHint = hint("在列出的 App 中划词不会触发 ClickTrans（多个用逗号分隔）。")
        blackHint.widthAnchor.constraint(equalToConstant: 510).isActive = true
        stack.addArrangedSubview(blackHint)

        // Buttons
        let cancelButton = NSButton(title: "取消", target: self, action: #selector(cancel))
        cancelButton.bezelStyle = .rounded
        cancelButton.keyEquivalent = "\u{1b}"
        let saveButton = NSButton(title: "保存", target: self, action: #selector(save))
        saveButton.bezelStyle = .rounded
        saveButton.keyEquivalent = "\r"
        saveButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(cancelButton)
        root.addSubview(saveButton)
        NSLayoutConstraint.activate([
            saveButton.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            saveButton.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),
            cancelButton.trailingAnchor.constraint(equalTo: saveButton.leadingAnchor, constant: -10),
            cancelButton.centerYAnchor.constraint(equalTo: saveButton.centerYAnchor)
        ])

        // Extra breathing room before each section title (except the first).
        let arranged = stack.arrangedSubviews
        for (index, view) in arranged.enumerated() where index > 0 && sectionTitleViews.contains(where: { $0 === view }) {
            stack.setCustomSpacing(18, after: arranged[index - 1])
        }

        root.layoutSubtreeIfNeeded()
        let fitHeight = stack.fittingSize.height + 20 + 52
        window?.setContentSize(NSSize(width: 580, height: min(max(fitHeight, 420), 760)))
    }

    private var sectionTitleViews: [NSView] = []

    private func sectionTitle(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        sectionTitleViews.append(label)
        return label
    }

    private func hint(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: 11)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func row(_ title: String, _ control: NSView) -> NSStackView {
        let label = NSTextField(labelWithString: title)
        label.alignment = .right
        label.font = .systemFont(ofSize: 12.5)
        label.widthAnchor.constraint(equalToConstant: 100).isActive = true
        let stack = NSStackView(views: [label, control])
        stack.orientation = .horizontal
        stack.alignment = .firstBaseline
        stack.spacing = 10
        return stack
    }

    private func horizontal(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        return stack
    }

    // MARK: - Values

    func loadValues() {
        let config = ConfigManager.shared.config
        baseURLField.stringValue = config.baseURL
        apiKeyField.stringValue = config.apiKey
        modelField.stringValue = config.model
        selectCode(config.nativeLanguage, in: nativePopup)
        selectCode(config.secondLanguage, in: secondPopup)
        triggerCheck.state = config.triggerOnSelection ? .on : .off
        hotkeyCheck.state = config.hotkeyEnabled ? .on : .off
        let actions = ["ask", "translate", "explain"]
        autoPopup.selectItem(at: actions.firstIndex(of: config.autoAction) ?? 0)
        fontSizeSlider.doubleValue = config.fontSize
        lineSpacingSlider.doubleValue = config.lineSpacing
        accentWell.color = NSColor(hex: config.accentColor) ?? .controlAccentColor
        blacklistField.stringValue = config.blacklist.joined(separator: ", ")
        updateSliderLabels()
    }

    private func selectCode(_ code: String, in popup: NSPopUpButton) {
        for (index, item) in popup.itemArray.enumerated() where (item.representedObject as? String) == code {
            popup.selectItem(at: index)
            return
        }
    }

    private func updateSliderLabels() {
        fontValueLabel.stringValue = String(format: "%.1f pt", fontSizeSlider.doubleValue)
        lineValueLabel.stringValue = String(format: "%.0f pt", lineSpacingSlider.doubleValue)
    }

    @objc private func sliderChanged() {
        updateSliderLabels()
    }

    @objc private func testConnection() {
        let baseURL = baseURLField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = apiKeyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = modelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        testButton.isEnabled = false
        testStatusLabel.textColor = .secondaryLabelColor
        testStatusLabel.toolTip = nil
        testStatusLabel.stringValue = "正在测试…"
        AIClient.testConnection(baseURL: baseURL, apiKey: apiKey, model: model) { [weak self] result in
            guard let self else { return }
            self.testButton.isEnabled = true
            switch result {
            case .success:
                self.testStatusLabel.textColor = .systemGreen
                self.testStatusLabel.stringValue = "✓ 连接成功，模型已响应"
                self.testStatusLabel.toolTip = nil
            case .failure(let error):
                let message = error.localizedDescription
                self.testStatusLabel.textColor = .systemRed
                self.testStatusLabel.stringValue = "✗ " + message
                self.testStatusLabel.toolTip = message
            }
        }
    }

    @objc private func cancel() {
        window?.close()
    }

    @objc private func save() {
        var config = ConfigManager.shared.config
        let base = baseURLField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        config.baseURL = base.isEmpty ? "https://api.anthropic.com" : base
        config.apiKey = apiKeyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = modelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        config.model = model.isEmpty ? "claude-opus-5-5" : model
        config.nativeLanguage = (nativePopup.selectedItem?.representedObject as? String) ?? config.nativeLanguage
        config.secondLanguage = (secondPopup.selectedItem?.representedObject as? String) ?? config.secondLanguage
        config.triggerOnSelection = triggerCheck.state == .on
        config.hotkeyEnabled = hotkeyCheck.state == .on
        let actions = ["ask", "translate", "explain"]
        let index = max(0, min(actions.count - 1, autoPopup.indexOfSelectedItem))
        config.autoAction = actions[index]
        config.fontSize = fontSizeSlider.doubleValue
        config.lineSpacing = lineSpacingSlider.doubleValue
        config.accentColor = accentWell.color.hexString
        config.blacklist = blacklistField.stringValue
            .components(separatedBy: CharacterSet(charactersIn: ",，\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if config.maxTokens == nil { config.maxTokens = 4096 }
        ConfigManager.shared.update(config)
        window?.close()
    }
}
