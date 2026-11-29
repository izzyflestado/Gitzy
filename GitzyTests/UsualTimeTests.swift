import Foundation
import Testing
@testable import Gitzy

struct UsualTimeTests {
    /// A calendar with a fixed time zone, so the tests give the same answer on every Mac.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Manila") ?? .gmt
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    private func hms(_ hour: Int, _ minute: Int = 0) -> Int { hour * 3600 + minute * 60 }

    @Test func yesterdaysLastCommitIsTheUsualTime() {
        let commits = [date(10, 9), date(10, 22), date(10, 14)]
        #expect(UsualTime.secondsIntoDay(from: commits, now: date(11, 12), calendar: calendar) == hms(22))
    }

    @Test func todaysCommitsAreIgnored() {
        let commits = [date(10, 21), date(11, 8)]
        #expect(UsualTime.secondsIntoDay(from: commits, now: date(11, 12), calendar: calendar) == hms(21))
    }

    @Test func withNoCommitYesterdayTheMiddleOfTheRecentDaysIsUsed() {
        // Nov 7, 8 and 9 had last commits at 18:00, 23:00 and 20:00. Yesterday (Nov 10) had none.
        let commits = [date(7, 18), date(8, 23), date(9, 20), date(9, 11)]
        #expect(UsualTime.secondsIntoDay(from: commits, now: date(11, 12), calendar: calendar) == hms(20))
    }

    @Test func tooOldCommitsAreNotUsed() {
        let commits = [calendar.date(from: DateComponents(year: 2026, month: 10, day: 1, hour: 20)) ?? .distantPast]
        #expect(UsualTime.secondsIntoDay(from: commits, now: date(11, 12), calendar: calendar) == nil)
    }

    @Test func nothingToLearnFromGivesNil() {
        #expect(UsualTime.secondsIntoDay(from: [], now: date(11, 12), calendar: calendar) == nil)
        #expect(UsualTime.secondsIntoDay(from: [date(11, 9)], now: date(11, 12), calendar: calendar) == nil)
    }

    @Test func aCommitJustAfterMidnightBelongsToTheNewDay() {
        // 00:30 on Nov 10 is Nov 10's last commit, not Nov 9's.
        let commits = [date(9, 22), date(10, 0, 30)]
        #expect(UsualTime.secondsIntoDay(from: commits, now: date(11, 12), calendar: calendar) == hms(0, 30))
    }

    @Test func lastTimePerDayIsTheLatest() {
        let result = UsualTime.lastTimeByDay([date(10, 9), date(10, 22, 15), date(11, 7)], calendar: calendar)
        #expect(result["2026-11-10"] == hms(22, 15))
        #expect(result["2026-11-11"] == hms(7))
    }
}
