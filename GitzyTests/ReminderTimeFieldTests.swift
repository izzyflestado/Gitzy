import Foundation
import Testing
@testable import Gitzy

struct ReminderTimeFieldTests {
    @Test func hoursReadOnATwelveHourClock() {
        #expect(TimeOfDayPicker.hourLabel(0) == "12 AM")
        #expect(TimeOfDayPicker.hourLabel(7) == "7 AM")
        #expect(TimeOfDayPicker.hourLabel(12) == "12 PM")
        #expect(TimeOfDayPicker.hourLabel(19) == "7 PM")
        #expect(TimeOfDayPicker.hourLabel(23) == "11 PM")
        #expect(Set((0..<24).map(TimeOfDayPicker.hourLabel)).count == 24)
    }

    @Test func minutesHaveTwoDigits() {
        #expect(TimeOfDayPicker.minuteLabel(5) == ":05")
        #expect(TimeOfDayPicker.minuteLabel(57) == ":57")
    }

    @Test func everyMinuteOfTheDayCanBePicked() {
        var all = Set<Int>()
        for hour in 0..<24 { for minute in 0..<60 { all.insert(TimeOfDayPicker.seconds(hour: hour, minute: minute)) } }
        #expect(all.count == 24 * 60)
        #expect(TimeOfDayPicker.seconds(hour: 19, minute: 57) == 19 * 3600 + 57 * 60)
    }
}
