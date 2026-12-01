import Foundation
import UserNotifications

/// The sound themes a reminder can play. Each one is a short `.caf` file in the app's resources, named
/// `GitzyNotif-<raw value>.caf` (see the Sounds folder in the project).
nonisolated enum ReminderSoundTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case standard = "Default"
    case arcade = "Arcade"
    case minima = "Minima"
    case phantom = "Phantom"
    case retro = "Retro"
    case wave = "Wave"

    var id: String { rawValue }

    /// The name shown in Settings.
    var title: String { rawValue }

    /// Names saved by older versions, before themes were renamed.
    private static let renamed = ["Muted": ReminderSoundTheme.phantom, "LowTech": .minima]

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let theme = ReminderSoundTheme(rawValue: raw) ?? Self.renamed[raw] else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown sound theme \(raw)"))
        }
        self = theme
    }

    /// The file name inside the app, like "GitzyNotif-Arcade.caf".
    var fileName: String { "GitzyNotif-\(rawValue).caf" }

    /// `~/Library/Sounds`, where macOS looks for notification sounds. It does not find sounds inside Gitzy itself, so
    /// `installBundledSounds` copies them here.
    static var userSoundsFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Sounds", isDirectory: true)
    }

    /// Copies every theme's sound from the app into `folder`, replacing a copy that differs in size or is older, and
    /// removes `GitzyNotif-` files that no theme uses any more (for example after a theme is renamed).
    /// Run it at launch, before any reminder can play.
    static func installBundledSounds(
        from bundle: Bundle = .main,
        to folder: URL = userSoundsFolder,
        fileManager: FileManager = .default
    ) {
        try? fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let wanted = Set(allCases.map(\.fileName))
        for theme in allCases {
            guard let source = theme.url(in: bundle) else { continue }
            let target = folder.appendingPathComponent(theme.fileName)
            if isSame(source, target, fileManager) { continue }
            try? fileManager.removeItem(at: target)
            try? fileManager.copyItem(at: source, to: target)
        }
        let existing = (try? fileManager.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in existing where name.hasPrefix("GitzyNotif-") && !wanted.contains(name) {
            try? fileManager.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    /// True when `target` exists with the same size as `source` and is not older than it.
    private static func isSame(_ source: URL, _ target: URL, _ fileManager: FileManager) -> Bool {
        guard let a = try? fileManager.attributesOfItem(atPath: source.path),
              let b = try? fileManager.attributesOfItem(atPath: target.path) else { return false }
        let sameSize = (a[.size] as? Int) == (b[.size] as? Int)
        let sourceDate = a[.modificationDate] as? Date ?? .distantPast
        let targetDate = b[.modificationDate] as? Date ?? .distantPast
        return sameSize && targetDate >= sourceDate
    }

    /// Where the sound file is inside the app, or nil when it is missing.
    func url(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "GitzyNotif-\(rawValue)", withExtension: "caf")
    }

    /// The sound a notification plays. macOS's default sound is only used when this theme's file is missing.
    func notificationSound(in bundle: Bundle = .main) -> UNNotificationSound {
        guard url(in: bundle) != nil else { return .default }
        return UNNotificationSound(named: UNNotificationSoundName(rawValue: fileName))
    }
}
