import AppKit
import ApplicationServices

/// Reads the focused window of another app through the Accessibility API. Needs the Accessibility permission
/// (System Settings, Privacy & Security, Accessibility). Read-only: nothing here clicks, types or moves anything.
nonisolated enum FocusedWindow {
    struct Info: Equatable, Sendable {
        let title: String?
        /// The file the window says it is showing (VS Code and Kiro report the active editor's file), as a path.
        let documentPath: String?
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt that sends the person to the Accessibility list. Does nothing once allowed.
    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// The focused (or else main) window of the app with this process id. Nil without permission or without a window.
    static func info(pid: pid_t) -> Info? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)   // a busy app must not stall Gitzy
        guard let window = element(app, kAXFocusedWindowAttribute) ?? element(app, kAXMainWindowAttribute) else {
            return nil
        }
        let title = string(window, kAXTitleAttribute)
        let document = string(window, kAXDocumentAttribute).flatMap { text -> String? in
            guard let url = URL(string: text), url.isFileURL else { return nil }
            return url.path
        }
        return Info(title: title, documentPath: document)
    }

    private static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        guard let text = value as? String, !text.isEmpty else { return nil }
        return text
    }
}

/// Calls `onChange` when another app's focused window changes, or that window's title changes.
/// Event-driven (an AXObserver on the main run loop), no timer. Watches one app at a time.
final class FocusedWindowObserver {
    private var observer: AXObserver?
    private var pid: pid_t = 0
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    /// Starts watching this app, replacing the one before. Does nothing without the Accessibility permission.
    func observe(pid newPID: pid_t) {
        guard newPID != pid || observer == nil else { return }
        stop()
        guard FocusedWindow.isTrusted else { return }
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, refcon in
            guard let refcon else { return }
            Unmanaged<FocusedWindowObserver>.fromOpaque(refcon).takeUnretainedValue().onChange()
        }
        guard AXObserverCreate(newPID, callback, &created) == .success, let created else { return }
        let app = AXUIElementCreateApplication(newPID)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        for name in [kAXFocusedWindowChangedNotification, kAXMainWindowChangedNotification, kAXTitleChangedNotification] {
            AXObserverAddNotification(created, app, name as CFString, refcon)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .defaultMode)
        observer = created
        pid = newPID
    }

    func stop() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        observer = nil
        pid = 0
    }

    deinit { stop() }
}
