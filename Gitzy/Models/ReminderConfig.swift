import Foundation

/// What the time of the first reminder is based on.
nonisolated enum ReminderMode: String, CaseIterable, Identifiable, Codable, Sendable {
    /// Always at the time the person sets.
    case setTime
    /// 30 minutes before the usual time of the last commit of the day, learned from commits on this Mac.
    case behavior
    /// Both: reminders at the set time and at the learned time.
    case hybrid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .setTime: return "Set time"
        case .behavior: return "My commit habits"
        case .hybrid: return "Both"
        }
    }
}

/// The reminder choices the person can change in Settings. Times of day are seconds since midnight, on this Mac.
nonisolated struct ReminderConfig: Equatable, Sendable, Codable {
    /// Streak reminders on or off.
    var isEnabled = false
    /// What the time of the first reminder is based on.
    var mode = ReminderMode.behavior
    /// The time of the first reminder for the Set time and Both choices. Seconds since midnight. 8 PM.
    var setTimeSecondsIntoDay = 20 * 3600
    /// Minutes between one reminder and the next, while today's square is still empty.
    var followUpMinutes = 60
    /// Play a sound with each reminder.
    var playsSound = true
    /// Which sound plays with each reminder, when `playsSound` is on.
    var soundTheme = ReminderSoundTheme.standard

    /// The first reminder comes this many minutes before the usual time of your last contribution.
    /// Last commit at 10 PM yesterday means a reminder at 9:30 PM today.
    static let leadMinutes = 30
    /// While Gitzy has not learned your time yet, the first reminder comes at noon.
    static let fallbackSecondsIntoDay = 12 * 3600
    /// No reminder comes before 10 AM, however early you usually commit.
    static let earliestSecondsIntoDay = 10 * 3600
    /// Settings saved before a choice existed do not have it, so every field falls back to its default when missing.
    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ReminderConfig()
        isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        mode = try values.decodeIfPresent(ReminderMode.self, forKey: .mode) ?? defaults.mode
        setTimeSecondsIntoDay = try values.decodeIfPresent(Int.self, forKey: .setTimeSecondsIntoDay) ?? defaults.setTimeSecondsIntoDay
        followUpMinutes = try values.decodeIfPresent(Int.self, forKey: .followUpMinutes) ?? defaults.followUpMinutes
        playsSound = try values.decodeIfPresent(Bool.self, forKey: .playsSound) ?? defaults.playsSound
        // A theme that no longer exists (or a damaged value) falls back to the default one.
        soundTheme = (try? values.decodeIfPresent(ReminderSoundTheme.self, forKey: .soundTheme)) ?? defaults.soundTheme
    }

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
        fixed.setTimeSecondsIntoDay = min(max(fixed.setTimeSecondsIntoDay, 0), 23 * 3600 + 59 * 60)
        return fixed
    }
}
