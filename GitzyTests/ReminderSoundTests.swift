import Foundation
import Testing
import UserNotifications
@testable import Gitzy

struct ReminderSoundTests {
    @Test func findsNothingWhenThereIsNoFile() throws {
        let folder = try TempFolder()
        #expect(ReminderSound.customFileName(in: [folder.root]) == nil)
    }

    @Test func findsTheCustomFile() throws {
        let folder = try TempFolder()
        try Data().write(to: folder.root.appendingPathComponent("GitzyReminder.wav"))
        #expect(ReminderSound.customFileName(in: [folder.root]) == "GitzyReminder.wav")
    }

    @Test func earlierFolderWins() throws {
        let first = try TempFolder()
        let second = try TempFolder()
        try Data().write(to: first.root.appendingPathComponent("GitzyReminder.aiff"))
        try Data().write(to: second.root.appendingPathComponent("GitzyReminder.caf"))
        #expect(ReminderSound.customFileName(in: [first.root, second.root]) == "GitzyReminder.aiff")
    }

    @Test func otherFileNamesAreIgnored() throws {
        let folder = try TempFolder()
        try Data().write(to: folder.root.appendingPathComponent("Other.caf"))
        #expect(ReminderSound.customFileName(in: [folder.root]) == nil)
    }

    @Test func permissionMapsFromMacOSStatus() {
        #expect(NotificationService.permission(for: .authorized) == .allowed)
        #expect(NotificationService.permission(for: .provisional) == .allowed)
        #expect(NotificationService.permission(for: .denied) == .denied)
        #expect(NotificationService.permission(for: .notDetermined) == .undecided)
    }
}
