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

    @Test func settingsSavedBeforeTheModeExistedStillLoad() throws {
        let old = #"{"isEnabled":true,"followUpMinutes":30,"playsSound":false}"#
        let loaded = try JSONDecoder().decode(ReminderConfig.self, from: Data(old.utf8))
        #expect(loaded.isEnabled)
        #expect(loaded.followUpMinutes == 30)
        #expect(loaded.playsSound == false)
        #expect(loaded.mode == .behavior)
        #expect(loaded.setTimeSecondsIntoDay == 20 * 3600)
    }

    @Test func theSetTimeKeepsTheExactMinute() {
        var config = ReminderConfig()
        config.setTimeSecondsIntoDay = 6 * 3600 + 10 * 60
        #expect(config.sanitized().setTimeSecondsIntoDay == 6 * 3600 + 10 * 60)
        config.setTimeSecondsIntoDay = 99 * 3600
        #expect(config.sanitized().setTimeSecondsIntoDay == 23 * 3600 + 59 * 60)
    }
}
