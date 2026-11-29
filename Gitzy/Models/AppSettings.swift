import AppKit

/// User settings stored in UserDefaults. The GitHub token is NOT here; it lives only in its own private file (see TokenFile).
@Observable
final class AppSettings {
    private static let terminalKey = "terminalAppPath"
    private static let refreshKey = "refreshIntervalMinutes"
    private static let positionKey = "widgetPosition"
    private static let scaleKey = "widgetScale"
    private static let backgroundKey = "widgetBackground"
    private static let textColorKey = "widgetTextColor"
    private static let builtInTerminalID = "com.apple.Terminal"
    private static let opacityKey = "widgetOpacity"
    private static let ideKey = "ideAppPath"
    private static let tabKeysKey = "popoverTabKeys"
    private static let reminderKey = "reminderConfig"
    /// The keys that switch the menu's tabs (Projects, Widget, GitHub), as they come out of the box.
    static let defaultTabKeys = ["l", ";", "'"]

    /// Minutes between automatic GitHub refreshes. 0 means manual only.
    static let refreshOptions = [15, 30, 60, 0]

    /// How much smaller or bigger than normal (1.0) the branch widget can be made.
    static let widgetScaleRange: ClosedRange<Double> = 0.75...1.75
    /// Lowest is 25%, so the widget can never fade out of sight.
    static let widgetOpacityRange: ClosedRange<Double> = 0.25...1.0

    static func intervalLabel(_ minutes: Int) -> String {
        minutes == 0 ? "Manual only" : "\(minutes) min"
    }

    private(set) var terminalAppPath: String?
    private(set) var ideAppPath: String?
    private(set) var refreshIntervalMinutes = 30
    private(set) var widgetPosition: WidgetPosition = .topRight
    private(set) var widgetScale = 1.0
    private(set) var widgetOpacity = 1.0
    private(set) var widgetBackground: RGBAColor?
    /// One plain key per tab, in the order Projects, Widget, GitHub. No two are the same.
    private(set) var tabKeys = AppSettings.defaultTabKeys
    /// Colour of the widget's text. Nil means the default (soft white).
    private(set) var widgetTextColor: RGBAColor?
    /// The streak reminder choices. Off until the person turns it on.
    private(set) var reminderConfig = ReminderConfig()
    /// Called after any change to `reminderConfig`, so the reminders can plan again.
    @ObservationIgnored var onReminderConfigChange: (() -> Void)?

    init() {
        terminalAppPath = UserDefaults.standard.string(forKey: Self.terminalKey)
        ideAppPath = UserDefaults.standard.string(forKey: Self.ideKey)
        if let saved = UserDefaults.standard.object(forKey: Self.refreshKey) as? Int,
           Self.refreshOptions.contains(saved) {
            refreshIntervalMinutes = saved
        }
        if let raw = UserDefaults.standard.string(forKey: Self.positionKey),
           let saved = WidgetPosition(rawValue: raw) {
            widgetPosition = saved
        }
        if let saved = UserDefaults.standard.object(forKey: Self.scaleKey) as? Double {
            widgetScale = Self.clampedScale(saved)
        }
        if let saved = UserDefaults.standard.object(forKey: Self.opacityKey) as? Double {
            widgetOpacity = Self.clampedOpacity(saved)
        }
        if let saved = UserDefaults.standard.stringArray(forKey: Self.tabKeysKey),
           saved.count == Self.defaultTabKeys.count,
           saved.allSatisfy({ $0.count == 1 }),
           Set(saved).count == saved.count {
            tabKeys = saved
        }
        if let data = UserDefaults.standard.data(forKey: Self.reminderKey),
           let saved = try? JSONDecoder().decode(ReminderConfig.self, from: data) {
            reminderConfig = saved.sanitized()
        }
        widgetBackground = UserDefaults.standard.string(forKey: Self.backgroundKey).flatMap { RGBAColor(hex: $0) }
        widgetTextColor = UserDefaults.standard.string(forKey: Self.textColorKey).flatMap { RGBAColor(hex: $0) }
    }

