import Foundation

/// The numbers behind Progress, from what was logged only: no day is forward-filled, and a
/// period with no reading is absent, never zero.
enum BodyProgress {
    /// Each day's weight: its first reading. Oldest first.
    /// FlowState's weigh-ins and the plausible weights other apps wrote to Apple Health, oldest
    /// first. Another app's are shown in the unit of the newest own weigh-in.
    static func merged(_ own: [WeightReading], health: [HealthWeight], calendar: Calendar = .current) -> [WeightReading] {
        let unit = own.max { $0.measuredAt < $1.measuredAt }?.enteredUnit ?? .kg
        let others = health.filter { WeightReading.plausibleKilograms.contains($0.kilograms) }.map {
            WeightReading(id: $0.id, day: Day($0.measuredAt, calendar: calendar), kilograms: $0.kilograms, enteredUnit: unit,
                          measuredAt: $0.measuredAt, revision: 0, healthRevision: nil, source: $0.source)
        }
        return (own + others).sorted { $0.measuredAt < $1.measuredAt }
    }

    static func dailyWeights(_ readings: [WeightReading]) -> [(day: Day, kilograms: Double)] {
        let byDay = Dictionary(grouping: readings, by: \.day)
        return byDay.keys.sorted().compactMap { day in
            byDay[day]?.min { $0.measuredAt < $1.measuredAt }.map { (day: day, kilograms: $0.kilograms) }
        }
    }

    /// The mean of the daily weights in the seven days ending `day`, with how many days had one.
    static func sevenDayMean(_ readings: [WeightReading], endingOn day: Day, calendar: Calendar = .current) -> (kilograms: Double, days: Int)? {
        let first = day.adding(days: -6, calendar: calendar)
        let values = dailyWeights(readings).filter { $0.day >= first && $0.day <= day }.map(\.kilograms)
        guard !values.isEmpty else { return nil }
        return (values.reduce(0, +) / Double(values.count), values.count)
    }

    struct WeekBlock: Equatable {
        let start: Day
        let kilograms: Double
        let days: Int
        /// Against the week just before; nil when that week had no weigh-in.
        let change: Double?
    }

    /// Weekly blocks starting on `weekday` (1 Sunday ... 7 Saturday), so a week's mean lines up
    /// with its tape session. Newest first.
    static func weekBlocks(_ readings: [WeightReading], weekday: Int, calendar: Calendar = .current) -> [WeekBlock] {
        let grouped = Dictionary(grouping: dailyWeights(readings)) { blockStart($0.day, weekday: weekday, calendar: calendar) }
        var previous: WeekBlock?
        var blocks: [WeekBlock] = []
        for start in grouped.keys.sorted() {
            let values = grouped[start, default: []].map(\.kilograms)
            let mean = values.reduce(0, +) / Double(values.count)
            let before = previous.flatMap { $0.start.adding(days: 7, calendar: calendar) == start ? $0 : nil }
            let block = WeekBlock(start: start, kilograms: mean, days: values.count, change: before.map { mean - $0.kilograms })
            blocks.append(block)
            previous = block
        }
        return blocks.reversed()
    }

    static func blockStart(_ day: Day, weekday: Int, calendar: Calendar = .current) -> Day {
        day.weekStart(weekday: weekday, calendar: calendar)
    }

    /// A site's change since the latest earlier session that measured it.
    static func change(at site: BodySite, in measurement: BodyMeasurement, history: [BodyMeasurement]) -> Double? {
        guard let now = measurement[site] else { return nil }
        let earlier = history
            .filter { $0.id != measurement.id && $0.recordedAt < measurement.recordedAt && $0[site] != nil }
            .max { $0.recordedAt < $1.recordedAt }
        return earlier?[site].map { now - $0 }
    }

    /// The phase in force on `day`: the latest one started on or before it.
    static func phase(on day: Day, in phases: [GoalPhase]) -> GoalPhase? {
        phases.filter { $0.startDay <= day }.max { $0.startDay < $1.startDay }
    }
    // MARK: Trend and target

