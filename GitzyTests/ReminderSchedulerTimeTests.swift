import Foundation
import Testing
@testable import Gitzy

struct ReminderSchedulerTimeTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Manila") ?? .gmt
        return calendar
    }()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    @Test func minutesLeftCountsToMidnight() {
        #expect(ReminderScheduler.minutesLeft(in: at(11, 21, 30), calendar: calendar) == 150)
        #expect(ReminderScheduler.minutesLeft(in: at(11, 23, 59), calendar: calendar) == 1)
    }

    @Test func tomorrowStartsJustAfterMidnight() {
        let start = ReminderScheduler.startOfNextDay(after: at(11, 21), calendar: calendar)
        #expect(start == at(12, 0).addingTimeInterval(1))
    }
}
