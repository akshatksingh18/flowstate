import Foundation
import UserNotifications

/// One notification FlowState sent, or has set for later: its request's identifier, words and the
/// time it is due.
struct SentNotification: Codable, Equatable {
    enum Kind: Equatable {
        case backup, install, bedtime, meal, weight, morning, other
    }

    var id: String
    var title: String
    var body: String
    var date: Date

    var kind: Kind {
        switch true {
        case id.hasPrefix("flowstate.reminder.backup"): .backup
        case id.hasPrefix("flowstate.reminder.install"): .install
        case id.hasPrefix("flowstate.bedtime"): .bedtime
        case id.hasPrefix("flowstate.log.meal"): .meal
        case id.hasPrefix("flowstate.log.weight"): .weight
        case id.hasPrefix("flowstate.morning"): .morning
        default: .other
        }
    }
}

/// Every notification FlowState sends, kept on this phone for 90 days so one swiped away isn't
/// lost, as the WHOOP app did. Each is recorded when it is set, with the time it is due; one cancelled
/// before then is dropped, and the same identifier set again replaces it. Rest-over alerts during a
/// workout aren't kept. A file in Application Support: not in the backup or the spreadsheet.
struct SentNotifications {
    static let days = 90
    static let seenKey = "notificationsSeen"
    private static let lock = NSLock()

    let file: URL

    static func standard() -> SentNotifications? {
        guard let support = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                         appropriateFor: nil, create: true) else { return nil }
        return SentNotifications(file: support.appendingPathComponent("sent-notifications.json"))
    }

    // MARK: Setting and cancelling

    /// Sets the request and records it.
    static func add(_ request: UNNotificationRequest, center: UNUserNotificationCenter = .current(), now: Date = .now) async throws {
        try await center.add(request)
        let trigger = request.trigger
        let due = (trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
            ?? (trigger as? UNTimeIntervalNotificationTrigger)?.nextTriggerDate() ?? now
        standard()?.change(now: now) {
            recording(SentNotification(id: request.identifier, title: request.content.title, body: request.content.body, date: due),
                      in: $0, now: now)
        }
    }

    /// Cancels pending requests and forgets them.
    static func cancel(_ identifiers: [String], center: UNUserNotificationCenter = .current(), now: Date = .now) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        standard()?.change(now: now) { cancelling(identifiers, in: $0, now: now) }
    }

    // MARK: The list

    /// Sent ones, newest first.
    func sent(now: Date = .now) -> [SentNotification] {
        Self.sent(Self.lock.withLock { read() }, now: now)
    }

    /// Whether one was sent after the page was last opened.
    func hasUnread(now: Date = .now, defaults: UserDefaults = .standard) -> Bool {
        Self.unread(sent(now: now), seen: defaults.object(forKey: Self.seenKey) as? Date)
    }

    static func markSeen(now: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(now, forKey: seenKey)
    }

    func change(now: Date, _ transform: ([SentNotification]) -> [SentNotification]) {
        Self.lock.withLock {
            let changed = Self.pruned(transform(read()), now: now)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            try? encoder.encode(changed).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    private func read() -> [SentNotification] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([SentNotification].self, from: data)) ?? []
    }

    // MARK: Pure

    /// The same identifier still to come is replaced, as iOS replaces a pending request.
    static func recording(_ item: SentNotification, in list: [SentNotification], now: Date) -> [SentNotification] {
        list.filter { !($0.id == item.id && $0.date > now) } + [item]
    }

    static func cancelling(_ identifiers: [String], in list: [SentNotification], now: Date) -> [SentNotification] {
        list.filter { !(identifiers.contains($0.id) && $0.date > now) }
    }

    static func pruned(_ list: [SentNotification], now: Date) -> [SentNotification] {
        list.filter { $0.date > now.addingTimeInterval(-Double(days) * 86_400) }
    }

    static func sent(_ list: [SentNotification], now: Date) -> [SentNotification] {
        pruned(list, now: now).filter { $0.date <= now }.sorted { $0.date > $1.date }
    }

    static func unread(_ sent: [SentNotification], seen: Date?) -> Bool {
        guard let newest = sent.first?.date else { return false }
        return seen.map { newest > $0 } ?? true
    }
}
