import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let popupController = PopupController()
    private var settingsController: SettingsWindowController?
    private var isEnabled = true
    private var eventMonitors: [Any] = []
    private var mouseDownPoint: NSPoint?
    private var mouseDownClickCount = 0
    private var mouseDownInsidePopup = false
    private var captureGeneration = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupMouseMonitors()
        registerHotKey()

        NotificationCenter.default.addObserver(forName: ConfigManager.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.registerHotKey()
        }

        if !SelectionGrabber.isTrusted() && !CommandLine.arguments.contains("--demo") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.showPermissionAlertIfNeeded()
            }
        }

        if CommandLine.arguments.contains("--demo") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.popupController.runDemo()
            }
        }

        if CommandLine.arguments.contains("--settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.openSettings()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - Status bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            if let icon = Bundle.main.image(forResource: "MenuBarIconTemplate") {
                icon.isTemplate = true
                icon.size = NSSize(width: 18, height: 18)
                button.image = icon
            } else {
                button.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: "ClickTrans")
                button.image?.isTemplate = true
            }
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        rebuildMenu()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        populateMenu(menu)
    }

    private func rebuildMenu() {
        guard let menu = statusItem?.menu else { return }
        populateMenu(menu)
    }

    private func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let enableItem = NSMenuItem(title: "启用划词", action: #selector(toggleEnabled), keyEquivalent: "")
        enableItem.target = self
        enableItem.state = isEnabled ? .on : .off
        menu.addItem(enableItem)

        let shortcutItem = NSMenuItem(title: "翻译 / 解释选中文本", action: #selector(triggerFromMenu), keyEquivalent: "t")
        shortcutItem.keyEquivalentModifierMask = [.command, .option]
        shortcutItem.target = self
        menu.addItem(shortcutItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let trusted = SelectionGrabber.isTrusted()
        let accessItem = NSMenuItem(
            title: trusted ? "辅助功能：已授权" : "辅助功能：未授权 — 去授权…",
            action: #selector(openAccessibility),
            keyEquivalent: ""
        )
        accessItem.target = self
        accessItem.state = trusted ? .on : .off
        menu.addItem(accessItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 ClickTrans", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.button?.appearsDisabled = !isEnabled
    }

    @objc private func toggleEnabled() {
        isEnabled.toggle()
        if !isEnabled, popupController.isVisible {
            popupController.hide()
        }
        rebuildMenu()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @objc private func openSettings() {
        if settingsController == nil {
            settingsController = SettingsWindowController()
        }
        settingsController?.show()
    }

    @objc private func openAccessibility() {
        SelectionGrabber.requestAccessPrompt()
        SelectionGrabber.openAccessibilitySettings()
    }

    private func showPermissionAlertIfNeeded() {
        guard !SelectionGrabber.isTrusted() else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "需要「辅助功能」权限"
        alert.informativeText = """
        ClickTrans 需要通过模拟 ⌘C 读取你在任意 App 中选中的文字，因此需要辅助功能权限。

        请前往 系统设置 → 隐私与安全性 → 辅助功能，打开 ClickTrans 的开关。授权后如果划词仍无反应，请退出并重新启动 ClickTrans。

        提示：重新编译后系统可能要求重新授权，移除旧条目后重新添加即可。
        """
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "稍后")
        if alert.runModal() == .alertFirstButtonReturn {
            SelectionGrabber.requestAccessPrompt()
            SelectionGrabber.openAccessibilitySettings()
        }
    }

    // MARK: - Hotkey

    private func registerHotKey() {
        if ConfigManager.shared.config.hotkeyEnabled {
            HotKey.shared.register { [weak self] in
                self?.triggerFromHotKey()
            }
        } else {
            HotKey.shared.unregister()
        }
    }

    private func isBlacklistedFrontApp() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        if app.bundleIdentifier == Bundle.main.bundleIdentifier { return true }
        if let bid = app.bundleIdentifier, ConfigManager.shared.config.blacklist.contains(bid) {
            return true
        }
        return false
    }

    @objc private func triggerFromMenu() {
        triggerFromHotKey()
    }

    private func triggerFromHotKey() {
        guard isEnabled, !isBlacklistedFrontApp() else { return }
        flashStatusIcon()
        captureGeneration += 1
        captureAndShow(at: NSEvent.mouseLocation)
    }

    /// Brief blink on the menu bar icon as feedback when triggered by hotkey.
    private func flashStatusIcon() {
        guard let button = statusItem?.button else { return }
        button.wantsLayer = true
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = [1.0, 0.25, 1.0, 0.25, 1.0]
        animation.keyTimes = [0, 0.18, 0.42, 0.66, 1.0]
        animation.duration = 0.55
        button.layer?.add(animation, forKey: "clicktrans.triggerFlash")
    }

    // MARK: - Selection via mouse

    private func setupMouseMonitors() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.handleMouseEvent(event)
        }) {
            eventMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event -> NSEvent? in
            self?.handleMouseEvent(event)
            return event
        }) {
            eventMonitors.append(local)
        }
    }

    private func handleMouseEvent(_ event: NSEvent) {
        let location = NSEvent.mouseLocation
        switch event.type {
        case .leftMouseDown:
            mouseDownPoint = location
            mouseDownClickCount = event.clickCount
            mouseDownInsidePopup = popupController.isVisible && popupController.frame.contains(location)

        case .leftMouseUp:
            let down = mouseDownPoint
            let insidePopup = mouseDownInsidePopup
            mouseDownPoint = nil
            mouseDownInsidePopup = false

            guard isEnabled, ConfigManager.shared.config.triggerOnSelection else { return }
            guard let down, !insidePopup else { return }
            guard !(popupController.isVisible && popupController.frame.contains(location)) else { return }
            guard !isBlacklistedFrontApp() else { return }

            let dx = location.x - down.x
            let dy = location.y - down.y
            let distance = sqrt(dx * dx + dy * dy)
            let isDragSelection = distance > 3
            let isMultiClickSelection = mouseDownClickCount >= 2 || event.clickCount >= 2
            guard isDragSelection || isMultiClickSelection else { return }

            captureGeneration += 1
            let generation = captureGeneration
            let anchor = location
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
                guard let self, self.captureGeneration == generation, self.isEnabled else { return }
                self.captureAndShow(at: anchor)
            }

        default:
            break
        }
    }

    private func captureAndShow(at point: NSPoint) {
        SelectionGrabber.grabSelectedText { [weak self] text in
            guard let self, let text, self.isEnabled else { return }
            self.popupController.show(for: text, at: point)
        }
    }
}
