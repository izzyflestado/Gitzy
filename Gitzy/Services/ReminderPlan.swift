import Foundation

/// When today's reminders are due, and what to do at a given moment.
///
/// What the first reminder is based on depends on `config.mode`: a time the person set, the usual time of their
/// last contribution (30 minutes before it, never before 10 AM, noon when it is not known yet), or the earlier of both. More reminders follow every
/// `followUpMinutes` until the day is nearly over (the plan does not know when the square gets lit. The scheduler stops
/// the reminders at that moment).
nonisolated struct ReminderPlan: Equatable, Sendable {
    /// The moments of today's reminders, in order. The last one is the "last chance" one.
    let times: [Date]

    /// `usualSecondsIntoDay` is from UsualTime, or nil when nothing is known yet.
    static func make(
        config: ReminderConfig,
        usualSecondsIntoDay: Int?,
        on day: Date,
        calendar: Calendar = .current
    ) -> ReminderPlan {
        let latest = ReminderConfig.latestSecondsIntoDay
        // A learned time is 30 minutes before the usual time, and never before the earliest time of day.
        let learned = usualSecondsIntoDay.map { max($0 - ReminderConfig.leadMinutes * 60, ReminderConfig.earliestSecondsIntoDay) }
        let first: Int
        switch config.mode {
        case .setTime: first = config.setTimeSecondsIntoDay
        case .behavior: first = learned ?? ReminderConfig.fallbackSecondsIntoDay
        case .hybrid: first = learned.map { min($0, config.setTimeSecondsIntoDay) } ?? config.setTimeSecondsIntoDay
        }
        var seconds = min(max(first, 0), latest)
        var times: [Date] = []
        while seconds <= latest {
            if let time = moment(secondsIntoDay: seconds, on: day, calendar: calendar) { times.append(time) }
            seconds += max(config.followUpMinutes, 1) * 60
        }
        return ReminderPlan(times: times)
    }

    /// What to do at `now`. `handled` is how many of today's reminders are already sent or skipped.
    enum Step: Equatable {
        /// Send reminder number `index` now. If several were due (the Mac was asleep), only the latest is sent.
        case send(index: Int)
        /// Nothing is due yet. Come back at this moment.
        case wait(until: Date)
        /// Nothing more to do today.
        case finished
    }

    func step(now: Date, handled: Int) -> Step {
        if let lastPassed = times.lastIndex(where: { $0 <= now }), lastPassed >= handled {
            return .send(index: lastPassed)
        }
        if handled < times.count { return .wait(until: times[handled]) }
        return .finished
    }

    /// The level of reminder number `index`.
    func level(of index: Int) -> ReminderLevel {
        ReminderLevel.level(forIndex: index, of: times.count)
    }

    private static func moment(secondsIntoDay: Int, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(
            bySettingHour: secondsIntoDay / 3600,
            minute: secondsIntoDay % 3600 / 60,
            second: secondsIntoDay % 60,
            of: day
        )
    }
}
