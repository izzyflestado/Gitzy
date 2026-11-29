import Foundation

/// When today's reminders are due, and what to do at a given moment.
///
/// What the first reminder is based on depends on `config.mode`: a time the person set, the usual time of their
/// last contribution (30 minutes before it, never before 10 AM, noon when it is not known yet), or both (one run of reminders from each time). More reminders follow every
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
        let step = max(config.followUpMinutes, 1) * 60
        let starts: [Int]
        switch config.mode {
        case .setTime: starts = [config.setTimeSecondsIntoDay]
        case .behavior: starts = [learned ?? ReminderConfig.fallbackSecondsIntoDay]
        case .hybrid: starts = [learned, config.setTimeSecondsIntoDay].compactMap { $0 }
        }
        // Each start time begins a run of reminders that repeats every `step`. When there are two (Both), the earlier run
        // stops when the later one starts, so each time gets its own reminder and the repeats do not pile up.
        let sorted = Array(Set(starts.map { min(max($0, 0), latest) })).sorted()
        var seconds: [Int] = []
        for (index, start) in sorted.enumerated() {
            let end = index + 1 < sorted.count ? sorted[index + 1] : latest + 1
            var moment = start
            while moment < end {
                // A repeat that would come right before the next run's own reminder is left out.
                if index + 1 == sorted.count || end - moment >= step / 2 || moment == start { seconds.append(moment) }
                moment += step
            }
        }
        let times = seconds.compactMap { Self.moment(secondsIntoDay: $0, on: day, calendar: calendar) }
        return ReminderPlan(times: times)
    }

    /// What to do at `now`. `lastSent` is when today's last reminder was sent, or nil when none was.
    /// It is a moment, not a count, so changing the settings (which changes `times`) never skips a reminder.
    enum Step: Equatable {
        /// Send reminder number `index` now. If several were due (the Mac was asleep), only the latest is sent.
        case send(index: Int)
        /// Nothing is due yet. Come back at this moment.
        case wait(until: Date)
        /// Nothing more to do today.
        case finished
    }

    func step(now: Date, lastSent: Date?) -> Step {
        let open = times.indices.filter { lastSent == nil || times[$0] > lastSent! }
        if let due = open.last(where: { times[$0] <= now }) { return .send(index: due) }
        if let next = open.first(where: { times[$0] > now }) { return .wait(until: times[next]) }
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
