import SwiftUI

/// A time of day (seconds since midnight) chosen with two menus side by side: the hour ("7 PM") and the minute (":57").
///
/// Each one is drawn by a real native menu, so it looks and highlights exactly like the other rows in Settings. A click
/// does not open the long native list, though. It opens a short scrolling list instead: five rows, the current value in
/// the middle with two above and two below. Every minute of the day can still be picked.
struct TimeOfDayPicker: View {
    @Binding var secondsIntoDay: Int

    var body: some View {
        HStack(spacing: 4) {
            ShortListMenu(
                title: "Hour",
                values: Array(0..<24),
                selection: hourBinding,
                label: Self.hourLabel
            )
            ShortListMenu(
                title: "Minute",
                values: Array(0..<60),
                selection: minuteBinding,
                label: Self.minuteLabel
            )
        }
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

/// A native menu button that opens a short scrolling list instead of its long native menu.
private struct ShortListMenu: View {
    let title: String
    let values: [Int]
    @Binding var selection: Int
    let label: (Int) -> String
    @State private var isOpen = false

    var body: some View {
        // The real menu draws the button (look and hover). It only ever holds the current value, because its own list
        // is never opened: the clear layer on top takes the click and opens the short list.
        Picker(title, selection: $selection) {
            Text(label(selection)).tag(selection)
        }
        .labelsHidden()
        .fixedSize()
        .overlay {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { isOpen = true }
        }
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            ShortScrollList(values: values, selection: $selection, label: label) { isOpen = false }
        }
        .accessibilityLabel(title)
    }
}

/// Five rows tall: the chosen value in the middle, two above and two below. Scroll for the rest.
private struct ShortScrollList: View {
    let values: [Int]
    @Binding var selection: Int
    let label: (Int) -> String
    let done: () -> Void

    static let visibleRows = 5
    private let rowHeight: CGFloat = 24

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(values, id: \.self) { value in
                        row(value)
                    }
                }
                .padding(.vertical, rowHeight * 2)   // so the first and last values can sit in the middle too
                .padding(.horizontal, 5)
            }
            .scrollIndicators(.never)
            .frame(width: 92, height: rowHeight * CGFloat(Self.visibleRows))
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
    }

    private func row(_ value: Int) -> some View {
        let isSelected = value == selection
        return Button {
            selection = value
            done()
        } label: {
            Text(label(value))
                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: rowHeight)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isSelected ? Color.accentColor : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(value)
    }
}