    /// Energy in a kilogram of body-weight change, the usual rule of thumb (about 3,500 kcal
    /// per pound).
    static let kcalPerKilogram = 7_700.0
    /// A maintaining week is on target within this change, in kg.
    static let maintainTolerance = 0.25
    static let trendDays = 28

    struct Trend: Equatable {
        /// Kilograms per week, negative when losing.
        let perWeek: Double
        /// The days between the first and last weigh-in it uses.
        let span: Int
    }

    /// The least-squares slope of the daily weights in the `days` ending `day`. It needs four
    /// weighed days spread over at least two weeks.
    static func trend(_ readings: [WeightReading], endingOn day: Day, days: Int = trendDays, calendar: Calendar = .current) -> Trend? {
        let first = day.adding(days: -(days - 1), calendar: calendar)
        let points = dailyWeights(readings).filter { $0.day >= first && $0.day <= day }
        guard points.count >= 4, let start = points.first?.day, let end = points.last?.day else { return nil }
        let span = offset(from: start, to: end, calendar: calendar)
        guard span >= 14 else { return nil }
        let xs = points.map { Double(offset(from: start, to: $0.day, calendar: calendar)) }
        let ys = points.map(\.kilograms)
        return Statistics.line(xs, ys).map { Trend(perWeek: $0.slope * 7, span: span) }
    }

    /// Whether a week's change meets the phase: at least the rate in its direction, or within
    /// `maintainTolerance` when maintaining.
    static func onTarget(_ change: Double, phase: GoalPhase?) -> Bool {
        guard let phase else { return false }
        if let rate = phase.ratePerWeek { return rate < 0 ? change <= rate : change >= rate }
        return phase.phase == .maintain && abs(change) <= maintainTolerance
    }

    /// Where the rate leads from `kilograms` on `from` by `end`.
    static func endsNear(_ kilograms: Double, ratePerWeek: Double, from: Day, to end: Day, calendar: Calendar = .current) -> Double {
        kilograms + ratePerWeek * Double(offset(from: from, to: end, calendar: calendar)) / 7
    }

    /// The planned weight on `day`: the 7-day mean when the phase started, moved by its rate
    /// up to its end day.
    static func target(on day: Day, phase: GoalPhase, readings: [WeightReading], calendar: Calendar = .current) -> Double? {
        guard let rate = phase.ratePerWeek, day >= phase.startDay,
              let start = sevenDayMean(readings, endingOn: phase.startDay, calendar: calendar)?.kilograms
        else { return nil }
        return endsNear(start, ratePerWeek: rate, from: phase.startDay, to: min(day, phase.endDay ?? day), calendar: calendar)
    }

    /// The 7-day mean on each weighed day from `first`, oldest first.
    static func meanLine(_ readings: [WeightReading], from first: Day, calendar: Calendar = .current) -> [(day: Day, kilograms: Double)] {
        dailyWeights(readings).filter { $0.day >= first }.compactMap { point in
            sevenDayMean(readings, endingOn: point.day, calendar: calendar).map { (day: point.day, kilograms: $0.kilograms) }
        }
    }

    // MARK: Scale against the food log

    struct ScaleCheck: Equatable {
        /// Daily means over the days with both food logged and a maintenance estimate.
        let eaten: Double
        let maintenance: Double
        let days: Int
        /// The weekly change the gap predicts, in kg.
        var predictedPerWeek: Double { (eaten - maintenance) * 7 / BodyProgress.kcalPerKilogram }
    }

