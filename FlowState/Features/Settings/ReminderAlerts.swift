import UserNotifications

/// The reminders' facts on this phone, and their local notifications: one for an old backup and
/// one the morning before the install ends. They are set again whenever the app opens.
@MainActor
enum ReminderAlerts {
    private static let prefix = "flowstate.reminder."
    private static let profile = ProvisioningProfile.installed()

    static var facts: Reminder.Facts {
        Reminder.Facts(lastExport: Backup.lastExport(), automatic: AutoBackup.shared.state.map { $0.failure == nil ? .working : .stopped },
                       firstOpened: ProbeLog.firstLaunch(), expiry: profile?.expiry, snoozedUntil: Reminder.snoozedUntil())
    }

    /// Today's reminder; a demo launch shows one only when its page asks for it.
    static func current() -> Reminder? {
        if DemoMode.page == "reminder-stopped" { return .backupStopped }
        if DemoMode.isOn { return DemoMode.page?.hasPrefix("reminder") == true ? .backup(days: 15) : nil }
        return Reminder.current(facts, now: .now, calendar: .current)
    }

    /// Asks for notifications the first time, then sets what is to come.
    static func allow() async -> String? {
        guard !DemoMode.isOn else { return nil }
        let message = await RestAlerts.shared.requestPermission()
        return await schedule() ?? message
    }

    /// Replaces both notifications; returns a message when one couldn't be set.
    @discardableResult
    static func schedule() async -> String? {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        SentNotifications.cancel(["\(prefix)backup", "\(prefix)install"], center: center)
        guard settings.authorizationStatus == .authorized else { return nil }
        for alert in Reminder.alerts(facts, now: .now, calendar: .current) {
            let content = UNMutableNotificationContent()
            content.title = alert.reminder.title
            content.body = alert.reminder.sub
            content.sound = .default
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: alert.date)
            let request = UNNotificationRequest(identifier: prefix + name(alert.reminder), content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
            do {
                try await SentNotifications.add(request, center: center)
            } catch {
                return "The reminder couldn't be set: \(error.localizedDescription)"
            }
        }
        return nil
    }

    private static func name(_ reminder: Reminder) -> String {
        switch reminder {
        case .backup, .backupStopped: "backup"
        case .installEnds: "install"
        }
    }
}
