import Foundation
import Testing
@testable import Gitzy

struct ReminderTimeFieldTests {
    @Test func everyMinuteOfTheDaySurvivesThePicker() {
        for minutes in 0..<(24 * 60) {
            let date = TimeOfDayPicker.date(fromSeconds: minutes * 60)
            #expect(TimeOfDayPicker.seconds(from: date) == minutes * 60)
        }
    }
}
