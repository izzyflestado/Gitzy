import Foundation
import UserNotifications

/// The sound themes a reminder can play. Each one is a short `.caf` file in the app's resources, named
/// `GitzyNotif-<raw value>.caf` (see the Sounds folder in the project).
nonisolated enum ReminderSoundTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case standard = "Default"
    case arcade = "Arcade"
    case lowTech = "LowTech"
    case muted = "Muted"
    case retro = "Retro"
    case wave = "Wave"

    var id: String { rawValue }

    /// The name shown in Settings.
    var title: String {
        switch self {
        case .lowTech: return "Low Tech"
        default: return rawValue
        }
    }

    /// The file name inside the app, like "GitzyNotif-Arcade.caf".
    var fileName: String { "GitzyNotif-\(rawValue).caf" }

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
