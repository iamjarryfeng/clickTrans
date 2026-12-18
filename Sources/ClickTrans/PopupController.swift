import AppKit

final class PopupPanel: NSPanel {
    // Allows selecting/copying text in the result. The panel is still a
    // non-activating panel, so the frontmost app stays active.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Borderless toolbar button that accepts the very first click and works
/// inside a non-activating panel.
final class PopupIconButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Pill-shaped action button with hover and pressed feedback.
final class PillButton: NSButton {
    var normalBackground: NSColor = .clear { didSet { refreshBackground() } }
    var hoverBackground: NSColor = .clear
    var pressedBackground: NSColor = .clear

    private var isHovered = false
    private var isPressed = false
    private var hoverTrackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Needed for reliable hover tracking while the popup is shown over an
        // inactive app.
        window?.acceptsMouseMovedEvents = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        refreshBackground()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        isPressed = false
        refreshBackground()
    }

    override func mouseDown(with event: NSEvent) {
        isPressed = true
        refreshBackground()
        super.mouseDown(with: event)
        isPressed = false
        isHovered = bounds.contains(convert(event.locationInWindow, from: nil))
        refreshBackground()
    }

    private func refreshBackground() {
        let color = isPressed ? pressedBackground : (isHovered ? hoverBackground : normalBackground)
        layer?.backgroundColor = color.cgColor
    }
}

/// The floating card shown next to the selected text.
final class PopupContentView: NSVisualEffectView {
    enum Mode { case ask, loading, result }

    static let panelWidth: CGFloat = 400
    private let headerHeight: CGFloat = 34
    private let inset: CGFloat = 16
    private var bodyWidth: CGFloat { Self.panelWidth - inset * 2 }
    private let maxBodyHeight: CGFloat = 430
    private let snippetMaxHeight: CGFloat = 56

    var onTranslate: (() -> Void)?
    var onExplain: (() -> Void)?
    var onGoogle: (() -> Void)?
    var onPin: (() -> Void)?
    var onCopy: (() -> Void)?
    var onReplace: (() -> Void)?
    var onClose: (() -> Void)?

    private(set) var mode: Mode = .ask
    private(set) var activeAction: AIAction = .translate
    private var isPinned = false

    private var snippetHeight: CGFloat = 18
    private var measuredTextHeight: CGFloat = 20
    private var displayedBodyHeight: CGFloat = 20
    private var hasResult = false
    private var scrollToBottomRequested = false

    // Header toolbar
    private let pinButton = PopupIconButton()
    private let copyButton = PopupIconButton()
    private let replaceButton = PopupIconButton()
    private let googleButton = PopupIconButton()
    private let closeButton = PopupIconButton()
    private let separator = NSView()

    // Ask state
    private let snippetLabel = NSTextField(wrappingLabelWithString: "")
    private let translateButton = PillButton()
    private let explainButton = PillButton()
    private let googleAskButton = PillButton()

    // Loading state
    private let spinner = NSProgressIndicator()
    private let loadingLabel = NSTextField(labelWithString: "正在加载…")

    // Result state
    private let scrollView = NSScrollView()
    private let textView = NSTextView()

