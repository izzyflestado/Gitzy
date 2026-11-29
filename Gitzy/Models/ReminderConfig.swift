import Foundation

/// The reminder choices the person can change in Settings. Times of day are seconds since midnight, on this Mac.
nonisolated struct ReminderConfig: Equatable, Sendable, Codable {
    /// Streak reminders on or off.
    var isEnabled = false
    /// Minutes between one reminder and the next, while today's square is still empty.
    var followUpMinutes = 60
    /// Play a sound with each reminder.
    var playsSound = true

    /// The first reminder comes this many minutes before the usual time of your last contribution.
    /// Last commit at 10 PM yesterday means a reminder at 9:30 PM today.
    static let leadMinutes = 30
    /// While Gitzy has not learned your time yet, the first reminder comes at noon.
    static let fallbackSecondsIntoDay = 12 * 3600
    /// No reminder comes before 10 AM, however early you usually commit.
    static let earliestSecondsIntoDay = 10 * 3600
    static let followUpOptions = [30, 45, 60, 90, 120]

    /// "30 min", "1 hr", "1 hr 30 min", "2 hr".
    static func followUpLabel(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min"
    }

    /// The last moment a reminder may come (11:55 PM). After it there is no time left to act on one.
    static let latestSecondsIntoDay = 23 * 3600 + 55 * 60

    /// The same choices with anything out of range brought back to something allowed, so a damaged or hand-edited
    /// saved value can never break the plan.
    func sanitized() -> ReminderConfig {
        var fixed = self
        if !Self.followUpOptions.contains(fixed.followUpMinutes) { fixed.followUpMinutes = ReminderConfig().followUpMinutes }
        return fixed
    }
}
