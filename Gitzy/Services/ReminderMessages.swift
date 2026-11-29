import Foundation

/// How pushy a reminder is. The first one of the day is friendly, the ones after it get firmer,
/// and the last one before midnight is the loudest.
nonisolated enum ReminderLevel: Int, Equatable, Sendable {
    case first
    case followUp
    case lastChance

    /// The level of reminder number `index` (0 is the first) out of `count` planned for the day.
    /// A single reminder is always the friendly one.
    static func level(forIndex index: Int, of count: Int) -> ReminderLevel {
        if index <= 0 { return .first }
        if index >= count - 1 { return .lastChance }
        return .followUp
    }
}

/// What the message needs to know about right now.
nonisolated struct ReminderContext: Equatable, Sendable {
    /// The streak that ends if today stays empty. 0 when there is none.
    var streak: Int
    var level: ReminderLevel
    /// Minutes until the day ends (midnight, on this Mac).
    var minutesLeft: Int
    /// Commits made on this Mac today that are not on the graph yet. 0 when there are none.
    var unpushedCommits: Int
}

nonisolated struct ReminderMessage: Equatable, Sendable {
    let title: String
    let body: String
}

/// The words of the streak reminders. Every message is picked at random from a pool that fits the situation
/// (a streak to protect or not, commits that were never pushed or not) and how urgent it is. The aim is to make
/// losing the streak feel like a loss, without being rude.
///
/// A template may contain these placeholders:
/// `{streak}` the number of days, `{days}` "14-day", `{next}` the number the streak would reach,
/// `{left}` the time left today ("3 hours"), `{commits}` "2 commits".
nonisolated enum ReminderMessages {
    /// Picks a message. The body is never the same as `previousBody`, so two reminders in a row never read alike
    /// (unless a pool has only one message).
    static func make<G: RandomNumberGenerator>(
        _ context: ReminderContext,
        avoiding previousBody: String? = nil,
        using generator: inout G
    ) -> ReminderMessage {
        let pool = templates(for: context)
        var filled = pool.map { fill($0, with: context) }
        if let previousBody, filled.count > 1 {
            filled.removeAll { $0.body == previousBody }
        }
        return filled.randomElement(using: &generator) ?? ReminderMessage(title: "Gitzy", body: "Nothing on your graph yet today.")
    }

    static func make(_ context: ReminderContext, avoiding previousBody: String? = nil) -> ReminderMessage {
        var generator = SystemRandomNumberGenerator()
        return make(context, avoiding: previousBody, using: &generator)
    }

    // MARK: Filling in

    static func fill(_ template: (title: String, body: String), with context: ReminderContext) -> ReminderMessage {
        ReminderMessage(title: fill(template.title, with: context), body: fill(template.body, with: context))
    }

    static func fill(_ text: String, with context: ReminderContext) -> String {
        text
            .replacingOccurrences(of: "{streak}", with: String(context.streak))
            .replacingOccurrences(of: "{days}", with: "\(context.streak)-day")
            .replacingOccurrences(of: "{next}", with: String(context.streak + 1))
            .replacingOccurrences(of: "{left}", with: timeLeft(minutes: context.minutesLeft))
            .replacingOccurrences(of: "{commits}", with: context.unpushedCommits == 1 ? "1 commit" : "\(context.unpushedCommits) commits")
    }

    /// "less than a minute", "45 minutes", "1 hour", "3 hours", "2h 15m".
    static func timeLeft(minutes: Int) -> String {
        if minutes < 1 { return "less than a minute" }
        if minutes < 60 { return minutes == 1 ? "1 minute" : "\(minutes) minutes" }
        let hours = minutes / 60
        let rest = minutes % 60
        if rest == 0 { return hours == 1 ? "1 hour" : "\(hours) hours" }
        return "\(hours)h \(rest)m"
    }

    // MARK: The words

    /// Every template that fits `context`: (title, body).
    static func templates(for context: ReminderContext) -> [(title: String, body: String)] {
        let hasStreak = context.streak > 0
        if context.unpushedCommits > 0 {
            switch (hasStreak, context.level) {
            case (true, .first): return unpushedStreakFirst
            case (true, .followUp): return unpushedStreakFollowUp
            case (true, .lastChance): return unpushedStreakLast
            case (false, .first): return unpushedFirst
            case (false, .followUp): return unpushedFollowUp
            case (false, .lastChance): return unpushedLast
            }
        }
        switch (hasStreak, context.level) {
        case (true, .first): return streakFirst
        case (true, .followUp): return streakFollowUp
        case (true, .lastChance): return streakLast
        case (false, .first): return freshFirst
        case (false, .followUp): return freshFollowUp
        case (false, .lastChance): return freshLast
        }
    }

    // A streak is alive and today is empty.
    private static let streakFirst: [(title: String, body: String)] = [
        ("Your {days} streak is on the line 🔥", "Nothing on your graph yet today. One small commit keeps it alive."),
        ("Don't let {streak} days go to waste", "Today's square is still empty. You have {left} to light it."),
        ("Quick commit?", "Your {days} streak is waiting on you. It only takes a minute."),
        ("Future you says thanks", "Light today's square now and keep your {streak} days safe."),
        ("Today's square is empty", "{streak} days in a row. Make it {next}."),
    ]
    private static let streakFollowUp: [(title: String, body: String)] = [
        ("Still no commit today 👀", "{left} until your {days} streak resets. Five minutes is all it takes."),
        ("Your streak is getting nervous", "{streak} days of work could vanish in {left}. Push something small."),
        ("Reminder, with feeling", "Your graph has been loyal for {streak} days. Be loyal back."),
        ("Tick tock ⏳", "{left} left. A README typo fix counts."),
        ("Don't make us do this", "Day {next} is not going to commit itself."),
    ]
    private static let streakLast: [(title: String, body: String)] = [
        ("Your {days} streak ends in {left} 🚨", "Commit something. Anything. Right now."),
        ("Last call for {streak} days of progress", "Midnight is coming. One commit saves it."),
        ("This is it", "{left} left. Losing a {days} streak over one commit would be a shame."),
        ("Streak emergency 🔥", "Push something in the next {left} or start again from 0."),
        ("It's not too late", "Open your editor. {left} to save {streak} days."),
    ]

    // No streak yet, and today is empty.
    private static let freshFirst: [(title: String, body: String)] = [
        ("Today is a fresh start", "Nothing on your graph yet. Make a commit and start a new streak."),
        ("Day 1 is the easiest day", "One commit lights today's square."),
        ("Your graph is looking pale", "Light today's square. You have {left}."),
        ("Small commit, big start", "A streak begins with a single contribution."),
    ]
    private static let freshFollowUp: [(title: String, body: String)] = [
        ("Still blank today", "{left} left to put a green square on your graph."),
        ("Zero today, zero tomorrow?", "Break the pattern with one commit."),
        ("A streak of 1 is still a streak", "Commit something in the next {left}."),
    ]
    private static let freshLast: [(title: String, body: String)] = [
        ("Last chance to light today ⏳", "{left} left. Even a tiny commit counts."),
        ("Don't end the day empty", "One contribution before midnight and tomorrow starts at day 2."),
        ("Midnight is close", "{left} left. Make today count."),
    ]

    // Commits exist on this Mac but are not on the graph, and there is a streak to protect.
    private static let unpushedStreakFirst: [(title: String, body: String)] = [
        ("You committed but didn't push 👀", "{commits} on this Mac aren't on GitHub yet. Push to protect your {days} streak."),
        ("Almost there", "Your work is only on this Mac. Push it so your {streak} days stay safe."),
        ("Unpushed commits don't count", "Push now and today's square lights up."),
    ]
    private static let unpushedStreakFollowUp: [(title: String, body: String)] = [
        ("Your commits are still on your Mac", "Push before the {days} streak resets. {left} left."),
        ("Don't leave it halfway", "You did the hard part. git push does the rest."),
        ("Committed is not counted", "{left} left to push and save {streak} days."),
    ]
    private static let unpushedStreakLast: [(title: String, body: String)] = [
        ("Push now! 🚨", "{commits} unpushed and {left} left. Your {days} streak depends on it."),
        ("One command from safety", "git push. You have {left}."),
        ("So close to losing it", "Your commits exist, but GitHub doesn't know. Push within {left}."),
    ]

    // Commits exist on this Mac but are not on the graph, and there is no streak.
    private static let unpushedFirst: [(title: String, body: String)] = [
        ("You committed but didn't push 👀", "{commits} on this Mac aren't on GitHub yet. Push to light today's square."),
        ("Almost there", "Your work is only on this Mac. Push it and start a streak."),
    ]
    private static let unpushedFollowUp: [(title: String, body: String)] = [
        ("Your commits are still on your Mac", "Push them to get today's green square. {left} left."),
        ("Don't leave it halfway", "You did the hard part. git push does the rest."),
    ]
    private static let unpushedLast: [(title: String, body: String)] = [
        ("Push now! 🚨", "{commits} unpushed and {left} left to turn today green."),
        ("One command from a green square", "git push. You have {left}."),
    ]
}
