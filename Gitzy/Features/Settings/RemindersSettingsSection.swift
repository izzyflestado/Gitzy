import AppKit
import SwiftUI

/// The streak reminders part of Settings: on or off, what the reminder time is based on, how often reminders repeat, the sound, and a button that sends a
/// test reminder.
struct RemindersSettingsSection: View {
    let settings: AppSettings
    let notifications: NotificationService
    let contributions: ContributionStore
    /// How many test reminders were sent. Each press shows the next kind of message.
    @State private var testCount = 0
    @State private var testLabel: String?
    /// The sound being previewed, kept so a new preview can stop it.
    @State private var previewSound: NSSound?
    private var config: ReminderConfig { settings.reminderConfig }

    var body: some View {
        Section("Streak reminders") {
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
                Picker("Send reminders based on", selection: binding(\.mode)) {
                    ForEach(ReminderMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                if config.mode != .behavior {
                    LabeledContent("Reminder time") {
                        TimeOfDayPicker(secondsIntoDay: binding(\.setTimeSecondsIntoDay))
                    }
                }
                Picker("Remind me again every", selection: binding(\.followUpMinutes)) {
                    ForEach(ReminderConfig.followUpOptions, id: \.self) { minutes in
                        Text(ReminderConfig.followUpLabel(minutes)).tag(minutes)
                    }
                }
                Toggle("Play a sound", isOn: binding(\.playsSound))
                if config.playsSound {
                    HStack {
                        Picker("Sound theme", selection: soundThemeBinding) {
                            ForEach(ReminderSoundTheme.allCases) { theme in
                                Text(theme.title).tag(theme)
                            }
                        }
                        Button {
                            preview(config.soundTheme)
                        } label: {
                            Image(systemName: "play.fill")
                        }
                        .help("Play this sound")
                    }
                }
                HStack {
                    Button("Send a test reminder") { sendTest() }
                    if let testLabel {
                        Text("Sent: \(testLabel)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }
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

    /// Picking a theme plays it once, so you hear it without sending a test reminder.
    private var soundThemeBinding: Binding<ReminderSoundTheme> {
        Binding(
            get: { config.soundTheme },
            set: { theme in
                settings.updateReminders { $0.soundTheme = theme }
                preview(theme)
            }
        )
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<ReminderConfig, Value>) -> Binding<Value> {
        Binding(
            get: { config[keyPath: keyPath] },
            set: { value in settings.updateReminders { $0[keyPath: keyPath] = value } }
        )
    }

    // MARK: Actions

    private func preview(_ theme: ReminderSoundTheme) {
        previewSound?.stop()
        previewSound = theme.url().flatMap { NSSound(contentsOf: $0, byReference: true) }
        previewSound?.play()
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
                sound: config.playsSound ? config.soundTheme : nil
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
