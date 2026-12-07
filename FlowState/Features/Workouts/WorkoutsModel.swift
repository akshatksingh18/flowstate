import Foundation

/// Everything the Workouts page shows from the stored history: the last seven days, the workouts
/// week by week, record-based bests, the pace-at-heart-rate trend and easy and harder running. A finished treadmill session
/// that no Health workout covers for half its time is a row of its own, as on Today.
struct WorkoutsModel: Equatable {
    struct Item: Equatable {
        let ref: WorkoutRef
        let name: String
        let sub: String
        let strain: Double?
        /// The treadmill session the row is; nil for a Health workout.
        var treadmill: UUID?
    }

    /// One row's workout before it is worded.
    private struct Entry {
        let day: Day
        let record: WorkoutRecord
        let strain: Double?
        let treadmill: TreadmillSession?
    }

    struct Week: Equatable {
        let title: String
        /// "4 workouts · 3h 19m · 12.6 km"
        let total: String
        let items: [Item]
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

    /// Earlier weeks are listed whole until they hold this many workouts.
    static let earlierLimit = 20
    static let trendWeeks = 8
    /// The best-effort distance shown in the bests.
    static let effortMetres = 5_000.0

    /// nil without any workout in the history.
    let recent: RecentWorkouts?
    /// Newest first; weeks without a workout are left out.
    let weeks: [Week]
    let bests: Bests
    /// nil until two weeks have a usable run.
    let paceTrend: PaceTrend?
    /// Runs long enough for a 5 km best effort, newest first.
    let effortRuns: [WorkoutRecord]
    /// This week's exercise minutes and strength days; nil without exercise minutes this week.
    var activity: ActivityWeek? = nil
    /// The longest run of the last 30 days, which sets the next run's limit; nil without one.
    var longestRun: RunJump.Longest? = nil
    /// The last 30 days' runs, oldest first, for the limit's chart.
    var recentRuns: [Bests.Run] = []
    /// Easy and harder running time over 4 weeks; nil without an hour of running with heart rate.
    var intensity: RunIntensity? = nil
    /// The average day's Strain over 7-day spans against the 4 before; nil without the last 7 days scored.
    var load: StrainWeeks? = nil

    static func make(
        history inputs: [DailyInputs], profile: Profile, today: Day, weekday: Int, units: Units = Units(),
        treadmill: [TreadmillSession] = [], liftDays: Set<Day> = [], now: Date? = nil, calendar: Calendar = .current,
        locale: Locale = .current
    ) -> WorkoutsModel {
        let history = ScoreHistory(inputs, calendar: calendar)
        let weekStart = today.weekStart(weekday: weekday, calendar: calendar)
        let days = inputs.filter { $0.day <= today && !$0.workouts.isEmpty }.sorted { $0.day > $1.day }
        let extra = treadmillRecords(treadmill, inputs: inputs, today: today, calendar: calendar)

        var entries: [Entry] = days.flatMap { inputs -> [Entry] in
            let strain = Strain.compute(inputs.day, history: history, profile: profile).value
            return inputs.workouts.map { record in
                Entry(day: inputs.day, record: record, strain: strain?.workouts.first { $0.record == record }?.strain, treadmill: nil)
            }
        }
        entries += extra.map { Entry(day: $0.day, record: $0.record, strain: nil, treadmill: $0.session) }
        let grouped = Dictionary(grouping: entries) { $0.day.weekStart(weekday: weekday, calendar: calendar) }
        var weeks: [Week] = []
        var earlier = 0
        for start in grouped.keys.sorted(by: >) where earlier < earlierLimit {
            let weekEntries = (grouped[start] ?? []).sorted { $0.record.start > $1.record.start }
            let items = weekEntries.map { entry in
                var row = item(entry.record, day: entry.day, today: today, strain: entry.strain, units: units, calendar: calendar, locale: locale)
                if let session = entry.treadmill {
                    row = Item(ref: row.ref, name: Treadmill.title(session.mode()), sub: row.sub, strain: nil, treadmill: session.id)
                }
                return row
            }
            if start < weekStart { earlier += items.count }
            weeks.append(Week(title: title(start, thisWeek: weekStart, calendar: calendar, locale: locale),
                              total: total(weekEntries.map(\.record), units: units, locale: locale), items: items))
        }

        let runs = days.flatMap { day in day.workouts.filter { $0.activity == WorkoutRecord.running }.map { (day.day, $0) } }
        let extraByDay = Dictionary(grouping: extra, by: \.day).mapValues { $0.map(\.record) }
        let end = now ?? today.adding(days: 1, calendar: calendar).start(calendar: calendar)
        let allRuns = RunJump.runs(inputs.filter { $0.day <= today })
        return WorkoutsModel(
            recent: entries.isEmpty ? nil
                : RecentWorkouts.make(inputs, extra: extraByDay, today: today, units: units, calendar: calendar, locale: locale),
            weeks: weeks,
            bests: bests(runs, today: today),
            paceTrend: paceTrend(inputs, today: today, history: history, profile: profile, weekday: weekday, calendar: calendar),
            effortRuns: runs.map { $0.1 }.filter { ($0.distance ?? 0) >= effortMetres },
            activity: ActivityWeek.make(history: inputs, liftDays: liftDays, today: today, weekday: weekday, calendar: calendar),
            longestRun: RunJump.longest(allRuns, before: end),
            recentRuns: allRuns.filter { $0.record.start >= end.addingTimeInterval(-Double(RunJump.days) * 86_400) && $0.record.start < end }
                .sorted { $0.record.start < $1.record.start }
                .compactMap { run in run.record.distance.map { Bests.Run(metres: $0, day: run.day) } },
            intensity: Strain.anchors(today, history: history, profile: profile).value.flatMap {
                RunIntensity.make(inputs, anchors: $0, today: today, weekday: weekday, calendar: calendar)
            },
            load: StrainWeeks.make(today: today, calendar: calendar) { Strain.compute($0, history: history, profile: profile).value?.strain }
        )
    }

