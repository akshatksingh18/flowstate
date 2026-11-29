import HealthKit

/// Per-type HealthKit anchors and the sync start date, kept in UserDefaults. They describe this
/// phone's Health database, so they are not part of a backup: after a restore the next sync
/// starts fresh and recomputes.
struct SyncState {
    /// How far back the first sync reads. Later syncs only follow the anchors.
    static let initialLookbackDays = 35

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private static let epochKey = "sync.epoch"
    private static let lastSyncKey = "sync.last"
    private static func anchorKey(_ type: HKSampleType) -> String { "sync.anchor.\(type.identifier)" }

    /// Fixed at the first sync so the anchored queries keep one stable predicate.
    func epoch(now: Date = .now, calendar: Calendar = .current) -> Date {
        if let stored = defaults.object(forKey: Self.epochKey) as? Date { return stored }
        let start = Day(now, calendar: calendar).adding(days: -Self.initialLookbackDays, calendar: calendar).start(calendar: calendar)
        defaults.set(start, forKey: Self.epochKey)
        return start
    }

    func anchor(for type: HKSampleType) -> HKQueryAnchor? {
        guard let data = defaults.data(forKey: Self.anchorKey(type)) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
    }

    func setAnchor(_ anchor: HKQueryAnchor, for type: HKSampleType) {
        guard let data = try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true) else { return }
        defaults.set(data, forKey: Self.anchorKey(type))
    }

    var lastSync: Date? { defaults.object(forKey: Self.lastSyncKey) as? Date }

    func markSynced(_ date: Date = .now) {
        defaults.set(date, forKey: Self.lastSyncKey)
    }
}
