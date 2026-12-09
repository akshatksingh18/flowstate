import HealthKit

/// Per-type HealthKit anchors, the days still to recompute and the sync start date, kept in
/// UserDefaults. They describe this phone's Health database, so they are not part of a backup:
/// a restore forgets the anchors and the next sync recomputes.
struct SyncState {
    /// How far back the first sync reads. Later syncs only follow the anchors.
    static let initialLookbackDays = 35

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private static let epochKey = "sync.epoch"
    private static let lastSyncKey = "sync.last"
    private static let pendingKey = "sync.pending"
    private static func anchorKey(_ type: HKSampleType) -> String { "sync.anchor.\(type.identifier)" }

    /// Whether a sync has started on this phone: the epoch is set by the first one.
    var hasStarted: Bool { defaults.object(forKey: Self.epochKey) != nil }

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

    /// The next sync reads every type again from the start date.
    func forgetAnchors() {
        for entry in HealthCatalog.observed { defaults.removeObject(forKey: Self.anchorKey(entry.type)) }
    }

    /// Days a sync found changed and has not saved yet, so an interrupted one carries on.
    var pendingDays: Set<Day> {
        get { Set((defaults.stringArray(forKey: Self.pendingKey) ?? []).compactMap { Day(key: $0) }) }
        nonmutating set { defaults.set(newValue.map(\.key).sorted(), forKey: Self.pendingKey) }
    }

    var lastSync: Date? { defaults.object(forKey: Self.lastSyncKey) as? Date }

    func markSynced(_ date: Date = .now) {
        defaults.set(date, forKey: Self.lastSyncKey)
    }
}
