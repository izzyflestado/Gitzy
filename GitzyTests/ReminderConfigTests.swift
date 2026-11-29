import Foundation
import Testing
@testable import Gitzy

struct ReminderConfigTests {
    @Test func defaultsMatchTheDesign() {
        let config = ReminderConfig()
        #expect(config.isEnabled == false)
        #expect(config.leadMinutes == 30)
        #expect(config.fallbackSecondsIntoDay == 20 * 3600)
        #expect(config.earliestSecondsIntoDay == 9 * 3600)
        #expect(config.followUpMinutes == 60)
        #expect(config.maxReminders == 3)
        #expect(config.playsSound)
        #expect(config.sanitized() == config)
    }

    @Test func outOfRangeValuesAreBroughtBack() {
        var config = ReminderConfig()
        config.leadMinutes = 7
        config.followUpMinutes = 1
        config.maxReminders = 40
        config.fallbackSecondsIntoDay = 99 * 3600
        config.earliestSecondsIntoDay = -5
        let fixed = config.sanitized()
        #expect(fixed.leadMinutes == 30)
        #expect(fixed.followUpMinutes == 60)
        #expect(fixed.maxReminders == 5)
        #expect(fixed.fallbackSecondsIntoDay == 23 * 3600 + 59 * 60)
        #expect(fixed.earliestSecondsIntoDay == 0)
    }

    @Test func timesKeepTheExactMinute() {
        var config = ReminderConfig()
        config.fallbackSecondsIntoDay = 6 * 3600 + 10 * 60
        #expect(config.sanitized().fallbackSecondsIntoDay == 6 * 3600 + 10 * 60)
    }

    @Test func theChoicesSurviveSavingAndLoading() throws {
        var config = ReminderConfig()
        config.isEnabled = true
        config.maxReminders = 4
        let data = try JSONEncoder().encode(config)
        #expect(try JSONDecoder().decode(ReminderConfig.self, from: data) == config)
    }
}
