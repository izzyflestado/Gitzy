import AppKit
import Foundation

/// Sends the streak reminders at the right moments.
///
/// It keeps one timer, set for the next reminder of today (see ReminderPlan). When the moment comes it asks GitHub
/// again first, and only sends when today's square is still empty. As soon as the square is lit, the day's reminders
/// stop and a reminder still on screen is taken back. Tomorrow starts a fresh plan, learned from the commit times
/// on this Mac (see UsualTime).
///
/// It only works while Gitzy is running, and only when reminders are on, a GitHub account is connected and macOS
/// allows notifications.
final class ReminderScheduler {
    /// Every reminder is in this group, so a new one takes the place of the one before instead of piling up.
    static let notificationID = "gitzy.streak-reminder"
    /// The day today's square was seen lit. Nothing more is sent on that day.
    private static let doneDayKey = "reminderDoneDay"
    /// When the last reminder was sent (seconds since 1970).
    private static let lastSentKey = "reminderLastSent"
    /// Older versions kept a count here. It is removed on start.
    private static let oldKeys = ["reminderDay", "reminderHandled"]

    private let settings: AppSettings
    private let contributions: ContributionStore
    private let notifications: NotificationService
    private var timer: Timer?
    private var evaluation: Task<Void, Never>?
    /// True while a reminder is being checked and sent, so nothing else restarts the work half way.
    private var isFiring = false
    /// The words of the last reminder, so the next one is different.
    private var previousBody: String?
    private var observers: [NSObjectProtocol] = []

    init(settings: AppSettings, contributions: ContributionStore, notifications: NotificationService) {
        self.settings = settings
        self.contributions = contributions
        self.notifications = notifications
    }

