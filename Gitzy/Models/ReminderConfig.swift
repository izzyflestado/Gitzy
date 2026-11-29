import Foundation

/// The reminder choices the person can change in Settings. Times of day are seconds since midnight, on this Mac.
nonisolated struct ReminderConfig: Equatable, Sendable, Codable {
    /// Streak reminders on or off.
    var isEnabled = false
    /// The first reminder comes this many minutes before the usual time of your last contribution.
    /// 30 means: last commit at 10 PM yesterday, reminder at 9:30 PM today.
    var leadMinutes = 30
    /// The time used for the usual time while Gitzy has not seen enough commits to learn it. 8 PM.
    var fallbackSecondsIntoDay = 20 * 3600
    /// No reminder comes before this time of day, however early you usually commit. 9 AM.
    var earliestSecondsIntoDay = 9 * 3600
    /// Minutes between one reminder and the next, while today's square is still empty.
    var followUpMinutes = 60
    /// The most reminders sent in one day.
    var maxReminders = 3
    /// Play a sound with each reminder.
    var playsSound = true

    static let leadOptions = [0, 15, 30, 45, 60, 90, 120]
    static let followUpOptions = [30, 45, 60, 90, 120]
    static let maxRemindersRange = 1...5
    /// Times are chosen in steps of this many minutes.
    static let timeStepMinutes = 15

    /// The last moment a reminder may come (11:55 PM). After it there is no time left to act on one.
    static let latestSecondsIntoDay = 23 * 3600 + 55 * 60

    /// The same choices with anything out of range brought back to something allowed, so a damaged or hand-edited
    /// saved value can never break the plan.
    func sanitized() -> ReminderConfig {
        var fixed = self
        if !Self.leadOptions.contains(fixed.leadMinutes) { fixed.leadMinutes = ReminderConfig().leadMinutes }
        if !Self.followUpOptions.contains(fixed.followUpMinutes) { fixed.followUpMinutes = ReminderConfig().followUpMinutes }
        fixed.maxReminders = min(max(fixed.maxReminders, Self.maxRemindersRange.lowerBound), Self.maxRemindersRange.upperBound)
        fixed.fallbackSecondsIntoDay = Self.clampedTime(fixed.fallbackSecondsIntoDay)
        fixed.earliestSecondsIntoDay = Self.clampedTime(fixed.earliestSecondsIntoDay)
        return fixed
    }

    /// A time of day inside 00:00 to 23:45, on a 15 minute step.
    private static func clampedTime(_ seconds: Int) -> Int {
        let step = timeStepMinutes * 60
        let rounded = (seconds / step) * step
        return min(max(rounded, 0), 23 * 3600 + 45 * 60)
    }
}
