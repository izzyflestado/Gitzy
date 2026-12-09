import AppKit
import Observation

/// The global keyboard shortcuts: which keys do what, registering them with the system, and carrying them out.
///
/// Which repository: the same question the branch widget asks. The editor in front (Xcode, VS Code or Kiro) is asked
/// which project it has open, and the answer is matched against the saved projects. When Gitzy or another app is in
/// front, the editor that was in front last is asked. If the editor cannot be asked, the last repository found is used.
/// A project that is not saved in Gitzy is never opened.
///
/// The shortcuts are kept in `shortcuts` and saved as they are changed, so the Settings window can edit them
/// later with `setShortcut`. They start as ⌥⇧[ ⌥⇧] ⌥⇧\ .
@Observable
final class ShortcutController {
    /// Whether the shortcuts are switched on. Remembered between launches.
    private(set) var isEnabled = true
    private(set) var shortcuts: [ShortcutAction: KeyShortcut] = ShortcutBindings.defaults
    /// Shortcuts the system would not register (the keys already belong to another app), with the reason.
    private(set) var problems: [ShortcutAction: String] = [:]
    /// True while the Settings window is listening for new keys. The global shortcuts are switched off for that time,
    /// so typing the keys of an existing shortcut is read as typing, not as that shortcut firing.
    private(set) var isRecording = false

    private let projects: ProjectStore
    private let hotKeys = GlobalHotKeys.shared

    /// The editor that most recently came to the front.
    @ObservationIgnored private var lastEditor: CodeEditor?
    /// The saved project the last successful question found.
    @ObservationIgnored private var lastProjectPath: String?
    @ObservationIgnored private var observer: NSObjectProtocol?
    /// Opens (or closes) Gitzy's own menu bar window. The app sets it once that window exists.
    @ObservationIgnored var openMenu: (() -> Void)?
    /// The GitHub username Gitzy is connected as, or nil when no account is connected. The app sets it at launch.
    @ObservationIgnored var githubLogin: (() -> String?)?

    private static let enabledKey = "shortcutsEnabled"
    private static let bindingsKey = "shortcutBindings"

    init(projects: ProjectStore) {
        self.projects = projects
        if let saved = UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool {
            isEnabled = saved
        }
        shortcuts = ShortcutBindings.decode(UserDefaults.standard.data(forKey: Self.bindingsKey))

        if let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier {
            lastEditor = CodeEditor(bundleID: id)
        }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bundleID = app?.bundleIdentifier
            guard let self else { return }
            Task { @MainActor in self.appBecameFrontmost(bundleID: bundleID) }
        }