    /// Sets the key for one tab (0 Projects, 1 Widget, 2 GitHub). Returns why it was refused, or nil when it was kept.
    /// A key already used by another tab is refused, so each key always does one thing.
    func setTabKey(_ key: String, at index: Int) -> String? {
        guard tabKeys.indices.contains(index), key.count == 1 else { return "Press a single key." }
        if let other = tabKeys.firstIndex(of: key), other != index {
            return "\(key.uppercased()) already switches to another tab."
        }
        tabKeys[index] = key
        UserDefaults.standard.set(tabKeys, forKey: Self.tabKeysKey)
        return nil
    }
    /// Changes the streak reminder choices. Anything out of range is brought back to an allowed value.
    func updateReminders(_ edit: (inout ReminderConfig) -> Void) {
        var changed = reminderConfig
        edit(&changed)
        changed = changed.sanitized()
        guard changed != reminderConfig else { return }
        reminderConfig = changed
        if let data = try? JSONEncoder().encode(changed) {
            UserDefaults.standard.set(data, forKey: Self.reminderKey)
        }
        onReminderConfigChange?()
    }
    func resetTabKeys() {
        tabKeys = Self.defaultTabKeys
        UserDefaults.standard.removeObject(forKey: Self.tabKeysKey)
    }
    func setRefreshInterval(_ minutes: Int) {
        guard Self.refreshOptions.contains(minutes) else { return }
        refreshIntervalMinutes = minutes
        UserDefaults.standard.set(minutes, forKey: Self.refreshKey)
    }

    func setWidgetPosition(_ position: WidgetPosition) {
        widgetPosition = position
        UserDefaults.standard.set(position.rawValue, forKey: Self.positionKey)
    }

    func setWidgetScale(_ value: Double) {
        let clamped = Self.clampedScale(value)
        widgetScale = clamped
        UserDefaults.standard.set(clamped, forKey: Self.scaleKey)
    }

    /// Pass nil to go back to the plain glass.
    func setWidgetBackground(_ color: RGBAColor?) {
        widgetBackground = color
        Self.save(color, forKey: Self.backgroundKey)
    }

    /// Pass nil to go back to the default text colour.
    func setWidgetTextColor(_ color: RGBAColor?) {
        widgetTextColor = color
        Self.save(color, forKey: Self.textColorKey)
    }

    /// Size and both colours back to how they came. The position is not part of this.
    func resetWidgetAppearance() {
        setWidgetScale(1)
        setWidgetBackground(nil)
        setWidgetTextColor(nil)
        setWidgetOpacity(1)
    }
    func setWidgetOpacity(_ value: Double) {
        let clamped = Self.clampedOpacity(value)
        widgetOpacity = clamped
        UserDefaults.standard.set(clamped, forKey: Self.opacityKey)
    }

    /// Pass nil to go back to Apple's Terminal.
    func setTerminalApp(_ url: URL?) {
        terminalAppPath = url?.path
        UserDefaults.standard.set(url?.path, forKey: Self.terminalKey)
    }

    /// The chosen terminal, or Apple's Terminal when none is chosen or the chosen app no longer exists.
    var terminalAppURL: URL? {
        if let path = terminalAppPath, FileManager.default.fileExists(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.builtInTerminalID)
    }

    var terminalName: String {
        terminalAppURL?.deletingPathExtension().lastPathComponent ?? "none found"
    }

    /// Pass nil to go back to the automatic choice (VS Code if it is installed, otherwise Xcode).
    func setIDEApp(_ url: URL?) {
        ideAppPath = url?.path
        UserDefaults.standard.set(url?.path, forKey: Self.ideKey)
    }

    /// The code editor for this project. A chosen editor always wins (while it is still installed).
    /// With none chosen ("Automatic"), the project decides: Xcode for an Xcode project or Swift package,
    /// otherwise VS Code, and whichever of the two is installed when only one is. Nil when there is neither.
    func ideAppURL(forProjectAt projectPath: String) -> URL? {
        if let chosen = ideAppPath, FileManager.default.fileExists(atPath: chosen) {
            return URL(fileURLWithPath: chosen)
        }
        let folder = URL(fileURLWithPath: projectPath, isDirectory: true)
        for id in IDETarget.automaticOrder(forFolder: folder) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return url }
        }
        return nil
    }

    // MARK: Private

    private static func clampedScale(_ value: Double) -> Double {
        min(max(value, widgetScaleRange.lowerBound), widgetScaleRange.upperBound)
    }
    
    private static func clampedOpacity(_ value: Double) -> Double {
        min(max(value, widgetOpacityRange.lowerBound), widgetOpacityRange.upperBound)
    }

    private static func save(_ color: RGBAColor?, forKey key: String) {
        if let color {
            UserDefaults.standard.set(color.hex, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
