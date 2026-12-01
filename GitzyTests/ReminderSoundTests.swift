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

    @Test func installCopiesEverySoundAndRemovesOldOnes() throws {
        let folder = try TempFolder()
        let stale = folder.root.appendingPathComponent("GitzyNotif-Old.caf")
        let other = folder.root.appendingPathComponent("Someone Else.caf")
        try Data().write(to: stale)
        try Data().write(to: other)
        ReminderSoundTheme.installBundledSounds(from: .main, to: folder.root)
        let names = Set(try FileManager.default.contentsOfDirectory(atPath: folder.root.path))
        for theme in ReminderSoundTheme.allCases {
            #expect(names.contains(theme.fileName), "missing \(theme.fileName)")
        }
        #expect(!names.contains("GitzyNotif-Old.caf"))
        #expect(names.contains("Someone Else.caf"))
    }

    @Test func fileNamesFollowTheNamingRule() {
        #expect(ReminderSoundTheme.standard.fileName == "GitzyNotif-Default.caf")
        #expect(ReminderSoundTheme.minima.fileName == "GitzyNotif-Minima.caf")
        #expect(ReminderSoundTheme.phantom.title == "Phantom")
    }

    @Test func oldThemeNamesLoadAsTheRenamedOnes() throws {
        let muted = try JSONDecoder().decode(ReminderConfig.self, from: Data(#"{"soundTheme":"Muted"}"#.utf8))
        let lowTech = try JSONDecoder().decode(ReminderConfig.self, from: Data(#"{"soundTheme":"LowTech"}"#.utf8))
        #expect(muted.soundTheme == .phantom)
        #expect(lowTech.soundTheme == .minima)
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