        registerAll()
    }

    // MARK: Changing the settings

    func shortcut(for action: ShortcutAction) -> KeyShortcut {
        shortcuts[action] ?? action.defaultShortcut
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        registerAll()
    }

    /// Gives one action new keys. Returns nil when it was saved, or the reason it was refused.
    ///
    /// Refused: keys without ⌘, ⌥ or ⌃ (they would fire while typing), and keys another of Gitzy's own shortcuts uses.
    @discardableResult
    func setShortcut(_ typed: KeyShortcut, for action: ShortcutAction) -> String? {
        guard action.isEditable else {
            return "These keys can't be changed."
        }
        let shortcut = action.normalized(typed)
        guard shortcut.isAllowed else {
            return "Use at least one of ⌘, ⌥ or ⌃ with the key."
        }
        let mine = Set(action.keys(for: shortcut))
        if let other = ShortcutAction.allCases.first(where: { candidate in
            candidate != action && !mine.isDisjoint(with: candidate.keys(for: self.shortcut(for: candidate)))
        }) {
            return "\(action.display(shortcut)) is already used by \"\(other.title)\"."
        }
        shortcuts[action] = shortcut
        saveShortcuts()
        registerAll()
        return nil
    }

    /// Puts every shortcut back to its default.
    func resetShortcuts() {
        shortcuts = ShortcutBindings.defaults
        saveShortcuts()
        registerAll()
    }

    /// The Settings window calls this with true when it starts listening for keys, and false when it stops.
    func setRecording(_ on: Bool) {
        guard isRecording != on else { return }
        isRecording = on
        if on {
            hotKeys.unregisterAll()
        } else {
            registerAll()
        }
    }

    // MARK: Registering

    /// Starts again from nothing, so the system always holds exactly what the settings say.
    private func registerAll() {
        hotKeys.unregisterAll()
        problems = [:]
        guard isEnabled, !isRecording else { return }

        for action in ShortcutAction.allCases {
            // Most actions are one key combination. "Open project 1 to 10" is ten, and `number` says which was pressed.
            for (index, keys) in action.keys(for: shortcut(for: action)).enumerated() {
                let result = hotKeys.register(keys) { [weak self] in
                    self?.perform(action, number: index + 1)
                }
                switch result {
                case .registered:
                    break
                case .alreadyTaken:
                    problems[action] = "These keys are already used by another app or by macOS."
                case .failed(let code):
                    problems[action] = "macOS would not register these keys (error \(code))."
                }
            }
        }
    }

    /// Only the shortcuts that differ from the default are saved, so an action nobody changed keeps following the
    /// default, and Restore Defaults leaves nothing behind.
    private func saveShortcuts() {
        let changed = shortcuts.filter { $0.value != $0.key.defaultShortcut }
        if changed.isEmpty {
            UserDefaults.standard.removeObject(forKey: Self.bindingsKey)
        } else {
            UserDefaults.standard.set(ShortcutBindings.encode(changed), forKey: Self.bindingsKey)
        }
    }

    // MARK: Carrying out

    /// `number` says which of an action's keys was pressed, counted from 1. Only the numbered action has more than one.
    private func perform(_ action: ShortcutAction, number: Int) {
        // Opening Gitzy's own window needs no repository, so no editor is asked anything.
        if action == .openMenu {
            openMenu?()
            return
        }
        // Opening the profile needs no repository either, only the connected GitHub account.
        if action == .openGitHubProfile {
            openGitHubProfile()
            return
        }
        // The numbered action opens the project at a place in the list, so no editor is asked either.
        if action == .openProjectByNumber {
            openProject(atPosition: number)
            return
        }
        Task {
            // Nothing to open (no editor in front, or a project that is not saved): a beep, because Gitzy has no window to say it in.
            guard let path = await activeProjectPath() else {
                NSSound.beep()
                return
            }
            let project = GitProject(path: path)
            switch action {
            case .openInFinder: projects.openInFinder(project)
            case .openInTerminal: projects.openInTerminal(project)
            case .openInIDE: projects.openInIDE(project)
            case .openOnGitHub: openOnGitHub(path: path)
            case .openMenu, .openProjectByNumber, .openGitHubProfile: break   // handled above
            }
        }
    }

    /// Opens the connected account's profile page in the browser. Beeps when no account is connected.
    private func openGitHubProfile() {
        guard let login = githubLogin?(), let url = URL(string: "https://github.com/\(login)") else {
            NSSound.beep()
            return
        }
        NSWorkspace.shared.open(url)
    }
    /// Opens the project the editor has open on GitHub. Beeps when it has no GitHub address.
    private func openOnGitHub(path: String) {
        guard let row = projects.rows.first(where: { $0.project.path == path }), row.status.githubURL != nil else {
            NSSound.beep()
            return
        }
        projects.openOnGitHub(row)
    }

    /// Opens the project at a place in the Projects list on GitHub, counted from 1 at the top. `rows` is already in
    /// the list's current sort order, and no filter or search is applied to it. Beeps when nothing is in that
    /// place (fewer projects than the number) or the project has no GitHub address.
    private func openProject(atPosition number: Int) {
        guard let row = ProjectPosition.item(at: number, in: projects.rows), row.status.githubURL != nil else {
            NSSound.beep()
            return
        }
        projects.openOnGitHub(row)
    }

    // MARK: Which repository

    private func appBecameFrontmost(bundleID: String?) {
        guard let bundleID, let editor = CodeEditor(bundleID: bundleID) else { return }
        lastEditor = editor
    }

    /// The editor in front right now, or the one that was in front last.
    private func editorToAsk() -> CodeEditor? {
        if let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, let editor = CodeEditor(bundleID: id) {
            return editor
        }
        return lastEditor
    }

    /// The saved project the editor has open, asked right now, so this works whether or not the widget is showing.
    private func activeProjectPath() async -> String? {
        // A project whose folder has gone is not worth opening.
        let saved = projects.rows.filter { !$0.status.isMissing }.map(\.project.path)

        guard let editor = editorToAsk() else { return remembered(in: saved) }

        let detection: Detection
        switch editor {
        case .xcode:
            detection = XcodeDetector.activeDocument()
        case .vscode, .kiro:
            // Ask the focused window, like the branch widget does. storage.json only records the window that last lost
            // focus, so on its own it is one switch behind when the editor has two projects open.
            var pid: pid_t?
            if let front = NSWorkspace.shared.frontmostApplication, CodeEditor(bundleID: front.bundleIdentifier ?? "") == editor {
                pid = front.processIdentifier
            }
            detection = await Task.detached { BranchWidgetController.focusedFolder(pid: pid, projects: saved, for: editor) }.value
        }

        switch detection {
        case .found(let path):
            // The editor answered. If it is a project Gitzy does not have, the answer is "none", not the last one.
            guard let match = ProjectMatcher.match(path: path, in: saved) else { return nil }
            lastProjectPath = match
            return match
        case .unavailable:
            return remembered(in: saved)
        }
    }

    private func remembered(in saved: [String]) -> String? {
        guard let path = lastProjectPath, saved.contains(path) else { return nil }
        return path
    }
}
