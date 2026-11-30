import Foundation

/// Everything the Workouts page shows from the stored history: this week's and earlier
/// workouts, record-based bests and the pace-at-heart-rate trend.
struct WorkoutsModel: Equatable {
    struct Item: Equatable {
        let ref: WorkoutRef
        let label: String
        let sub: String
        let strain: Double?
    }

    struct Bests: Equatable {
        struct Run: Equatable {
            let metres: Double
            let day: Day
        }

        /// The longest run in the history.
        let longestRun: Run?
        let runsThisMonth: Int
        let bestMonthRuns: Int
    }

    struct PaceTrend: Equatable {
        let reference: Double
        let weeks: [WorkoutProgress.WeekPace]
    }

    static let earlierLimit = 20
    static let trendWeeks = 8
    /// The best-effort distance shown in the bests.
    static let effortMetres = 5_000.0

    let thisWeek: [Item]
    let earlier: [Item]
    let bests: Bests
    /// nil until two weeks have a usable run.
    let paceTrend: PaceTrend?
    /// Runs long enough for a 5 km best effort, newest first.
    let effortRuns: [WorkoutRecord]

    static func make(
        history inputs: [DailyInputs], profile: Profile, today: Day, weekday: Int, units: Units = Units(),
        calendar: Calendar = .current
    ) -> WorkoutsModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let weekStart = today.weekStart(weekday: weekday, calendar: calendar)
        let days = inputs.filter { $0.day <= today && !$0.workouts.isEmpty }.sorted { $0.day > $1.day }

        var thisWeek: [Item] = []
        var earlier: [Item] = []
        for inputs in days {
            let strain = Strain.compute(inputs.day, history: history, profile: profile).value
            let isThisWeek = inputs.day >= weekStart
            if !isThisWeek && earlier.count >= earlierLimit { continue }
            let items = inputs.workouts.reversed().map { record in
                item(record, day: inputs.day, today: today, isThisWeek: isThisWeek,
                     strain: strain?.workouts.first { $0.record == record }?.strain, units: units, calendar: calendar)
            }
            if isThisWeek { thisWeek += items } else { earlier += items.prefix(earlierLimit - earlier.count) }
        }

        let runs = days.flatMap { day in day.workouts.filter { $0.activity == WorkoutRecord.running }.map { (day.day, $0) } }
        return WorkoutsModel(
            thisWeek: thisWeek,
            earlier: earlier,
            bests: bests(runs, today: today),
            paceTrend: paceTrend(inputs, today: today, history: history, profile: profile, weekday: weekday, calendar: calendar),
            effortRuns: runs.map { $0.1 }.filter { ($0.distance ?? 0) >= effortMetres }
        )
    }

    static func item(_ record: WorkoutRecord, day: Day, today: Day, isThisWeek: Bool, strain: Double?, units: Units,
                     calendar: Calendar) -> Item {
        let when = day == today ? "today" : isThisWeek ? Format.weekday(day, wide: true, calendar: calendar) : Format.shortDate(day, calendar: calendar)
        let seconds = record.end.timeIntervalSince(record.start)
        var parts: [String] = []
        if let metres = record.distance, metres > 0 { parts.append("\(units.distanceText(metres, digits: 2)) \(units.distanceName)") }
        parts.append(Format.elapsed(seconds))
        return Item(ref: WorkoutRef(day: day, record: record), label: "\(Format.activity(record.activity)) · \(when)",
                    sub: parts.joined(separator: " · "), strain: strain)
    }

    static func bests(_ runs: [(Day, WorkoutRecord)], today: Day) -> Bests {
        let longest = runs.compactMap { day, record in record.distance.map { Bests.Run(metres: $0, day: day) } }.max { $0.metres < $1.metres }
        let months = Dictionary(grouping: runs) { "\($0.0.year)-\($0.0.month)" }.mapValues(\.count)
        return Bests(
            longestRun: longest,
            runsThisMonth: months["\(today.year)-\(today.month)"] ?? 0,
            bestMonthRuns: months.values.max() ?? 0
        )
    }

    static func paceTrend(
        _ inputs: [DailyInputs], today: Day, history: ScoreHistory, profile: Profile, weekday: Int, calendar: Calendar
    ) -> PaceTrend? {
        guard let resting = Strain.anchors(today, history: history, profile: profile).value?.restingHeartRate else { return nil }
        let firstWeek = today.weekStart(weekday: weekday, calendar: calendar).adding(days: -7 * (trendWeeks - 1), calendar: calendar)
        let efforts = WorkoutProgress.runEfforts(inputs.filter { $0.day >= firstWeek && $0.day <= today }, calendar: calendar)
        guard let reference = WorkoutProgress.referenceHeartRate(efforts) else { return nil }
        let weeks = WorkoutProgress.weeklyPace(efforts, reference: reference, resting: resting, weekday: weekday, calendar: calendar)
        return weeks.count >= 2 ? PaceTrend(reference: reference, weeks: weeks) : nil
    }

    /// The fastest 5 km over the runs given, and where the newest run ranks.
    struct Effort: Equatable {
        let best: Double
        let bestStart: Date
        let latest: Double?
        /// 1 is the fastest.
        let latestRank: Int?
    }

    /// `series` newest first.
    static func effort(_ series: [(WorkoutRecord, [DistancePoint])]) -> Effort? {
        let times = series.compactMap { record, points in
            WorkoutProgress.bestEffort(points, metres: effortMetres).map { (record: record, seconds: $0) }
        }
        guard let best = times.min(by: { $0.seconds < $1.seconds }) else { return nil }
        let latest = series.first.flatMap { first in times.first { $0.record == first.0 } }
        let rank = latest.map { latest in times.filter { $0.seconds < latest.seconds }.count + 1 }
        return Effort(best: best.seconds, bestStart: best.record.start, latest: latest?.seconds, latestRank: rank)
    }
}