    /// The food log's prediction from the days with both food logged and an estimate; it
    /// needs `minimumDays` of them.
    static func scaleCheck(eaten: [Day: Double], maintenance: [Day: Double], minimumDays: Int = 7) -> ScaleCheck? {
        let days = eaten.keys.filter { maintenance[$0] != nil }
        guard days.count >= minimumDays else { return nil }
        let count = Double(days.count)
        return ScaleCheck(eaten: days.compactMap { eaten[$0] }.reduce(0, +) / count,
                          maintenance: days.compactMap { maintenance[$0] }.reduce(0, +) / count, days: days.count)
    }

    // MARK: Weigh-in list

    struct WeighInWeek: Equatable {
        struct Item: Equatable {
            let reading: WeightReading
            /// The day's first weigh-in, the one that counts as its weight.
            let counts: Bool
        }

        let start: Day
        /// The mean of the week's daily weights.
        let kilograms: Double
        /// Newest first.
        let items: [Item]
    }

    /// Every weigh-in by week (newest first), each marked whether it is its day's weight.
    static func weighInWeeks(_ readings: [WeightReading], weekday: Int, calendar: Calendar = .current) -> [WeighInWeek] {
        let firsts = Set(Dictionary(grouping: readings, by: \.day).values.compactMap { day in day.min { $0.measuredAt < $1.measuredAt }?.id })
        let weeks = Dictionary(grouping: readings) { blockStart($0.day, weekday: weekday, calendar: calendar) }
        return weeks.keys.sorted(by: >).compactMap { start in
            let own = weeks[start, default: []].sorted { $0.measuredAt > $1.measuredAt }
            let counted = own.filter { firsts.contains($0.id) }.map(\.kilograms)
            guard !counted.isEmpty else { return nil }
            return WeighInWeek(start: start, kilograms: counted.reduce(0, +) / Double(counted.count),
                               items: own.map { WeighInWeek.Item(reading: $0, counts: firsts.contains($0.id)) })
        }
    }

    /// The unit chosen in Settings, else the one the latest weigh-in was typed in, so the page
    /// answers in it.
    static func displayUnit(_ readings: [WeightReading], preferred: MassUnit? = nil) -> MassUnit {
        preferred ?? readings.max { $0.measuredAt < $1.measuredAt }?.enteredUnit ?? .kg
    }

    // MARK: Measurements and photos

    struct SiteChange: Equatable {
        let inches: Double
        let since: Day
    }

    /// A site's change from the latest session at least `days` before its newest, or from its
    /// first session when none is that old.
    static func change(at site: BodySite, over days: Int, history: [BodyMeasurement], calendar: Calendar = .current) -> SiteChange? {
        let measured = history.filter { $0[site] != nil }.sorted { $0.recordedAt < $1.recordedAt }
        guard measured.count > 1, let latest = measured.last, let now = latest[site] else { return nil }
        let cutoff = latest.day.adding(days: -days, calendar: calendar)
        let base = measured.last(where: { $0.day <= cutoff }) ?? measured[0]
        guard base.id != latest.id, let then = base[site] else { return nil }
        return SiteChange(inches: now - then, since: base.day)
    }

    /// Photos by day, newest day first, keeping the latest of each pose that day.
    static func photoSets(_ photos: [ProgressPhoto]) -> [(day: Day, photos: [ProgressPhoto])] {
        let byDay = Dictionary(grouping: photos, by: \.day)
        return byDay.keys.sorted(by: >).map { day in
            let own = byDay[day, default: []]
            let picked = PhotoPose.allCases.compactMap { pose in own.filter { $0.pose == pose }.max { $0.takenAt < $1.takenAt } }
            return (day: day, photos: picked)
        }
    }

    /// The newest photo of `pose` on or before `day`, for the camera's outline and comparing.
    static func photo(_ pose: PhotoPose, onOrBefore day: Day, in photos: [ProgressPhoto]) -> ProgressPhoto? {
        photos.filter { $0.pose == pose && $0.day <= day }.max { $0.takenAt < $1.takenAt }
    }

    private static func offset(from start: Day, to end: Day, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: start.start(calendar: calendar), to: end.start(calendar: calendar)).day ?? 0
    }
}
