import Foundation
import Observation
import UserNotifications

/// Shows macOS notifications (the banners in the corner and the Notification Center sidebar), with a sound.
///
/// It only asks macOS for permission when `requestPermission()` is called, so nothing pops up until the person
/// turns reminders on. It is also the notification centre's delegate, which is what lets a banner show while Gitzy's
/// own menu is open (macOS hides notifications from the frontmost app unless the app says otherwise).
@Observable
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    nonisolated enum Permission: Equatable {
        /// Not asked yet, or not read yet.
        case undecided
        case allowed
        /// The person said no, or switched Gitzy off in System Settings.
        case denied
    }

    private(set) var permission: Permission = .undecided

    @ObservationIgnored private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
        Task { await refreshPermission() }
    }

    // MARK: Permission

    /// Reads what macOS currently allows. It changes when the person edits it in System Settings, so call it again
    /// whenever the answer matters.
    func refreshPermission() async {
        let settings = await center.notificationSettings()
        permission = Self.permission(for: settings.authorizationStatus)
    }

    /// Asks macOS for permission to show banners and play sounds. macOS only shows its question the first time.
    /// Returns true when notifications are allowed afterwards.
    @discardableResult
    func requestPermission() async -> Bool {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        await refreshPermission()
        return permission == .allowed
    }

    nonisolated static func permission(for status: UNAuthorizationStatus) -> Permission {
        switch status {
        case .authorized, .provisional, .ephemeral: return .allowed
        case .denied: return .denied
        case .notDetermined: return .undecided
        @unknown default: return .undecided
        }
    }

    // MARK: Sending

    /// Shows a notification now. A notification Gitzy showed earlier with the same `group` is taken away first, so they
    /// never pile up. Each one gets its own identifier: macOS treats a repeated identifier as an update of the one
    /// on screen and then shows no banner, only the sound.
    /// Does nothing when macOS has not allowed notifications.
    func send(title: String, body: String, group: String, playSound: Bool = true) async {
        await refreshPermission()
        guard permission == .allowed else { return }
        await removeDelivered(inGroup: group)
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if playSound { content.sound = Self.sound() }
        let request = UNNotificationRequest(identifier: "\(group).\(UUID().uuidString)", content: content, trigger: nil)
        try? await center.add(request)
    }

    /// Takes back notifications Gitzy already showed in `group`, for example once today's square on the graph is lit.
    func removeDelivered(inGroup group: String) async {
        let delivered = await center.deliveredNotifications()
        let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix(group + ".") }
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// The custom reminder sound when one is installed (see ReminderSound), and macOS's default sound otherwise.
    private static func sound() -> UNNotificationSound {
        if let file = ReminderSound.customFileName(in: ReminderSound.searchFolders()) {
            return UNNotificationSound(named: UNNotificationSoundName(rawValue: file))
        }
        return .default
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Show the banner and play the sound even when Gitzy is the frontmost app.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
