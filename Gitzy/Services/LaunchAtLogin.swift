import Foundation
import ServiceManagement

/// Starting Gitzy when you log in to your Mac. macOS keeps this switch itself (it also shows in System Settings,
/// under General, Login Items), so Gitzy stores nothing and always asks macOS for the current answer.
enum LaunchAtLogin {
    enum State: Equatable {
        case on
        case off
        /// Registered, but the person has to approve it in System Settings, Login Items.
        case needsApproval
    }

    static var state: State {
        switch SMAppService.mainApp.status {
        case .enabled: return .on
        case .requiresApproval: return .needsApproval
        case .notRegistered, .notFound: return .off
        @unknown default: return .off
        }
    }

    /// Turns it on or off. Throws what macOS says when it refuses.
    static func set(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    static func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