    override var isFlipped: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        material = .popover
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.black.withAlphaComponent(0.12).cgColor
        setupSubviews()
        applyStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupSubviews() {
        configureIconButton(pinButton, symbol: "pin", tooltip: "固定弹窗", action: #selector(pinClicked))
        configureIconButton(copyButton, symbol: "doc.on.doc", tooltip: "复制结果", action: #selector(copyClicked))
        configureIconButton(replaceButton, symbol: "arrow.down.to.line", tooltip: "用译文替换原文", action: #selector(replaceClicked))
        configureIconButton(googleButton, symbol: "globe", tooltip: "在 Google 中搜索", action: #selector(googleClicked))
        configureIconButton(closeButton, symbol: "xmark", tooltip: "关闭 (Esc)", action: #selector(closeClicked))

        separator.wantsLayer = true
        separator.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.45).cgColor

        snippetLabel.font = NSFont.systemFont(ofSize: 13)
        snippetLabel.textColor = .secondaryLabelColor
        snippetLabel.maximumNumberOfLines = 3
        snippetLabel.lineBreakMode = .byTruncatingTail
        snippetLabel.cell?.wraps = true
        snippetLabel.cell?.isScrollable = false
        snippetLabel.cell?.truncatesLastVisibleLine = true
        snippetLabel.isSelectable = false

        configurePillButton(translateButton, title: "翻译", action: #selector(translateClicked))
        configurePillButton(explainButton, title: "解释", action: #selector(explainClicked))
        configurePillButton(googleAskButton, title: "Google", action: #selector(googleClicked))
        translateButton.toolTip = "翻译选中文字"
        explainButton.toolTip = "解释选中文字"
        googleAskButton.toolTip = "在 Google 中搜索"

        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isIndeterminate = true
        spinner.isDisplayedWhenStopped = false

        loadingLabel.font = NSFont.systemFont(ofSize: 12)
        loadingLabel.textColor = .secondaryLabelColor
        loadingLabel.alignment = .center

        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.isRichText = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.none]
        textView.minSize = NSSize(width: bodyWidth, height: 0)
        textView.maxSize = NSSize(width: bodyWidth, height: .greatestFiniteMagnitude)
        textView.textContainer?.containerSize = NSSize(width: bodyWidth, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.scrollerStyle = .overlay
        scrollView.horizontalScrollElasticity = .none
        scrollView.verticalScrollElasticity = .allowed

        for view in [pinButton, copyButton, replaceButton, googleButton, closeButton, separator,
                     snippetLabel, translateButton, explainButton, googleAskButton,
                     spinner, loadingLabel, scrollView] as [NSView] {
            addSubview(view)
        }
    }

    private func configureIconButton(_ button: NSButton, symbol: String, tooltip: String, action: Selector) {
        button.isBordered = false
        button.bezelStyle = .inline
        button.imagePosition = .imageOnly
        button.image = symbolImage(symbol, size: 13)
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = tooltip
        button.target = self
        button.action = action
    }

    private func configurePillButton(_ button: PillButton, title: String, action: Selector) {
        button.isBordered = false
        button.wantsLayer = true
        button.layer?.cornerRadius = 6
        button.target = self
        button.action = action
        button.title = title
    }

    private func symbolImage(_ name: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
    }

    // MARK: - Styling

    func applyStyle() {
        let config = ConfigManager.shared.config
        let accent = NSColor(hex: config.accentColor) ?? .controlAccentColor
        let pillFont = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        // Lighten accent text on dark surfaces so the tinted button stays legible.
        let accentText = isDark ? (accent.blended(withFraction: 0.38, of: .white) ?? accent) : accent

        let translateHover = accent.blended(withFraction: 0.12, of: .white) ?? accent
        let translatePressed = accent.blended(withFraction: 0.14, of: .black) ?? accent
        stylePill(
            translateButton,
            title: "翻译",
            normal: accent,
            hover: translateHover,
            pressed: translatePressed,
            foreground: .white,
            font: pillFont
        )
        stylePill(
            explainButton,
            title: "解释",
            normal: accent.withAlphaComponent(isDark ? 0.22 : 0.15),
            hover: accent.withAlphaComponent(isDark ? 0.32 : 0.24),
            pressed: accent.withAlphaComponent(isDark ? 0.42 : 0.34),
            foreground: accentText,
            font: pillFont
        )
        let neutral = NSColor.labelColor
        stylePill(
            googleAskButton,
            title: "Google",
            normal: neutral.withAlphaComponent(0.07),
            hover: neutral.withAlphaComponent(0.13),
            pressed: neutral.withAlphaComponent(0.22),
            foreground: .labelColor,
            font: pillFont
        )

        pinButton.contentTintColor = isPinned ? accentText : .secondaryLabelColor
        separator.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.45).cgColor
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyStyle()
    }

    private func stylePill(_ button: PillButton, title: String, normal: NSColor, hover: NSColor, pressed: NSColor, foreground: NSColor, font: NSFont) {
        button.wantsLayer = true
        button.layer?.cornerRadius = 6
        button.normalBackground = normal
        button.hoverBackground = hover
        button.pressedBackground = pressed
        button.attributedTitle = NSAttributedString(string: title, attributes: [
            .font: font,
            .foregroundColor: foreground
        ])
    }

    // MARK: - State transitions

    func showAsk(snippet: String) {
        mode = .ask
        activeAction = .translate
        hasResult = false
        scrollToBottomRequested = false
        resetCopyButtonState()
        snippetLabel.stringValue = snippet
        let font = NSFont.systemFont(ofSize: 13)
        let rect = (snippet as NSString).boundingRect(
            with: NSSize(width: bodyWidth, height: snippetMaxHeight),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        )
        snippetHeight = min(max(ceil(rect.height), 17), snippetMaxHeight)
        spinner.stopAnimation(nil)
        updateVisibility()
        needsLayout = true
    }

    func showLoading(action: AIAction) {
        mode = .loading
        activeAction = action
        hasResult = false
        scrollToBottomRequested = false
        resetCopyButtonState()
        textView.textStorage?.setAttributedString(NSAttributedString(string: ""))
        spinner.startAnimation(nil)
        updateVisibility()
        needsLayout = true
    }

    func showResult(_ text: String, isError: Bool, followTail: Bool = false) {
        mode = .result
        hasResult = !isError
        if followTail { scrollToBottomRequested = true }
        spinner.stopAnimation(nil)
        let config = ConfigManager.shared.config
        let fontSize = CGFloat(max(11, min(24, config.fontSize)))
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = CGFloat(max(0, config.lineSpacing))
        paragraph.paragraphSpacing = 6
        paragraph.lineBreakMode = .byWordWrapping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize),
            .foregroundColor: isError ? NSColor.systemRed : NSColor.labelColor,
            .paragraphStyle: paragraph
        ]
        textView.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attributes))
        measuredTextHeight = measureTextHeight()
        displayedBodyHeight = min(max(measuredTextHeight, 20), maxBodyHeight)
        updateVisibility()
        needsLayout = true
    }

    func setPinned(_ pinned: Bool) {
        isPinned = pinned
        let accent = NSColor(hex: ConfigManager.shared.config.accentColor) ?? .controlAccentColor
        pinButton.image = symbolImage(pinned ? "pin.fill" : "pin", size: 13)
        pinButton.contentTintColor = pinned ? accent : .secondaryLabelColor
        pinButton.toolTip = pinned ? "取消固定" : "固定弹窗"
    }

    /// Re-apply font/accent after the config changed and re-measure the result text.
    func refreshAfterConfigChange(currentResultText: String?) {
        applyStyle()
        if mode == .result, let text = currentResultText {
            showResult(text, isError: false)
        }
    }

    private func updateVisibility() {
        let showHeader = mode != .ask
        for view in [pinButton, googleButton, closeButton, separator] as [NSView] {
            view.isHidden = !showHeader
        }
        // Copy / replace only make sense once an actual result exists.
        copyButton.isHidden = !(showHeader && hasResult)
        replaceButton.isHidden = !(showHeader && activeAction == .translate && hasResult)
        let isAsk = mode == .ask
        snippetLabel.isHidden = !isAsk
        translateButton.isHidden = !isAsk
        explainButton.isHidden = !isAsk
        googleAskButton.isHidden = !isAsk
        let isLoading = mode == .loading
        spinner.isHidden = !isLoading
        loadingLabel.isHidden = !isLoading
        scrollView.isHidden = mode != .result
    }

    // MARK: - Measurement & layout

    private func measureTextHeight() -> CGFloat {
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer else { return 20 }
        textView.frame = NSRect(x: 0, y: 0, width: bodyWidth, height: max(textView.frame.height, 10))
        layoutManager.ensureLayout(for: container)
        let used = layoutManager.usedRect(for: container)
        return max(ceil(used.height), 10)
    }

    func preferredContentSize() -> NSSize {
        let height: CGFloat
        switch mode {
        case .ask:
            height = 14 + snippetHeight + 12 + 28 + 14
        case .loading:
            height = headerHeight + 1 + 10 + 64 + 14
        case .result:
            height = headerHeight + 1 + 10 + displayedBodyHeight + 14
        }
        return NSSize(width: Self.panelWidth, height: height)
    }

    override func layout() {
        super.layout()
        let W = Self.panelWidth
        let H = bounds.height

        switch mode {
        case .ask:
            snippetLabel.frame = NSRect(x: inset, y: 14, width: bodyWidth, height: snippetHeight)
            let buttonY: CGFloat = 14 + snippetHeight + 12
            var x = inset
            translateButton.frame = NSRect(x: x, y: buttonY, width: 76, height: 28)
            x += 76 + 8
            explainButton.frame = NSRect(x: x, y: buttonY, width: 76, height: 28)
            x += 76 + 8
            googleAskButton.frame = NSRect(x: x, y: buttonY, width: 72, height: 28)

        case .loading:
            layoutHeader(width: W)
            let bodyY = headerHeight + 1 + 10
            spinner.frame = NSRect(x: (W - 16) / 2, y: bodyY + 14, width: 16, height: 16)
            loadingLabel.frame = NSRect(x: inset, y: bodyY + 38, width: bodyWidth, height: 18)

        case .result:
            layoutHeader(width: W)
            let bodyY = headerHeight + 1 + 10
            let docHeight = max(measuredTextHeight, displayedBodyHeight)
            textView.frame = NSRect(x: 0, y: 0, width: bodyWidth, height: docHeight)
            scrollView.frame = NSRect(x: inset, y: bodyY, width: bodyWidth, height: displayedBodyHeight)
            // Follow the tail while streaming; reset to top if content shrinks to fit.
            if scrollToBottomRequested {
                let maxY = max(0, docHeight - displayedBodyHeight)
                scrollView.contentView.scroll(to: NSPoint(x: 0, y: maxY))
                scrollView.reflectScrolledClipView(scrollView.contentView)
                scrollToBottomRequested = false
            } else if displayedBodyHeight >= measuredTextHeight && scrollView.contentView.bounds.origin.y > 0 {
                scrollView.contentView.scroll(to: .zero)
            }
        }
        _ = H
    }

    private func layoutHeader(width W: CGFloat) {
        let y: CGFloat = 5
        let size: CGFloat = 24
        // Lay out only the visible leading buttons so hiding "replace" leaves no gap.
        let leading = [pinButton, copyButton, replaceButton, googleButton].filter { !$0.isHidden }
        for (index, button) in leading.enumerated() {
            button.frame = NSRect(x: 10 + 28 * CGFloat(index), y: y, width: size, height: size)
        }
        closeButton.frame = NSRect(x: W - 10 - size, y: y, width: size, height: size)
        separator.frame = NSRect(x: 0, y: headerHeight, width: W, height: 1)
    }

    // MARK: - Actions

    @objc private func translateClicked() { onTranslate?() }
    @objc private func explainClicked() { onExplain?() }
    @objc private func googleClicked() { onGoogle?() }
    @objc private func pinClicked() { onPin?() }
    @objc private func copyClicked() { onCopy?() }
    @objc private func replaceClicked() { onReplace?() }
    @objc private func closeClicked() { onClose?() }

    func flashCopySuccess() {
        copyButton.image = symbolImage("checkmark", size: 13)
        copyButton.contentTintColor = .systemGreen
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.mode != .ask else { return }
            self.resetCopyButtonState()
        }
    }

    private func resetCopyButtonState() {
        copyButton.image = symbolImage("doc.on.doc", size: 13)
        copyButton.contentTintColor = .secondaryLabelColor
    }
}

final class PopupController {
    private let panel: PopupPanel
    private let content: PopupContentView
    private var eventMonitors: [Any] = []
    private var isPinned = false
    private var currentText = ""
    private var resultText = ""