    /// Finished treadmill sessions up to today that no Health workout of their day covers for half
    /// their time, as workout records (walk, run or stair climbing).
    static func treadmillRecords(_ sessions: [TreadmillSession], inputs: [DailyInputs], today: Day,
                                 calendar: Calendar) -> [(day: Day, record: WorkoutRecord, session: TreadmillSession)] {
        let health = Dictionary(inputs.map { ($0.day, $0.workouts) }, uniquingKeysWith: { first, _ in first })
        return sessions.compactMap { session in
            guard let end = session.endedAt else { return nil }
            let day = Day(session.startedAt, calendar: calendar)
            guard day <= today,
                  !(health[day] ?? []).contains(where: { TodayDone.overlapsMostly(session.startedAt, end, $0) }) else { return nil }
            let metres = Treadmill.metres(session, now: end)
            let record = WorkoutRecord(activity: Treadmill.activity(session.mode(now: end)), start: session.startedAt, end: end,
                                       activeEnergy: nil, fromWatch: false, distance: metres > 0 ? metres : nil)
            return (day, record, session)
        }
    }

    static func item(_ record: WorkoutRecord, day: Day, today: Day, strain: Double?, units: Units, calendar: Calendar,
                     locale: Locale) -> Item {
        let time = Format.clock(record.start, calendar: calendar)
        let when: String
        if day == today {
            when = "Today, \(time)"
        } else if day > today.adding(days: -RecentWorkouts.dayCount, calendar: calendar) {
            when = "\(Format.weekday(day, calendar: calendar, locale: locale)), \(time)"
        } else {
            when = Format.shortDate(day, calendar: calendar, locale: locale)
        }
        var parts = [when]
        if let metres = record.distance, metres > 0 {
            parts.append("\(units.distanceText(metres, digits: 2, locale: locale)) \(units.distanceName)")
        }
        parts.append(Format.duration(record.end.timeIntervalSince(record.start)))
        return Item(ref: WorkoutRef(day: day, record: record), name: Format.activity(record.activity),
                    sub: parts.joined(separator: " · "), strain: strain)
    }

    /// "This week", "Last week", or "Nov 16 to Nov 22".
    static func title(_ start: Day, thisWeek: Day, calendar: Calendar, locale: Locale) -> String {
        if start >= thisWeek { return "This week" }
        if start == thisWeek.adding(days: -7, calendar: calendar) { return "Last week" }
        let end = start.adding(days: 6, calendar: calendar)
        return "\(Format.shortDate(start, calendar: calendar, locale: locale)) to \(Format.shortDate(end, calendar: calendar, locale: locale))"
    }

    static func total(_ records: [WorkoutRecord], units: Units, locale: Locale) -> String {
        let count = records.count == 1 ? "1 workout" : "\(records.count) workouts"
        return ([count] + amounts(records, units: units, locale: locale)).joined(separator: " · ")
    }

    /// Time, and distance when any was covered: "3h 19m", "12.6 km".
    static func amounts(_ records: [WorkoutRecord], units: Units, locale: Locale) -> [String] {
        let metres = records.compactMap(\.distance).reduce(0, +)
        let time = Format.duration(seconds(records))
        return metres > 0 ? [time, "\(units.distanceText(metres, digits: 1, locale: locale)) \(units.distanceName)"] : [time]
    }

    static func seconds(_ records: [WorkoutRecord]) -> Double {
        records.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) }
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
