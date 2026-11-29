import AppKit
import SwiftUI

/// The streak reminders part of Settings: on or off, how early the first reminder comes, the fallback time, the
/// follow-ups, the sound, and a button that sends a test reminder.
struct RemindersSettingsSection: View {
    let settings: AppSettings
    let notifications: NotificationService
    let contributions: ContributionStore
    @State private var testSent = false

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
                DatePicker("Usual time until learned", selection: timeBinding(\.fallbackSecondsIntoDay), displayedComponents: .hourAndMinute)
                DatePicker("Never earlier than", selection: timeBinding(\.earliestSecondsIntoDay), displayedComponents: .hourAndMinute)
                Toggle("Play a sound", isOn: binding(\.playsSound))
                HStack {
                    Button("Send a test reminder") { sendTest() }
                    if testSent {
                        Text("Sent")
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

    private func sendTest() {
        let context = ReminderContext(
            streak: contributions.snapshot?.currentStreak ?? 0,
            level: .first,
            minutesLeft: ReminderScheduler.minutesLeft(in: Date(), calendar: .current),
            unpushedCommits: 0
        )
        let message = ReminderMessages.make(context)
        Task {
            if notifications.permission != .allowed { await notifications.requestPermission() }
            await notifications.send(
                title: message.title,
                body: message.body,
                identifier: ReminderScheduler.notificationID + ".test",
                playSound: config.playsSound
            )
            testSent = notifications.permission == .allowed
        }
    }

    private func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
