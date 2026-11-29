import Foundation
import Testing
@testable import Gitzy

struct ReminderPlanTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Manila") ?? .gmt
        return calendar
    }()

    private func at(_ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: hour, minute: minute, second: second)) ?? .distantPast
    }

    private func plan(usual: Int?, _ edit: (inout ReminderConfig) -> Void = { _ in }) -> ReminderPlan {
        var config = ReminderConfig()
        edit(&config)
        return ReminderPlan.make(config: config, usualSecondsIntoDay: usual, on: at(12), calendar: calendar)
    }

    @Test func firstReminderIsHalfAnHourBeforeTheUsualTime() {
        let result = plan(usual: 22 * 3600)
        #expect(result.times == [at(21, 30), at(22, 30), at(23, 30)])
    }

    @Test func theFirstReminderIsAtNoonWhenNothingIsKnown() {
        // Noon is the time of the first reminder itself, with no lead taken off.
        #expect(plan(usual: nil).times.first == at(12))
    }

    @Test func noReminderBeforeTheEarliestTime() {
        // Someone who usually commits at 7 AM is not woken at 6:30.
        #expect(plan(usual: 7 * 3600).times.first == at(10))
    }

    @Test func aLateNightUsualTimeStillRemindsBeforeTheDayEnds() {
        // The next one would come after 11:55 PM, so there is only one.
        #expect(plan(usual: 23 * 3600 + 50 * 60).times == [at(23, 20)])
    }

    @Test func remindersContinueUntilTheDayIsNearlyOver() {
        let result = plan(usual: 18 * 3600)
        #expect(result.times == [at(17, 30), at(18, 30), at(19, 30), at(20, 30), at(21, 30), at(22, 30), at(23, 30)])
    }

    @Test func followUpSpacingIsConfigurable() {
        let result = plan(usual: 18 * 3600) { $0.followUpMinutes = 30 }
        #expect(Array(result.times.prefix(3)) == [at(17, 30), at(18), at(18, 30)])
        #expect(result.times.last == at(23, 30))
    }

    @Test func nothingIsDueBeforeTheFirstReminder() {
        let result = plan(usual: 22 * 3600)
        #expect(result.step(now: at(15), lastSent: nil) == .wait(until: at(21, 30)))
    }

    @Test func aDueReminderIsSent() {
        let result = plan(usual: 22 * 3600)
        #expect(result.step(now: at(21, 31), lastSent: nil) == .send(index: 0))
        #expect(result.step(now: at(21, 31), lastSent: at(21, 30, 5)) == .wait(until: at(22, 30)))
    }

    @Test func missedRemindersAreSkippedAndOnlyTheLatestIsSent() {
        // The Mac slept through the first two.
        let result = plan(usual: 22 * 3600)
        #expect(result.step(now: at(22, 45), lastSent: nil) == .send(index: 1))
        #expect(result.step(now: at(22, 45), lastSent: at(22, 45)) == .wait(until: at(23, 30)))
    }

    @Test func afterTheLastReminderTheDayIsFinished() {
        let result = plan(usual: 22 * 3600)
        #expect(result.step(now: at(23, 40), lastSent: at(23, 30, 2)) == .finished)
    }

    @Test func changingTheTimeLaterInTheDayDoesNotSkipTheNewReminder() {
        // Two reminders went out at 6:00 and 6:30 PM. The set time is then changed to 7:45 PM at 7:40 PM.
        let changed = plan(usual: nil) { $0.mode = .setTime; $0.setTimeSecondsIntoDay = 19 * 3600 + 45 * 60; $0.followUpMinutes = 30 }
        #expect(changed.step(now: at(19, 40), lastSent: at(18, 30)) == .wait(until: at(19, 45)))
        #expect(changed.step(now: at(19, 45), lastSent: at(18, 30)) == .send(index: 0))
    }

    @Test func levelsGetMoreUrgent() {
        let result = plan(usual: 22 * 3600)
        #expect(result.level(of: 0) == .first)
        #expect(result.level(of: 1) == .followUp)
        #expect(result.level(of: 2) == .lastChance)
    }

    @Test func setTimeModeIgnoresWhatWasLearned() {
        let result = plan(usual: 22 * 3600) { $0.mode = .setTime; $0.setTimeSecondsIntoDay = 18 * 3600 + 10 * 60 }
        #expect(result.times.first == at(18, 10))
        #expect(plan(usual: nil) { $0.mode = .setTime; $0.setTimeSecondsIntoDay = 18 * 3600 + 10 * 60 }.times.first == at(18, 10))
    }

    @Test func setTimeModeMayBeBeforeTenAM() {
        #expect(plan(usual: nil) { $0.mode = .setTime; $0.setTimeSecondsIntoDay = 7 * 3600 }.times.first == at(7))
    }

    @Test func habitsModeIgnoresTheSetTime() {
        #expect(plan(usual: 22 * 3600) { $0.mode = .behavior; $0.setTimeSecondsIntoDay = 18 * 3600 }.times.first == at(21, 30))
    }

    @Test func bothModeRemindsAtTheSetTimeAndTheLearnedTime() {
        let result = plan(usual: 22 * 3600) { $0.mode = .hybrid; $0.setTimeSecondsIntoDay = 18 * 3600 + 10 * 60 }
        #expect(result.times.contains(at(18, 10)))
        #expect(result.times.contains(at(21, 30)))
    }

    @Test func aRepeatRightBeforeTheNextRunIsLeftOut() {
        // 21:10 is only 20 minutes before 21:30 (less than half of 60), so it is dropped.
        let result = plan(usual: 22 * 3600) { $0.mode = .hybrid; $0.setTimeSecondsIntoDay = 18 * 3600 + 10 * 60 }
        #expect(result.times == [at(18, 10), at(19, 10), at(20, 10), at(21, 30), at(22, 30), at(23, 30)])
    }

    @Test func bothModeWhenLearnedIsEarlierRemindsAtBoth() {
        let result = plan(usual: 18 * 3600) { $0.mode = .hybrid; $0.setTimeSecondsIntoDay = 21 * 3600 }
        #expect(result.times.contains(at(17, 30)))
        #expect(result.times.contains(at(21)))
        #expect(result.times == result.times.sorted())
    }

    @Test func bothModeWithTheSameTimeTwiceSendsOnce() {
        let result = plan(usual: 22 * 3600) { $0.mode = .hybrid; $0.setTimeSecondsIntoDay = 21 * 3600 + 30 * 60 }
        #expect(result.times == [at(21, 30), at(22, 30), at(23, 30)])
    }

    @Test func bothModeUsesTheSetTimeWhenNothingIsLearned() {
        #expect(plan(usual: nil) { $0.mode = .hybrid; $0.setTimeSecondsIntoDay = 19 * 3600 }.times.first == at(19))
    }

    @Test func repeatsStillFollowInEveryMode() {
        for mode in ReminderMode.allCases {
            let result = plan(usual: 22 * 3600) { $0.mode = mode; $0.setTimeSecondsIntoDay = 18 * 3600; $0.followUpMinutes = 90 }
            #expect(result.times.count >= 2)
            #expect(result.times[1].timeIntervalSince(result.times[0]) == 90 * 60)
        }
    }
}
