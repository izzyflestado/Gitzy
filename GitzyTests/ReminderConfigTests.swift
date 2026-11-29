import Foundation
import Testing
@testable import Gitzy

struct ReminderConfigTests {
    @Test func defaultsMatchTheDesign() {
        let config = ReminderConfig()
        #expect(config.isEnabled == false)
        #expect(ReminderConfig.leadMinutes == 30)
        #expect(ReminderConfig.fallbackSecondsIntoDay == 12 * 3600)
        #expect(ReminderConfig.earliestSecondsIntoDay == 10 * 3600)
        #expect(config.followUpMinutes == 60)
        #expect(config.playsSound)
        #expect(config.sanitized() == config)
    }

    @Test func repeatTimesReadAsHours() {
        #expect(ReminderConfig.followUpOptions.map(ReminderConfig.followUpLabel) == ["30 min", "45 min", "1 hr", "1 hr 30 min", "2 hr"])
    }

    @Test func outOfRangeValuesAreBroughtBack() {
        var config = ReminderConfig()
        config.followUpMinutes = 1
        let fixed = config.sanitized()
        #expect(fixed.followUpMinutes == 60)
    }

    @Test func theChoicesSurviveSavingAndLoading() throws {
        var config = ReminderConfig()
        config.isEnabled = true
        let data = try JSONEncoder().encode(config)
        #expect(try JSONDecoder().decode(ReminderConfig.self, from: data) == config)
    }
}
