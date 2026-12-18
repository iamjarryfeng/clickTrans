import AppKit
import ApplicationServices

/// Reads the currently selected text in the frontmost app by simulating ⌘C
/// and restores the user's clipboard afterwards.
enum SelectionGrabber {
    struct SavedItem {
        let entries: [(NSPasteboard.PasteboardType, Data)]
    }

    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    static func requestAccessPrompt() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private static func snapshot() -> [SavedItem] {
        let pb = NSPasteboard.general
        return (pb.pasteboardItems ?? []).map { item in
            SavedItem(entries: item.types.compactMap { type in
                item.data(forType: type).map { (type, $0) }
            })
        }
    }

    private static func restore(_ items: [SavedItem]) {
        let pb = NSPasteboard.general
        pb.clearContents()
        let objects = items.map { saved -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in saved.entries {
                item.setData(data, forType: type)
            }
            return item
        }
        if !objects.isEmpty {
            pb.writeObjects(objects)
        }
    }

    static func grabSelectedText(completion: @escaping (String?) -> Void) {
        guard isTrusted() else {
            completion(nil)
            return
        }
        let pb = NSPasteboard.general
        let saved = snapshot()
        pb.clearContents()
        let token = pb.changeCount
        postKey(virtualKey: 0x08, flags: .maskCommand) // ⌘C

        let deadline = Date().addingTimeInterval(0.32)
        func poll() {
            if pb.changeCount != token,
               let string = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !string.isEmpty {
                restore(saved)
                completion(string)
                return
            }
            if Date() >= deadline {
                restore(saved)
                completion(nil)
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) { poll() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { poll() }
    }

    /// Replaces the current selection in the frontmost app with `text` (⌘V).
    static func pasteText(_ text: String) {
        guard isTrusted() else { return }
        let pb = NSPasteboard.general
        let saved = snapshot()
        pb.clearContents()
        pb.setString(text, forType: .string)
        postKey(virtualKey: 0x09, flags: .maskCommand) // ⌘V
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            restore(saved)
        }
    }

    private static func postKey(virtualKey: CGKeyCode, flags: CGEventFlags) {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false) else { return }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}
