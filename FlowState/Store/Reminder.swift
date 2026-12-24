import Foundation

/// What Today reminds of: a backup that is too old, an automatic one that stopped, or the install
/// about to end. Pure; the same rules say when the phone's one notification for each comes.
enum Reminder: Equatable {
    /// More days than this without a backup earn a reminder.
    static let backupDays = 14
    /// The hour notifications come at.
    static let hour = 9

    /// `days` since the last backup; nil when there never was one.
    case backup(days: Int?)
    /// The last automatic backup failed.
    case backupStopped
    case installEnds(today: Bool)

    enum Automatic: Equatable { case working, stopped }

    struct Facts: Equatable {
        var lastExport: Date?
        /// Nil while automatic backup is off. Working, it asks for nothing: it is made when the app opens.
        var automatic: Automatic?
        /// When the app was first opened, which the wait for a first backup counts from.
        var firstOpened: Date?
        /// When the install stops opening; nil for a build no profile signs.
        var expiry: Date?
        /// Reminders stay away until then.
        var snoozedUntil: Date?
    }

    /// What to show now; the install comes first.
    static func current(_ facts: Facts, now: Date, calendar: Calendar) -> Reminder? {
        if let until = facts.snoozedUntil, now < until { return nil }
        if let expiry = facts.expiry, expiry > now {
            let days = wholeDays(from: now, to: expiry, calendar)
            if days <= 1 { return .installEnds(today: days == 0) }
        }
        if let automatic = facts.automatic { return automatic == .stopped ? .backupStopped : nil }
        guard let since = facts.lastExport ?? facts.firstOpened else { return nil }
        let days = wholeDays(from: since, to: now, calendar)
        guard days > backupDays else { return nil }
        return .backup(days: facts.lastExport == nil ? nil : days)
    }

    /// Where "Remind me tomorrow" moves it to.
    static func tomorrow(_ now: Date, calendar: Calendar) -> Date {
        Day(now, calendar: calendar).adding(days: 1, calendar: calendar).start(calendar: calendar)
    }

    struct Alert: Equatable {
        let reminder: Reminder
        let date: Date
    }

    /// The notifications still to come: the morning a backup is a day too old, and the morning
    /// before the install ends.
    static func alerts(_ facts: Facts, now: Date, calendar: Calendar) -> [Alert] {
        var alerts: [Alert] = []
        if facts.automatic != .working, let since = facts.lastExport ?? facts.firstOpened {
            let days = backupDays + 1
            let date = morning(Day(since, calendar: calendar).adding(days: days, calendar: calendar), calendar)
            alerts.append(Alert(reminder: .backup(days: facts.lastExport == nil ? nil : days), date: date))
        }
        if let expiry = facts.expiry {
            let date = morning(Day(expiry, calendar: calendar).adding(days: -1, calendar: calendar), calendar)
            alerts.append(Alert(reminder: .installEnds(today: false), date: date))
        }
        return alerts.filter { $0.date > now }
    }

    private static func wholeDays(from: Date, to: Date, _ calendar: Calendar) -> Int {
        let start = Day(from, calendar: calendar).start(calendar: calendar)
        let end = Day(to, calendar: calendar).start(calendar: calendar)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    private static func morning(_ day: Day, _ calendar: Calendar) -> Date {
        calendar.date(byAdding: .hour, value: hour, to: day.start(calendar: calendar)) ?? day.start(calendar: calendar)
    }

    // MARK: Words

    var title: String {
        switch self {
        case .backup: "Back up your records"
        case .backupStopped: "Automatic backup stopped"
        case .installEnds(let today): today ? "The install ends today" : "The install ends tomorrow"
        }
    }

    var sub: String {
        switch self {
        case .backup(let days?): "Last backup \(days) days ago"
        case .backup(nil): "They are only on this phone, with no backup yet"
        case .backupStopped: "Tap to see why and start it again"
        case .installEnds: "Renew it with IPA Installer to keep the app opening"
        }
    }
}

extension Reminder {
    static let snoozeKey = "reminderSnoozedUntil"

    /// Puts every reminder off until tomorrow.
    static func snooze(now: Date = .now, calendar: Calendar = .current, _ defaults: UserDefaults = .standard) {
        defaults.set(tomorrow(now, calendar: calendar), forKey: snoozeKey)
    }

    static func snoozedUntil(_ defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: snoozeKey) as? Date
    }
}
