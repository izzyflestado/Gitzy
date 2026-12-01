import Foundation
import Testing
import UserNotifications
@testable import Gitzy

struct ReminderSoundTests {
    @Test func everyThemeHasASoundFileInTheApp() {
        let bundle = Bundle(for: BundleToken.self)
        let appBundle = Bundle.main
        for theme in ReminderSoundTheme.allCases {
            #expect(theme.url(in: appBundle) != nil || theme.url(in: bundle) != nil, "missing \(theme.fileName)")
        }
    }

    @Test func fileNamesFollowTheNamingRule() {
        #expect(ReminderSoundTheme.standard.fileName == "GitzyNotif-Default.caf")
        #expect(ReminderSoundTheme.lowTech.fileName == "GitzyNotif-LowTech.caf")
        #expect(ReminderSoundTheme.lowTech.title == "Low Tech")
    }

    @Test func defaultThemeIsTheDefault() {
        #expect(ReminderConfig().soundTheme == .standard)
    }

    @Test func savedSettingsWithoutAThemeUseTheDefault() throws {
        let config = try JSONDecoder().decode(ReminderConfig.self, from: Data(#"{"isEnabled":true}"#.utf8))
        #expect(config.soundTheme == .standard)
    }

    @Test func unknownThemeFallsBackToTheDefault() throws {
        let config = try JSONDecoder().decode(ReminderConfig.self, from: Data(#"{"soundTheme":"Nope"}"#.utf8))
        #expect(config.soundTheme == .standard)
    }

    @Test func themeSurvivesSavingAndLoading() throws {
        var config = ReminderConfig()
        config.soundTheme = .retro
        let loaded = try JSONDecoder().decode(ReminderConfig.self, from: JSONEncoder().encode(config))
        #expect(loaded.soundTheme == .retro)
    }

    @Test func permissionMapsFromMacOSStatus() {
        #expect(NotificationService.permission(for: .authorized) == .allowed)
        #expect(NotificationService.permission(for: .provisional) == .allowed)
        #expect(NotificationService.permission(for: .denied) == .denied)
        #expect(NotificationService.permission(for: .notDetermined) == .undecided)
    }
}

private final class BundleToken {}
