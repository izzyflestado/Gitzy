import Foundation

/// Learns when in the day you usually make your last contribution, from the exact times of your commits on this Mac.
/// (GitHub's graph only knows the day, not the time, so only commits read from the local git logs are used.)
///
/// The reminder is then sent a little before that time: if yesterday's last commit was at 10 PM, today's reminder
/// comes around 9:30 PM, while there is still time to keep the streak. Everything here is plain arithmetic on dates,
/// in the calendar given (the Mac's own time zone by default).
nonisolated enum UsualTime {
    /// How many days back the fallback looks when yesterday had no commit.
    static let lookbackDays = 14

    /// The usual time of the last contribution, in seconds since midnight, or nil when there is nothing to learn from.
    /// It is yesterday's last commit when there was one. Otherwise it is the middle value of the last commit time of
    /// each of the previous `lookbackDays` days. Today's own commits are never used, because today is not over.
    static func secondsIntoDay(
        from commitDates: [Date],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int? {
        let byDay = lastTimeByDay(commitDates, calendar: calendar)
        let today = TodayActivity.dayString(for: now, calendar: calendar)
        if let yesterdayDate = calendar.date(byAdding: .day, value: -1, to: now),
           let seconds = byDay[TodayActivity.dayString(for: yesterdayDate, calendar: calendar)] {
            return seconds
        }
        guard let cutoffDate = calendar.date(byAdding: .day, value: -lookbackDays, to: now) else { return nil }
        let cutoff = TodayActivity.dayString(for: cutoffDate, calendar: calendar)
        let recent = byDay.filter { $0.key != today && $0.key >= cutoff }.values.sorted()
        guard !recent.isEmpty else { return nil }
        return recent[recent.count / 2]
    }

    /// For each calendar day ("2026-11-11"), the time of the latest commit in it, in seconds since that day's midnight.
    static func lastTimeByDay(_ commitDates: [Date], calendar: Calendar = .current) -> [String: Int] {
        var result: [String: Int] = [:]
        for date in commitDates {
            let day = TodayActivity.dayString(for: date, calendar: calendar)
            result[day] = max(result[day] ?? 0, secondsIntoDay(of: date, calendar: calendar))
        }
        return result
    }

    static func secondsIntoDay(of date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        return (parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)
    }
}
