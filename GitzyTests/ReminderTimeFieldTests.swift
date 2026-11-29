import Foundation
import Testing
@testable import Gitzy

struct ReminderTimeFieldTests {
    @Test func aTimeSurvivesTheRoundTripWithItsExactMinute() {
        for seconds in [0, 6 * 3600 + 10 * 60, 12 * 3600, 20 * 3600 + 7 * 60, 23 * 3600 + 59 * 60] {
            let date = RemindersSettingsSection.date(fromSeconds: seconds)
            #expect(RemindersSettingsSection.seconds(from: date) == seconds)
        }
    }
}