    init() {
        content = PopupContentView(frame: NSRect(x: 0, y: 0, width: PopupContentView.panelWidth, height: 120))
        panel = PopupPanel(
            contentRect: NSRect(x: 0, y: 0, width: PopupContentView.panelWidth, height: 120),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .utilityWindow
        panel.contentView = content

        content.onTranslate = { [weak self] in self?.begin(action: .translate) }
        content.onExplain = { [weak self] in self?.begin(action: .explain) }
        content.onGoogle = { [weak self] in self?.openGoogle() }
        content.onPin = { [weak self] in self?.togglePin() }
        content.onCopy = { [weak self] in self?.copyResult() }
        content.onReplace = { [weak self] in self?.replaceOriginal() }
        content.onClose = { [weak self] in self?.hide() }

        NotificationCenter.default.addObserver(self, selector: #selector(configChanged), name: ConfigManager.didChange, object: nil)
    }

    var isVisible: Bool { panel.isVisible }
    var frame: NSRect { panel.frame }

    @objc private func configChanged() {
        content.refreshAfterConfigChange(currentResultText: content.mode == .result ? resultText : nil)
        resizePanel(to: content.preferredContentSize())
    }

    // MARK: - Public API

    /// Shows the popup next to `point` (screen coordinates, bottom-left origin).
    func show(for text: String, at point: NSPoint) {
        AIClient.shared.cancel()
        currentText = text
        resultText = ""
        isPinned = false
        content.setPinned(false)

        let auto = ConfigManager.shared.config.autoAction
        if auto == "translate" || auto == "explain" {
            let action: AIAction = auto == "translate" ? .translate : .explain
            content.showLoading(action: action)
            present(at: point)
            startStreaming(action: action)
        } else {
            content.showAsk(snippet: text)
            present(at: point)
        }
    }

    func hide() {
        AIClient.shared.cancel()
        panel.orderOut(nil)
        removeEventMonitors()
        isPinned = false
        content.setPinned(false)
    }

    /// Development helper: `ClickTrans --demo` shows the popup with sample text.
    func runDemo() {
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let point = NSPoint(x: visible.midX - 100, y: visible.midY + 120)
        show(for: "Hello world, this is ClickTrans. Select any text in any app and translate it with one click.", at: point)
    }

    // MARK: - Placement

    private func screenFrame(for point: NSPoint) -> NSRect {
        for screen in NSScreen.screens where NSMouseInRect(point, screen.frame, false) {
            return screen.visibleFrame
        }
        return (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private func present(at point: NSPoint) {
        let size = content.preferredContentSize()
        let visible = screenFrame(for: point)
        let width = size.width
        let height = size.height
        var x = point.x - 16
        x = min(max(x, visible.minX + 8), visible.maxX - width - 8)
        var topY = point.y - 12
        if topY - height < visible.minY + 8 {
            topY = point.y + 20
        }
        if topY > visible.maxY - 8 { topY = visible.maxY - 8 }
        let frame = NSRect(x: x, y: topY - height, width: width, height: height)
        panel.setFrame(frame, display: true)
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.orderFrontRegardless()
        panel.invalidateShadow()
        installEventMonitors()
    }

    private func resizePanel(to size: NSSize) {
        guard panel.isVisible else { return }
        let current = panel.frame
        var frame = NSRect(x: current.minX, y: current.maxY - size.height, width: size.width, height: size.height)
        let visible = screenFrame(for: NSPoint(x: current.midX, y: current.midY))
        if frame.minY < visible.minY + 8 {
            frame.origin.y = visible.minY + 8
        }
        if frame.maxX > visible.maxX - 8 {
            frame.origin.x = visible.maxX - 8 - frame.width
        }
        if frame.minX < visible.minX + 8 {
            frame.origin.x = visible.minX + 8
        }
        panel.setFrame(frame, display: true)
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.invalidateShadow()
    }

    // MARK: - Streaming

    private func begin(action: AIAction) {
        resultText = ""
        content.showLoading(action: action)
        resizePanel(to: content.preferredContentSize())
        startStreaming(action: action)
    }

    private func startStreaming(action: AIAction) {
        let text = currentText
        AIClient.shared.stream(action: action, text: text, onDelta: { [weak self] piece in
            guard let self else { return }
            self.resultText += piece
            self.content.showResult(self.resultText, isError: false, followTail: true)
            self.resizePanel(to: self.content.preferredContentSize())
        }, onComplete: { [weak self] result in
            guard let self, self.panel.isVisible else { return }
            switch result {
            case .success(let full):
                self.resultText = full
                self.content.showResult(full, isError: false)
            case .failure(let error):
                if self.resultText.isEmpty {
                    self.content.showResult(error.localizedDescription, isError: true)
                } else {
                    self.content.showResult(self.resultText + "\n\n（已中断：\(error.localizedDescription)）", isError: false)
                }
            }
            self.resizePanel(to: self.content.preferredContentSize())
        })
    }

    // MARK: - Toolbar actions

    private func togglePin() {
        isPinned.toggle()
        content.setPinned(isPinned)
    }

    private func copyResult() {
        guard !resultText.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(resultText, forType: .string)
        content.flashCopySuccess()
    }

    private func replaceOriginal() {
        guard content.activeAction == .translate, !resultText.isEmpty else { return }
        let text = resultText
        hide()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            SelectionGrabber.pasteText(text)
        }
    }

    private func openGoogle() {
        let query = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        if let encoded = query.addingPercentEncoding(withAllowedCharacters: allowed),
           let url = URL(string: "https://www.google.com/search?q=" + encoded) {
            hide()
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Outside click / Esc handling

    private func installEventMonitors() {
        guard eventMonitors.isEmpty else { return }
        let mouseEvents: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents, handler: { [weak self] _ in
            self?.handleOutsideClick()
        }) {
            eventMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mouseEvents, handler: { [weak self] event in
            self?.handleOutsideClick()
            return event
        }) {
            eventMonitors.append(local)
        }
        if let globalKey = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            if event.keyCode == 53 { DispatchQueue.main.async { self?.hide() } }
        }) {
            eventMonitors.append(globalKey)
        }
        if let localKey = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event -> NSEvent? in
            guard let self, self.panel.isVisible, event.keyCode == 53 else { return event }
            self.hide()
            return nil
        }) {
            eventMonitors.append(localKey)
        }
    }

    private func removeEventMonitors() {
        for monitor in eventMonitors {
            NSEvent.removeMonitor(monitor)
        }
        eventMonitors.removeAll()
    }

    private func handleOutsideClick() {
        guard panel.isVisible, !isPinned else { return }
        let location = NSEvent.mouseLocation
        if !panel.frame.contains(location) {
            hide()
        }
    }
}
