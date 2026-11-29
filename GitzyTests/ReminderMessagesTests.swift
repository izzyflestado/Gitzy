import Foundation
import Testing
@testable import Gitzy

/// A random generator that always gives the same numbers, so a test can repeat exactly.
nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct ReminderMessagesTests {
    private func context(streak: Int, level: ReminderLevel, unpushed: Int = 0, minutesLeft: Int = 135) -> ReminderContext {
        ReminderContext(streak: streak, level: level, minutesLeft: minutesLeft, unpushedCommits: unpushed)
    }

    @Test func everyTemplateIsFilledInCompletely() {
        let levels: [ReminderLevel] = [.first, .followUp, .lastChance]
        for streak in [0, 1, 14] {
            for unpushed in [0, 1, 3] {
                for level in levels {
                    let ctx = context(streak: streak, level: level, unpushed: unpushed)
                    let pool = ReminderMessages.templates(for: ctx)
                    #expect(!pool.isEmpty)
                    for template in pool {
                        let message = ReminderMessages.fill(template, with: ctx)
                        #expect(!message.title.contains("{") && !message.title.contains("}"))
                        #expect(!message.body.contains("{") && !message.body.contains("}"))
                        #expect(!message.title.isEmpty && !message.body.isEmpty)
                    }
                }
            }
        }
    }

    @Test func noStreakMessageTalksAboutAStreakThatDoesNotExist() {
        for level: ReminderLevel in [.first, .followUp, .lastChance] {
            for unpushed in [0, 2] {
                let ctx = context(streak: 0, level: level, unpushed: unpushed)
                for template in ReminderMessages.templates(for: ctx) {
                    #expect(!template.title.contains("{streak}") && !template.body.contains("{streak}"))
                    #expect(!template.title.contains("{days}") && !template.body.contains("{days}"))
                    #expect(!template.title.contains("{next}") && !template.body.contains("{next}"))
                }
            }
        }
    }

    @Test func placeholdersTurnIntoTheRightWords() {
        let ctx = context(streak: 14, level: .first, unpushed: 2, minutesLeft: 135)
        #expect(ReminderMessages.fill("{streak}|{days}|{next}|{left}|{commits}", with: ctx) == "14|14-day|15|2h 15m|2 commits")
        #expect(ReminderMessages.fill("{commits}", with: context(streak: 1, level: .first, unpushed: 1)) == "1 commit")
    }

    @Test func timeLeftReadsNaturally() {
        #expect(ReminderMessages.timeLeft(minutes: 0) == "less than a minute")
        #expect(ReminderMessages.timeLeft(minutes: 1) == "1 minute")
        #expect(ReminderMessages.timeLeft(minutes: 45) == "45 minutes")
        #expect(ReminderMessages.timeLeft(minutes: 60) == "1 hour")
        #expect(ReminderMessages.timeLeft(minutes: 180) == "3 hours")
        #expect(ReminderMessages.timeLeft(minutes: 135) == "2h 15m")
    }

    @Test func unpushedCommitsGetTheirOwnMessages() {
        let pushed = ReminderMessages.templates(for: context(streak: 5, level: .first)).map(\.title)
        let unpushed = ReminderMessages.templates(for: context(streak: 5, level: .first, unpushed: 2)).map(\.title)
        #expect(Set(pushed).isDisjoint(with: Set(unpushed)))
    }

    @Test func twoInARowNeverRepeat() {
        var generator = SeededGenerator(seed: 7)
        let ctx = context(streak: 9, level: .followUp)
        var previous: String?
        for _ in 0..<200 {
            let message = ReminderMessages.make(ctx, avoiding: previous, using: &generator)
            #expect(message.body != previous)
            previous = message.body
        }
    }

    @Test func theMessagesVary() {
        var generator = SeededGenerator(seed: 1)
        let ctx = context(streak: 9, level: .first)
        let bodies = Set((0..<100).map { _ in ReminderMessages.make(ctx, using: &generator).body })
        #expect(bodies.count > 1)
    }

    @Test func levelsFollowThePlace() {
        #expect(ReminderLevel.level(forIndex: 0, of: 1) == .first)
        #expect(ReminderLevel.level(forIndex: 0, of: 3) == .first)
        #expect(ReminderLevel.level(forIndex: 1, of: 3) == .followUp)
        #expect(ReminderLevel.level(forIndex: 2, of: 3) == .lastChance)
        #expect(ReminderLevel.level(forIndex: 1, of: 2) == .lastChance)
    }
}
