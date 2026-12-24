import Foundation

/// How each exercise's estimated one-rep load moved over eight weeks, on one setup: the line
/// through every session's best estimate, so one good or bad day moves it little. Pure.
struct StrengthTrend: Equatable, Identifiable {
    static let days = 56
    static let sessionsNeeded = 4
    static let spanNeeded = 21.0
    /// Percent. A change this small is within what one-rep tests vary by themselves
    /// (about 4 % between tests; Grgic et al. 2020), halved for a line over several sessions.
    static let noise = 2.0
    /// The most exercises listed.
    static let listed = 5
    /// The newest sessions the current estimate is the best of.
    private static let newest = 3

    let exercise: LiftExercise
    let sessions: Int
    /// Percent over the sessions' span.
    let change: Double
    /// The estimated one-rep max; nil when the number logged isn't the whole load.
    let oneRepMax: Double?
    /// The best set of the newest sessions.
    let best: LiftSet

    var id: UUID { exercise.id }
    var isClear: Bool { abs(change) >= Self.noise }

    /// Everything lifted in a set of this exercise, or nil when the number is a part of it.
    static func wholeLoad(_ load: Double, _ exercise: LiftExercise) -> Double? {
        switch exercise.loadMode {
        case .platesPerSide: load * 2 + LiftPlates.bar(exercise.unit)
        case .total: load
        case .perHand, .stack, .weightLoaded, .addedWeight, .timed: nil
        }
    }

    /// The exercises done often enough lately, the most done first.
    static func compute(_ finished: [LiftWorkout], now: Date) -> [StrengthTrend] {
        Array(all(finished, now: now).sorted { $0.sessions > $1.sessions }.prefix(listed))
    }

    static func all(_ finished: [LiftWorkout], now: Date) -> [StrengthTrend] {
        let since = now.addingTimeInterval(-Double(days) * 86_400)
        let recent = finished.filter { !$0.isActive && $0.startedAt >= since && $0.startedAt <= now }
            .sorted { $0.startedAt > $1.startedAt }
        var seen: [LiftExercise] = []
        var trends: [StrengthTrend] = []
        for exercise in recent.flatMap(\.exercises) {
            // Added weight leaves the body out, so its percent would mean nothing; seconds estimate no max.
            guard exercise.loadMode != .addedWeight, exercise.loadMode != .timed, !seen.contains(where: { $0.isComparable(with: exercise) }) else { continue }
            seen.append(exercise)
            if let trend = trend(of: exercise, in: recent) { trends.append(trend) }
        }
        return trends
    }

    private struct Point {
        let date: Date
        let set: LiftSet
        let score: Double
    }

    private static func trend(of exercise: LiftExercise, in workouts: [LiftWorkout]) -> StrengthTrend? {
        let points = LiftProgress.history(of: exercise, in: workouts).compactMap { session -> Point? in
            let scored = session.exercise.working.compactMap { set -> Point? in
                var whole = set
                whole.load = wholeLoad(set.load, exercise) ?? set.load
                guard let score = LiftProgress.setScore(whole) else { return nil }
                return Point(date: session.date, set: set, score: score)
            }
            return scored.max { $0.score < $1.score }
        }
        guard points.count >= sessionsNeeded, let last = points.first, let first = points.last,
              let best = points.prefix(newest).max(by: { $0.score < $1.score }) else { return nil }
        let span = last.date.timeIntervalSince(first.date) / 86_400
        guard span >= spanNeeded else { return nil }
        let xs = points.map { $0.date.timeIntervalSince(first.date) / 86_400 }
        let ys = points.map(\.score)
        guard let line = Statistics.line(xs, ys) else { return nil }
        let meanX = xs.reduce(0, +) / Double(xs.count)
        let meanY = ys.reduce(0, +) / Double(ys.count)
        let start = meanY - line.slope * meanX
        guard start > 0 else { return nil }
        return StrengthTrend(exercise: exercise, sessions: points.count, change: line.slope * span / start * 100,
                             oneRepMax: wholeLoad(0, exercise) == nil ? nil : best.score, best: best.set)
    }
}
