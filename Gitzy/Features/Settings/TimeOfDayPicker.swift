import SwiftUI

/// A time of day (seconds since midnight) chosen with two native menus side by side: the hour ("7 PM") and the
/// minute (":57"). They are the same menus as the other rows in Settings, so they look and highlight the same way,
/// and every minute of the day can be picked.
struct TimeOfDayPicker: View {
    @Binding var secondsIntoDay: Int

    var body: some View {
        HStack(spacing: 4) {
            Picker("Hour", selection: hourBinding) {
                ForEach(0..<24, id: \.self) { hour in
                    Text(Self.hourLabel(hour)).tag(hour)
                }
            }
            Picker("Minute", selection: minuteBinding) {
                ForEach(0..<60, id: \.self) { minute in
                    Text(Self.minuteLabel(minute)).tag(minute)
                }
            }
        }
        .labelsHidden()
        .fixedSize()
    }

    private var hour: Int { min(max(secondsIntoDay / 3600, 0), 23) }
    private var minute: Int { min(max(secondsIntoDay % 3600 / 60, 0), 59) }

    private var hourBinding: Binding<Int> {
        Binding(get: { hour }, set: { secondsIntoDay = Self.seconds(hour: $0, minute: minute) })
    }

    private var minuteBinding: Binding<Int> {
        Binding(get: { minute }, set: { secondsIntoDay = Self.seconds(hour: hour, minute: $0) })
    }

    // MARK: Words and numbers

    /// "12 AM", "7 AM", "12 PM", "7 PM".
    static func hourLabel(_ hour: Int) -> String {
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        return "\(twelve) \(hour < 12 ? "AM" : "PM")"
    }

    /// ":05", ":57".
    static func minuteLabel(_ minute: Int) -> String {
        ":" + String(format: "%02d", minute)
    }

    static func seconds(hour: Int, minute: Int) -> Int {
        hour * 3600 + minute * 60
    }
}
