import AppKit
import SwiftUI

/// macOS's own time picker (hour and minute, typed or changed with the arrow keys), for a time of day stored as
/// seconds since midnight.
///
/// SwiftUI's DatePicker in a Settings form kept the picker selected (the blue minute) forever: Enter did nothing and
/// clicking elsewhere did not let go. This wraps NSDatePicker directly so that Enter, Esc or a click anywhere else in
/// the window finishes editing. Every change is saved straight away, to the exact minute.
struct TimeOfDayPicker: NSViewRepresentable {
    @Binding var secondsIntoDay: Int

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> FinishingDatePicker {
        let picker = FinishingDatePicker()
        // Only the time itself, with no stepper (the up and down arrows) next to it.
        picker.datePickerStyle = .textField
        picker.datePickerElements = .hourMinute
        picker.datePickerMode = .single
        // No box while it is not being edited, so it reads like the values of the other rows.
        picker.isBezeled = false
        picker.isBordered = false
        picker.drawsBackground = false
        picker.font = .systemFont(ofSize: NSFont.systemFontSize)
        picker.dateValue = Self.date(fromSeconds: secondsIntoDay)
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.changed(_:))
        picker.setContentHuggingPriority(.required, for: .horizontal)
        return picker
    }

    func updateNSView(_ picker: FinishingDatePicker, context: Context) {
        context.coordinator.parent = self
        // Only when the saved time really differs, so the picker is never reset while it is being edited.
        if Self.seconds(from: picker.dateValue) != secondsIntoDay {
            picker.dateValue = Self.date(fromSeconds: secondsIntoDay)
        }
    }

    final class Coordinator: NSObject {
        var parent: TimeOfDayPicker
        init(_ parent: TimeOfDayPicker) { self.parent = parent }

        @objc func changed(_ sender: NSDatePicker) {
            let seconds = TimeOfDayPicker.seconds(from: sender.dateValue)
            if seconds != parent.secondsIntoDay { parent.secondsIntoDay = seconds }
        }
    }

    // MARK: Converting

    /// Today at `seconds` since midnight. The picker needs a whole date, but only its hour and minute are used.
    static func date(fromSeconds seconds: Int, now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: seconds / 3600, minute: seconds % 3600 / 60, second: 0, of: now) ?? now
    }

    /// Seconds since midnight of the hour and minute in `date`.
    static func seconds(from date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60
    }
}

/// An NSDatePicker that stops editing on Enter, Return or Esc, and when the person clicks anywhere else in its window.
/// It shows its box only while it is being edited.
final class FinishingDatePicker: NSDatePicker {
    private var clickMonitor: Any?

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { isBezeled = true }
        return became
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { isBezeled = false }
        return resigned
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76, 53:   // Return, Enter on the number pad, Esc
            window?.makeFirstResponder(nil)
        default:
            super.keyDown(with: event)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeClickMonitor()
        guard window != nil else { return }
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard let self, let window = self.window, event.window === window, window.firstResponder === self else {
                return event
            }
            let point = self.convert(event.locationInWindow, from: nil)
            if !self.bounds.contains(point) { window.makeFirstResponder(nil) }
            return event
        }
    }

    deinit { removeClickMonitor() }

    private func removeClickMonitor() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }
}