    /// Starts watching. Call once, after the other stores exist.
    func start() {
        Self.oldKeys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        settings.onReminderConfigChange = { [weak self] in self?.evaluate() }
        contributions.onRefreshed = { [weak self] in self?.contributionsRefreshed() }
        let center = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        let names: [(NotificationCenter, Notification.Name)] = [
            (workspace, NSWorkspace.didWakeNotification),
            (center, .NSCalendarDayChanged),
            (center, .NSSystemTimeZoneDidChange),
            (center, .NSSystemClockDidChange),
        ]
        for (source, name) in names {
            observers.append(source.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.evaluate() }
            })
        }
        evaluate()
    }

    // MARK: Deciding

    /// Works out what is due now and sets the timer for the next moment. Safe to call at any time.
    func evaluate() {
        guard !isFiring else { return }
        evaluation?.cancel()
        timer?.invalidate()
        timer = nil
        evaluation = Task { await run() }
    }

    private func run() async {
        let config = settings.reminderConfig
        guard config.isEnabled, contributions.isConnected else { return }
        await notifications.refreshPermission()
        guard notifications.permission == .allowed, !Task.isCancelled else { return }

        let calendar = Calendar.current
        let now = Date()
        let paths = UserDefaults.standard.stringArray(forKey: ProjectStore.defaultsKey) ?? []
        let since = now.addingTimeInterval(-Double(LocalCommits.days) * 86_400)
        let dates = await Task.detached { LocalCommits.recent(forProjectsAt: paths, since: since).map(\.date) }.value
        guard !Task.isCancelled else { return }

        let usual = UsualTime.secondsIntoDay(from: dates, now: now, calendar: calendar)
        let plan = ReminderPlan.make(config: config, usualSecondsIntoDay: usual, on: now, calendar: calendar)
        if !isDoneToday(now: now, calendar: calendar), isLitToday(now: now, calendar: calendar) {
            markAllDone(now: now, calendar: calendar)
        }
        if isDoneToday(now: now, calendar: calendar) {
            arm(at: Self.startOfNextDay(after: now, calendar: calendar))
            return
        }
        switch plan.step(now: Date(), lastSent: lastSentToday(now: now, calendar: calendar)) {
        case .send(let index):
            await fire(index: index, plan: plan, config: config)
        case .wait(let moment):
            arm(at: moment)
        case .finished:
            arm(at: Self.startOfNextDay(after: now, calendar: calendar))
        }
    }

    /// The moment a reminder is due. Asks GitHub again, and sends only if today's square is still empty.
    private func fire(index: Int, plan: ReminderPlan, config: ReminderConfig) async {
        isFiring = true
        defer { isFiring = false }
        await contributions.refreshAndWait()
        guard !Task.isCancelled else { return }

        let calendar = Calendar.current
        let now = Date()
        let paths = UserDefaults.standard.stringArray(forKey: ProjectStore.defaultsKey) ?? []
        let start = calendar.startOfDay(for: now)
        let local = await Task.detached { TodayCommits.summary(forProjectsAt: paths, since: start) }.value
        guard !Task.isCancelled else { return }

        if isLitToday(now: now, calendar: calendar) {
            markAllDone(now: now, calendar: calendar)
        } else {
            let context = ReminderContext(
                streak: contributions.snapshot?.currentStreak ?? 0,
                level: plan.level(of: index),
                minutesLeft: Self.minutesLeft(in: now, calendar: calendar),
                unpushedCommits: local.commits
            )
            let message = ReminderMessages.make(context, avoiding: previousBody)
            previousBody = message.body
            await notifications.send(
                title: message.title,
                body: message.body,
                group: Self.notificationID,
                sound: config.playsSound ? config.soundTheme : nil
            )
            UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Self.lastSentKey)
        }
        isFiring = false
        evaluate()
    }

    /// After every refresh from GitHub: once today's square is lit, stop for the day and take back a reminder
    /// that is still showing.
    private func contributionsRefreshed() {
        guard !isFiring else { return }
        if isLitToday(now: Date(), calendar: .current) {
            markAllDone(now: Date(), calendar: .current)
        }
        evaluate()
    }

    private func isLitToday(now: Date, calendar: Calendar) -> Bool {
        guard let weeks = contributions.snapshot?.weeks else { return false }
        return TodayActivity.graphCount(in: weeks, on: TodayActivity.dayString(for: now, calendar: calendar)) > 0
    }

    // MARK: Timer

    private func arm(at moment: Date) {
        let newTimer = Timer(fire: moment, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.evaluate() }
        }
        newTimer.tolerance = 2
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    // MARK: What was already done today

    /// When today's last reminder was sent, or nil when none was sent today.
    private func lastSentToday(now: Date, calendar: Calendar) -> Date? {
        let stored = UserDefaults.standard.double(forKey: Self.lastSentKey)
        guard stored > 0 else { return nil }
        let sent = Date(timeIntervalSince1970: stored)
        guard calendar.isDate(sent, inSameDayAs: now) else {
            previousBody = nil
            return nil
        }
        return sent
    }

    private func isDoneToday(now: Date, calendar: Calendar) -> Bool {
        UserDefaults.standard.string(forKey: Self.doneDayKey) == TodayActivity.dayString(for: now, calendar: calendar)
    }

    private func markAllDone(now: Date, calendar: Calendar) {
        UserDefaults.standard.set(TodayActivity.dayString(for: now, calendar: calendar), forKey: Self.doneDayKey)
        Task { await notifications.removeDelivered(inGroup: Self.notificationID) }
    }

    // MARK: Time maths

    static func minutesLeft(in now: Date, calendar: Calendar) -> Int {
        max(Int(nextMidnight(after: now, calendar: calendar).timeIntervalSince(now) / 60), 0)
    }

    /// A moment just after the next midnight, when tomorrow's plan can start.
    static func startOfNextDay(after now: Date, calendar: Calendar) -> Date {
        nextMidnight(after: now, calendar: calendar).addingTimeInterval(1)
    }

    private static func nextMidnight(after now: Date, calendar: Calendar) -> Date {
        calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0, second: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(86_400)
    }
}
