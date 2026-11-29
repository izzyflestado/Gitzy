import Foundation

/// Reads and writes a time of day as text, for the reminder time field. Seconds since midnight in, "7:50 PM" out.
nonisolated enum ReminderTimeText {
    /// "7:50 PM", with the exact minute.
    static func format(secondsIntoDay seconds: Int) -> String {
        let hour24 = min(max(seconds / 3600, 0), 23)
        let minute = min(max(seconds % 3600 / 60, 0), 59)
        let hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return "\(hour12):\(String(format: "%02d", minute)) \(hour24 < 12 ? "AM" : "PM")"
    }

    /// The seconds since midnight for what the person typed, or nil when it is not a time.
    /// Accepts any minute, written as "7:32 PM", "7:32pm", "7 32 pm", "732pm", "7.32 pm", "7pm", "19:32", "19 32", "1932"
    /// or "19". Without AM or PM the hour is on a 24 hour clock.
    static func parse(_ text: String) -> Int? {
        // A space between the hour and the minute ("7 32") works like a colon. Other spaces are ignored.
        let words = text.lowercased().split(whereSeparator: \.isWhitespace)
        var rest = ""
        for word in words {
            if let last = rest.last, last.isNumber, word.first?.isNumber == true { rest.append(":") }
            rest += word
        }
        var meridiem: Bool?   // true = PM, false = AM
        for (suffix, isPM) in [("pm", true), ("p", true), ("am", false), ("a", false)] where rest.hasSuffix(suffix) {
            rest.removeLast(suffix.count)
            meridiem = isPM
            break
        }
        // Only digits, like "732" or "1950": the last two are the minute.
        if rest.count >= 3, rest.count <= 4, rest.allSatisfy(\.isNumber) {
            rest.insert(":", at: rest.index(rest.endIndex, offsetBy: -2))
        }
        let parts = rest.split(omittingEmptySubsequences: false, whereSeparator: { $0 == ":" || $0 == "." })
        guard (1...2).contains(parts.count), let hour = Int(parts[0]), parts[0].count <= 2 else { return nil }
        var minute = 0
        if parts.count == 2 {
            guard parts[1].count == 2, let value = Int(parts[1]) else { return nil }
            minute = value
        }
        guard (0...59).contains(minute) else { return nil }
        var hour24 = hour
        if let isPM = meridiem {
            guard (1...12).contains(hour) else { return nil }
            hour24 = hour % 12 + (isPM ? 12 : 0)
        }
        guard (0...23).contains(hour24) else { return nil }
        return hour24 * 3600 + minute * 60
    }
}
