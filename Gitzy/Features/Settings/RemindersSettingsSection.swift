import AppKit
import SwiftUI

/// The streak reminders part of Settings: on or off, how early the first reminder comes, the fallback time, the
/// follow-ups, the sound, and a button that sends a test reminder.
struct RemindersSettingsSection: View {
    let settings: AppSettings
    let notifications: NotificationService
    let contributions: ContributionStore
    /// How many test reminders were sent. Each press shows the next kind of message.
    @State private var testCount = 0
    @State private var testLabel: String?

    private var config: ReminderConfig { settings.reminderConfig }

    var body: some View {
        Section {
            Toggle("Streak reminders", isOn: enabledBinding)
            if config.isEnabled {
                if notifications.permission == .denied {
                    HStack(alignment: .firstTextBaseline) {
                        Text("macOS is blocking notifications from Gitzy. Turn them on in System Settings, under Notifications.")
                            .font(.system(size: 12))
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("Open System Settings") { openNotificationSettings() }
                    }
                }
                Picker("First reminder", selection: binding(\.leadMinutes)) {
                    ForEach(ReminderConfig.leadOptions, id: \.self) { minutes in
                        Text(Self.leadLabel(minutes)).tag(minutes)
                    }
                }
                Picker("Then every", selection: binding(\.followUpMinutes)) {
                    ForEach(ReminderConfig.followUpOptions, id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                }
                Picker("Most per day", selection: binding(\.maxReminders)) {
                    ForEach(Array(ReminderConfig.maxRemindersRange), id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                DatePicker("First reminder until learned", selection: timeBinding(\.fallbackSecondsIntoDay), displayedComponents: .hourAndMinute)
                DatePicker("Never earlier than", selection: timeBinding(\.earliestSecondsIntoDay), displayedComponents: .hourAndMinute)
                Toggle("Play a sound", isOn: binding(\.playsSound))
                HStack {
                    Button("Send a test reminder") { sendTest() }
                    if let testLabel {
                        Text("Sent: \(testLabel)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Streak reminders")
        } footer: {
            Text("Gitzy learns when you usually make your last commit of the day from the commits on this Mac, and reminds you a little before that time if today's square on your graph is still empty. It stops as soon as the square is lit. Reminders only come while Gitzy is running.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .task { await notifications.refreshPermission() }
    }

    // MARK: Bindings

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { config.isEnabled },
            set: { isOn in
                settings.updateReminders { $0.isEnabled = isOn }
                // macOS asks the person once, the first time. Later it just answers.
                if isOn { Task { await notifications.requestPermission() } }
            }
        )
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<ReminderConfig, Value>) -> Binding<Value> {
        Binding(
            get: { config[keyPath: keyPath] },
            set: { value in settings.updateReminders { $0[keyPath: keyPath] = value } }
        )
    }

    /// A time of day stored as seconds since midnight, shown by a DatePicker (which needs a Date, today's date is used).
    private func timeBinding(_ keyPath: WritableKeyPath<ReminderConfig, Int>) -> Binding<Date> {
        Binding(
            get: {
                let seconds = config[keyPath: keyPath]
                return Calendar.current.date(bySettingHour: seconds / 3600, minute: seconds % 3600 / 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                let seconds = (parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60
                settings.updateReminders { $0[keyPath: keyPath] = seconds }
            }
        )
    }

    // MARK: Actions

    static func leadLabel(_ minutes: Int) -> String {
        minutes == 0 ? "At your usual time" : "\(minutes) min before your usual time"
    }

    /// Each press sends the next kind of message: first, follow-up and last chance, each once with nothing pushed and
    /// once with unpushed commits. With no streak yet, a sample 7-day streak is used so the streak messages show too.
    private func sendTest() {
        let step = testCount
        testCount += 1
        let levels: [(ReminderLevel, String)] = [(.first, "first reminder"), (.followUp, "follow-up"), (.lastChance, "last chance")]
        let (level, name) = levels[step % levels.count]
        let unpushed = (step / levels.count) % 2 == 1
        let realStreak = contributions.snapshot?.currentStreak ?? 0
        let context = ReminderContext(
            streak: realStreak > 0 ? realStreak : 7,
            level: level,
            minutesLeft: ReminderScheduler.minutesLeft(in: Date(), calendar: .current),
            unpushedCommits: unpushed ? 2 : 0
        )
        let message = ReminderMessages.make(context)
        Task {
            if notifications.permission != .allowed { await notifications.requestPermission() }
            await notifications.send(
                title: message.title,
                body: message.body,
                group: ReminderScheduler.notificationID + "-test",
                playSound: config.playsSound
            )
            testLabel = notifications.permission == .allowed ? name + (unpushed ? ", unpushed commits" : "") : nil
        }
    }

    private func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
