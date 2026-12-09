import Foundation

/// One tag's nights against your other nights over the last 90 days: each group's median, and
/// where the difference likely falls, the middle 80% of differences over 1,000 reshuffles of
/// those nights (a bootstrap), for the night and for the day after it. A pattern in your nights,
/// not proof of a cause. Pure.
struct TagEffect: Equatable {
    static let days = 90
    /// Tagged nights and other nights each need this many with Watch data.
    static let minimumNights = 5
    static let reshuffles = 1_000
    /// The likely range holds this share of the reshuffled differences: 4 in 5.
    static let likely = 0.8

    enum Metric: CaseIterable {
        /// Recovery's score.
        case recovery
        /// ms
        case hrv
        /// bpm
        case sleepingHeartRate
        /// minutes asleep, from a Watch night
        case asleep
        /// The day after the night: its Strain, once the day is over.
        case nextStrain
        /// The day after the night: kcal eaten, once the day is over and only with food logged.
        case nextEaten

        /// Read from the day after, not from the night.
        var isNextDay: Bool { self == .nextStrain || self == .nextEaten }
    }

    struct Difference: Equatable {
        let metric: Metric
        /// Medians of the tagged nights and of the others.
        let tagged: Double
        let others: Double
        /// The likely range of `change`.
        let low: Double
        let high: Double

        var change: Double { tagged - others }
        /// A range that doesn't cross zero.
        var isClear: Bool { low > 0 || high < 0 }
    }

    /// One night as the effects read it.
    struct Night: Equatable {
        let day: Day
        /// The tags in effect.
        let tags: Set<String>
        /// Tags this night can't speak for, such as a food tag without food logged.
        let skips: Set<String>
        let values: [Metric: Double]
        /// The evening before was a Friday or Saturday.
        var isWeekend = false

        /// The night has Watch data, so it counts; the day after alone doesn't make it count.
        var hasWatchNight: Bool { values.keys.contains { !$0.isNextDay } }
    }

    let name: String
    /// Tagged nights with Watch data, and the other nights with Watch data that count against them.
    let tagged: Int
    let others: Int
    /// One per metric with enough nights in both groups, in `Metric` order.
    let differences: [Difference]
    /// ms, HRV on each tagged night and on each other night, for the dots.
    let taggedHRV: [Double]
    let otherHRV: [Double]
    /// What else was usually true on its nights; only once the tag is ready.
    let companions: TagCompanions?

    var isReady: Bool { tagged >= Self.minimumNights && others >= Self.minimumNights }

    /// Every tag on any of `nights`: ready ones first, each group by tagged nights, most first.
    static func make(_ nights: [Night]) -> [TagEffect] {
        let names = Set(nights.flatMap(\.tags))
        let effects = names.map { name in effect(name, nights) }
        return effects.sorted { a, b in
            if a.isReady != b.isReady { return a.isReady }
            if a.tagged != b.tagged { return a.tagged > b.tagged }
            return a.name < b.name
        }
    }

    static func effect(_ name: String, _ nights: [Night]) -> TagEffect {
        let counted = nights.filter { !$0.skips.contains(name) && $0.hasWatchNight }
        let tagged = counted.filter { $0.tags.contains(name) }
        let others = counted.filter { !$0.tags.contains(name) }
        let differences = Metric.allCases.compactMap { metric in
            difference(metric, tagged: tagged.compactMap { $0.values[metric] }, others: others.compactMap { $0.values[metric] },
                       seed: seed(name, metric))
        }
        let ready = tagged.count >= minimumNights && others.count >= minimumNights
        return TagEffect(name: name, tagged: tagged.count, others: others.count, differences: ready ? differences : [],
                         taggedHRV: tagged.compactMap { $0.values[.hrv] }, otherHRV: others.compactMap { $0.values[.hrv] },
                         companions: ready ? TagCompanions.make(name, nights) : nil)
    }

