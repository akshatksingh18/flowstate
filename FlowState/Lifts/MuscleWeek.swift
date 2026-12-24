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

    /// How far this week's sets fill a muscle, 0 to 1: against its usual week, or the most worked
    /// muscle while there is no usual.
    func level(_ muscle: Muscle) -> Double {
        guard let row = rows.first(where: { $0.muscle == muscle }), row.sets > 0 else { return 0 }
        let full = row.usual.flatMap { $0 > 0 ? $0 : nil } ?? largest
        return min(1, row.sets / full)
    }

    static func compute(_ finished: [LiftWorkout], book: MuscleBook, now: Date, weekday: Int, calendar: Calendar) -> MuscleWeek {
        let start = Day(now, calendar: calendar).weekStart(weekday: weekday, calendar: calendar).start(calendar: calendar)
        let done = finished.filter { !$0.isActive && $0.startedAt <= now }
        let current = done.filter { $0.startedAt >= start }
        let sets = totals(current, book)

        let past = (1...weeks).map { back -> [LiftWorkout] in
            let from = calendar.date(byAdding: .day, value: -7 * back, to: start) ?? start
            let to = calendar.date(byAdding: .day, value: -7 * (back - 1), to: start) ?? start
            return done.filter { $0.startedAt >= from && $0.startedAt < to }
        }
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

    private static func totals(_ workouts: [LiftWorkout], _ book: MuscleBook) -> [Muscle: Double] {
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
