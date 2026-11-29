import Foundation
import Testing
@testable import Gitzy

struct ReminderTimeFieldTests {
    private func hm(_ hour: Int, _ minute: Int = 0) -> Int { hour * 3600 + minute * 60 }

    @Test func timesAreWrittenWithTheExactMinute() {
        #expect(ReminderTimeText.format(secondsIntoDay: hm(19, 50)) == "7:50 PM")
        #expect(ReminderTimeText.format(secondsIntoDay: hm(6, 10)) == "6:10 AM")
        #expect(ReminderTimeText.format(secondsIntoDay: 0) == "12:00 AM")
        #expect(ReminderTimeText.format(secondsIntoDay: hm(12)) == "12:00 PM")
        #expect(ReminderTimeText.format(secondsIntoDay: hm(23, 59)) == "11:59 PM")
    }

    @Test func commonWaysOfTypingATimeAreUnderstood() {
        #expect(ReminderTimeText.parse("7:50 PM") == hm(19, 50))
        #expect(ReminderTimeText.parse("7:50pm") == hm(19, 50))
        #expect(ReminderTimeText.parse(" 7:50 p ") == hm(19, 50))
        #expect(ReminderTimeText.parse("7pm") == hm(19))
        #expect(ReminderTimeText.parse("7.50 pm") == hm(19, 50))
        #expect(ReminderTimeText.parse("6:10 AM") == hm(6, 10))
        #expect(ReminderTimeText.parse("12 am") == 0)
        #expect(ReminderTimeText.parse("12:30 pm") == hm(12, 30))
        #expect(ReminderTimeText.parse("19:50") == hm(19, 50))
        #expect(ReminderTimeText.parse("19") == hm(19))
        #expect(ReminderTimeText.parse("0:05") == hm(0, 5))
    }

    @Test func aSpaceOrNoSeparatorWorksToo() {
        #expect(ReminderTimeText.parse("7 32") == hm(7, 32))
        #expect(ReminderTimeText.parse("7 32 pm") == hm(19, 32))
        #expect(ReminderTimeText.parse("7 32pm") == hm(19, 32))
        #expect(ReminderTimeText.parse("732") == hm(7, 32))
        #expect(ReminderTimeText.parse("732pm") == hm(19, 32))
        #expect(ReminderTimeText.parse("19 32") == hm(19, 32))
        #expect(ReminderTimeText.parse("1932") == hm(19, 32))
        #expect(ReminderTimeText.parse("0005") == hm(0, 5))
    }

    @Test func everyMinuteOfTheDayCanBeTyped() {
        for minutes in 0..<(24 * 60) {
            let hour = minutes / 60, minute = minutes % 60
            #expect(ReminderTimeText.parse("\(hour) \(String(format: "%02d", minute))") == minutes * 60)
        }
    }

    @Test func nonsenseIsRefused() {
        for text in ["", "abc", "25:00", "7:60", "13 pm", "0 pm", "7:5", "7:50:10", ":30", "7::30", "-1", "7 5", "760", "2500", "12345", "7 32 10"] {
            #expect(ReminderTimeText.parse(text) == nil, "\(text)")
        }
    }

    @Test func whatIsWrittenCanBeReadBack() {
        for minutes in stride(from: 0, to: 24 * 60, by: 7) {
            #expect(ReminderTimeText.parse(ReminderTimeText.format(secondsIntoDay: minutes * 60)) == minutes * 60)
        }
    }
}