    /// Medians and the likely range; nil unless both groups have `minimumNights` values.
    static func difference(_ metric: Metric, tagged: [Double], others: [Double], seed: UInt64) -> Difference? {
        guard tagged.count >= minimumNights, others.count >= minimumNights,
              let middle = Statistics.median(tagged), let usual = Statistics.median(others) else { return nil }
        var random = SplitMix(seed: seed)
        let shifts = (0..<reshuffles).compactMap { _ -> Double? in
            guard let a = Statistics.median(resample(tagged, &random)), let b = Statistics.median(resample(others, &random)) else { return nil }
            return a - b
        }.sorted()
        let tail = (1 - likely) / 2
        guard let low = quantile(shifts, tail), let high = quantile(shifts, 1 - tail) else { return nil }
        return Difference(metric: metric, tagged: middle, others: usual, low: low, high: high)
    }

    /// The value at `share` of the way through sorted `values`, between neighbours.
    static func quantile(_ values: [Double], _ share: Double) -> Double? {
        guard !values.isEmpty else { return nil }
        let place = share * Double(values.count - 1)
        let below = Int(place.rounded(.down)), above = Int(place.rounded(.up))
        return values[below] + (values[above] - values[below]) * (place - Double(below))
    }

    /// The nights ending on `today` over `days`, with what the logs and stored days hold; the day after's
    /// Strain needs `profile`.
    static func nights(today: Day, history: ScoreHistory, logs: TagLogs, profile: Profile? = nil, days: Int = TagEffect.days) -> [Night] {
        (0..<days).reversed().map { back in
            let day = today.adding(days: -back, calendar: history.calendar)
            let night = logs.night(day, history: history)
            let tags = Set(logs.onNight(day, history: history).effective)
            let names = tags.union(TagName.automatic)
            let evening = day.adding(days: -1, calendar: history.calendar).start(calendar: history.calendar)
            let after = nextDay(day, today: today, history: history, logs: logs, profile: profile)
            return Night(day: day, tags: tags, skips: Set(names.filter { !AutoTags.counts($0, on: night) }),
                         values: values(day, history: history).merging(after) { measured, _ in measured },
                         isWeekend: [6, 7].contains(history.calendar.component(.weekday, from: evening)))
        }
    }

    /// The night's Recovery, HRV, sleeping heart rate and minutes asleep, each when known.
    static func values(_ day: Day, history: ScoreHistory) -> [Metric: Double] {
        var values: [Metric: Double] = [:]
        values[.recovery] = Recovery.compute(day, history: history).value?.score
        guard let stored = history[day] else { return values }
        values[.hrv] = Recovery.Input.hrv.value(stored).map { exp($0) }
        values[.sleepingHeartRate] = stored.sleepingHeartRate
        if let sleep = stored.sleep, sleep.fromWatch { values[.asleep] = sleep.asleepSeconds / 60 }
        return values
    }

    /// The day after the night that ended on `day` (that same day): its Strain with `profile`, and
    /// the kcal logged when food was; nothing for a day not yet over.
    static func nextDay(_ day: Day, today: Day, history: ScoreHistory, logs: TagLogs, profile: Profile?) -> [Metric: Double] {
        guard day < today else { return [:] }
        var values: [Metric: Double] = [:]
        if let profile { values[.nextStrain] = Strain.compute(day, history: history, profile: profile).value?.strain }
        if let intake = logs.intake[day], !intake.isEmpty { values[.nextEaten] = intake.compactMap(\.energy).reduce(0, +) }
        return values
    }

    private static func resample(_ values: [Double], _ random: inout SplitMix) -> [Double] {
        values.indices.map { _ in values[Int(random.next() % UInt64(values.count))] }
    }

    /// The same reshuffles for the same tag and metric every time, so a page reads the same on each open.
    static func seed(_ name: String, _ metric: Metric) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in name.utf8 { hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3 }
        return hash ^ UInt64(Metric.allCases.firstIndex(of: metric) ?? 0)
    }
}

/// A small seeded generator (SplitMix64), so the reshuffles repeat exactly.
struct SplitMix {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
