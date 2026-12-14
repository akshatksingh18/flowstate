import Foundation

/// Working sets per muscle this week, beside a usual week. Pure.
struct MuscleWeek: Equatable {
    /// The full weeks a usual week is taken from.
    static let weeks = 8
    /// Fewer weeks with a session than this have no usual.
    static let weeksNeeded = 2

    struct Row: Equatable, Identifiable {
        let muscle: Muscle
        let sets: Double
        /// The average over the weeks lifted, to the half set; nil with too few of them.
        let usual: Double?

        var id: Muscle { muscle }
    }

    /// The muscles worked this week or in a usual one, in `Muscle`'s order.
    let rows: [Row]
    /// This week's exercises whose muscles aren't known, so their sets aren't counted.
    let unknown: [String]

    /// Muscles a usual week works and this one hasn't yet.
    var missing: [Muscle] { rows.filter { $0.sets == 0 }.map(\.muscle) }
    /// What a full bar stands for.
    var largest: Double { rows.map { max($0.sets, $0.usual ?? 0) }.max() ?? 0 }

    static func compute(_ finished: [LiftWorkout], book: MuscleBook, now: Date, weekday: Int, calendar: Calendar) -> MuscleWeek {
        let start = Day(now, calendar: calendar).weekStart(weekday: weekday, calendar: calendar).start(calendar: calendar)
        let done = finished.filter { !$0.isActive && $0.startedAt <= now }
        let current = done.filter { $0.startedAt >= start }
        let sets = totals(current, book)

        let past = weeksBefore(start, done, weeks: weeks, calendar: calendar)
        let lifted = past.filter { !$0.isEmpty }.map { totals($0, book) }
        var rows: [Row] = []
        for muscle in Muscle.allCases {
            let here = sets[muscle] ?? 0
            var usual: Double?
            if lifted.count >= weeksNeeded {
                let sum = lifted.reduce(0) { $0 + ($1[muscle] ?? 0) }
                usual = (sum / Double(lifted.count) * 2).rounded() / 2
            }
            if here > 0 || (usual ?? 0) > 0 { rows.append(Row(muscle: muscle, sets: here, usual: usual)) }
        }
        return MuscleWeek(rows: rows, unknown: unknown(current, book))
    }

    /// The `weeks` full weeks before `start`, newest first, each its sessions.
    static func weeksBefore(_ start: Date, _ done: [LiftWorkout], weeks: Int, calendar: Calendar) -> [[LiftWorkout]] {
        (1...weeks).map { back -> [LiftWorkout] in
            let from = calendar.date(byAdding: .day, value: -7 * back, to: start) ?? start
            let to = calendar.date(byAdding: .day, value: -7 * (back - 1), to: start) ?? start
            return done.filter { $0.startedAt >= from && $0.startedAt < to }
        }
    }

    /// Sets per muscle in `workouts`: a main muscle counts a set, a helper half.
    static func totals(_ workouts: [LiftWorkout], _ book: MuscleBook) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for exercise in workouts.flatMap(\.exercises) {
            guard let work = book.work(exercise.name) else { continue }
            for muscle in Muscle.allCases {
                let share = work.share(muscle)
                if share > 0 { result[muscle, default: 0] += share * Double(exercise.counted.count) }
            }
        }
        return result
    }

    private static func unknown(_ workouts: [LiftWorkout], _ book: MuscleBook) -> [String] {
        var names: [String] = []
        for exercise in workouts.flatMap(\.exercises) where !exercise.counted.isEmpty && book.work(exercise.name) == nil {
            if !names.contains(where: { LiftName.key($0) == LiftName.key(exercise.name) }) { names.append(exercise.name) }
        }
        return names
    }
}

/// Each muscle's mean weekly sets over the lifted weeks of the last 12 full weeks, most first, once
/// 4 of them had a session. No target is set: gains rose with weekly sets, by less with each one,
/// in 67 studies (Sports Medicine 2025, doi:10.1007/s40279-025-02344-w). Pure.
struct MuscleSpan: Equatable {
    static let weeks = 12
    static let weeksNeeded = 4

    /// Rows with no usual; `sets` is the weekly mean, to the half set.
    let rows: [MuscleWeek.Row]
    /// The weeks with a session among the last 12.
    let weeksLifted: Int

    /// The two muscles with the fewest sets, fewest first, when more than two were trained.
    var fewest: [Muscle] { rows.count > 2 ? rows.suffix(2).reversed().map(\.muscle) : [] }
    var largest: Double { rows.map(\.sets).max() ?? 0 }

    static func compute(_ finished: [LiftWorkout], book: MuscleBook, now: Date, weekday: Int, calendar: Calendar) -> MuscleSpan? {
        let start = Day(now, calendar: calendar).weekStart(weekday: weekday, calendar: calendar).start(calendar: calendar)
        let done = finished.filter { !$0.isActive && $0.startedAt < start }
        let lifted = MuscleWeek.weeksBefore(start, done, weeks: weeks, calendar: calendar).filter { !$0.isEmpty }
        guard lifted.count >= weeksNeeded else { return nil }
        let weekly = lifted.map { MuscleWeek.totals($0, book) }
        let rows = Muscle.allCases.compactMap { muscle -> MuscleWeek.Row? in
            let sum = weekly.reduce(0) { $0 + ($1[muscle] ?? 0) }
            let mean = (sum / Double(lifted.count) * 2).rounded() / 2
            return mean > 0 ? MuscleWeek.Row(muscle: muscle, sets: mean, usual: nil) : nil
        }
        let order = Dictionary(uniqueKeysWithValues: Muscle.allCases.enumerated().map { ($0.element, $0.offset) })
        let sorted = rows.sorted { $0.sets != $1.sets ? $0.sets > $1.sets : (order[$0.muscle] ?? 0) < (order[$1.muscle] ?? 0) }
        return MuscleSpan(rows: sorted, weeksLifted: lifted.count)
    }
}
