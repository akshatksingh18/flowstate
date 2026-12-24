import Foundation

/// Is an exercise getting stronger? Answered only from earlier sessions of the same exercise,
/// load meaning, setup and unit (`LiftExercise.isComparable`).
///
/// The per-set measure is an estimated one-rep load on this setup (Epley: load × (1 + reps/30)).
/// It puts a heavier set and a longer set on one scale and is only compared with itself: plates
/// per side exclude the bar and added weight excludes bodyweight, so only `StrengthTrend`, which
/// adds the bar, calls it a one-rep max. Above 10 reps the estimate is weak, so those sets compare
/// reps at load; bodyweight-only sets compare reps. Warm-ups never count.
enum LiftProgress {
    /// One-rep estimates degrade above about 10 reps (Reynolds et al. 2006; Mayhew et al. 2008).
    static let maxEstimatedReps = 10

    /// The estimated one-rep load, or nil with no load, too many reps to estimate, or a timed set.
    static func setScore(_ set: LiftSet, mode: LoadMode = .total) -> Double? {
        guard mode != .timed, (1...maxEstimatedReps).contains(set.reps), set.load > 0 else { return nil }
        return set.load * (1 + Double(set.reps) / 30)
    }

    /// The best set, whatever order the sets were logged in: the highest estimate among sets the
    /// estimate covers (a tie goes to the heavier); a set beyond the estimate's range wins only
    /// with at least as much load and as many reps; with no scorable set, the most reps at the
    /// heaviest load. Nil for no sets.
    static func bestSet(_ sets: [LiftSet], mode: LoadMode = .total) -> LiftSet? {
        func heavier(_ a: LiftSet, _ b: LiftSet) -> Bool { a.load > b.load || (a.load == b.load && a.reps > b.reps) }
        var scored: (set: LiftSet, score: Double)?
        var unscored: LiftSet?
        for set in sets {
            if let score = setScore(set, mode: mode) {
                if let best = scored, score < best.score || (score == best.score && !heavier(set, best.set)) { continue }
                scored = (set, score)
            } else if unscored.map({ heavier(set, $0) }) ?? true {
                unscored = set
            }
        }
        guard let scored else { return unscored }
        if let unscored, unscored.load >= scored.set.load, unscored.reps >= scored.set.reps { return unscored }
        return scored.set
    }

    /// One earlier session of an exercise.
    struct Session: Equatable {
        let date: Date
        let exercise: LiftExercise
        let best: LiftSet
        let score: Double?
        let totalReps: Int
    }

    /// Comparable finished sessions of `exercise`, newest first.
    static func history(of exercise: LiftExercise, in workouts: [LiftWorkout], excluding workoutID: UUID? = nil) -> [Session] {
        workouts.filter { !$0.isActive && $0.id != workoutID }.flatMap { workout in
            workout.exercises.compactMap { past -> Session? in
                guard past.isComparable(with: exercise), let best = bestSet(past.working, mode: past.loadMode) else { return nil }
                return Session(date: workout.startedAt, exercise: past, best: best, score: setScore(best, mode: past.loadMode),
                               totalReps: past.working.reduce(0) { $0 + $1.reps })
            }
        }
        .sorted { $0.date > $1.date }
    }

    enum Trend: Equatable {
        /// Fewer than two sessions.
        case tooFew
        /// The earlier best sets were at other loads and cannot be compared by reps.
        case incomparable
        /// No new best in the last three sessions.
        case stalled
        /// `change` is percent with the estimate, reps without; `sessions` spans `from`...`to`.
        case up(change: Double, byEstimate: Bool, sessions: Int, from: Date, to: Date)
        case down(change: Double, byEstimate: Bool, sessions: Int, from: Date, to: Date)
        case level(sessions: Int, from: Date, to: Date)
    }

    /// The trend over the last `window` comparable sessions (newest first). With the estimate
    /// it is the percent change in best-set score; without it, reps at the newest session's load.
    /// A change under 1 % is level.
    static func trend(_ history: [Session], window: Int = 6) -> Trend {
        guard history.count >= 2 else { return .tooFew }
        let recent = Array(history.prefix(window))
        let byEstimate = recent.allSatisfy { $0.score != nil }
        let newestLoad = recent[0].best.load
        let compared = byEstimate ? recent : recent.filter { $0.best.load == newestLoad }
        guard compared.count >= 2, let newest = compared.first, let oldest = compared.last else { return .incomparable }

        func measure(_ session: Session) -> Double { byEstimate ? session.score ?? 0 : Double(session.best.reps) }

        let earlier = history.dropFirst(3).filter { byEstimate ? $0.score != nil : $0.score == nil && $0.best.load == newestLoad }
        let lastThree = compared.prefix(3)
        if lastThree.count == 3, let bestEarlier = earlier.map(measure).max(), let bestRecent = lastThree.map(measure).max(),
           bestRecent <= bestEarlier {
            return .stalled
        }

        let change = measure(newest) - measure(oldest)
        let relative = measure(oldest) == 0 ? 0 : change / measure(oldest) * 100
        let amount = byEstimate ? relative : change
        if relative >= 1 {
            return .up(change: amount, byEstimate: byEstimate, sessions: compared.count, from: oldest.date, to: newest.date)
        }
        if relative <= -1 {
            return .down(change: -amount, byEstimate: byEstimate, sessions: compared.count, from: oldest.date, to: newest.date)
        }
        return .level(sessions: compared.count, from: oldest.date, to: newest.date)
    }

    enum Verdict: Equatable {
        case better, same, worse, incomparable
    }

    /// The one set comparator, for the live workout and Progress. Both sets estimable: the
    /// estimate decides (within 0.5 is the same). Otherwise reps at the same load. Otherwise
    /// only an unambiguous step counts; heavier-for-fewer or lighter-for-more is incomparable.
    static func compare(_ now: LiftSet, with last: LiftSet, mode: LoadMode = .total) -> Verdict {
        if now.load == last.load && now.reps == last.reps { return .same }
        if let a = setScore(now, mode: mode), let b = setScore(last, mode: mode) {
            if abs(a - b) < 0.5 { return .same }
            return a > b ? .better : .worse
        }
        if now.load == last.load { return now.reps > last.reps ? .better : .worse }
        if now.load >= last.load && now.reps >= last.reps { return .better }
        if now.load <= last.load && now.reps <= last.reps { return .worse }
        return .incomparable
    }

    /// Set-by-set against last time, over the sets both have.
    struct VersusLast: Equatable {
        let compared: Int
        let better: Int
        let worse: Int
        let incomparable: Int
        /// Reps today minus reps last time, over the compared sets.
        let repChange: Int
        /// Sets today beyond last time's count.
        let extraSets: Int

        var verdict: Verdict {
            if incomparable == compared { return .incomparable }
            if better > 0 && worse == 0 { return .better }
            if worse > 0 && better == 0 { return .worse }
            return .same
        }
    }

    /// Nil before today's first set or when last time had none.
    static func versusLast(_ today: LiftExercise, _ last: LiftExercise) -> VersusLast? {
        let now = today.working
        let then = last.working
        let count = min(now.count, then.count)
        guard count > 0 else { return nil }
        let verdicts = (0..<count).map { compare(now[$0], with: then[$0], mode: today.loadMode) }
        let reps = { (sets: [LiftSet]) in sets.prefix(count).reduce(0) { $0 + $1.reps } }
        return VersusLast(
            compared: count,
            better: verdicts.filter { $0 == .better }.count,
            worse: verdicts.filter { $0 == .worse }.count,
            incomparable: verdicts.filter { $0 == .incomparable }.count,
            repChange: reps(now) - reps(then),
            extraSets: max(0, now.count - then.count)
        )
    }

    /// The same-position set from last time that the next set has to beat, if there is one.
    static func nextToBeat(_ today: LiftExercise, _ last: LiftExercise) -> LiftSet? {
        let sets = last.working
        let next = today.working.count
        return sets.indices.contains(next) ? sets[next] : nil
    }

    /// The heaviest set ever at each rep count on this setup, fewest reps first.
    static func repRecords(_ history: [Session]) -> [(reps: Int, load: Double, date: Date)] {
        var best: [Int: (load: Double, date: Date)] = [:]
        for session in history {
            for set in session.exercise.working where set.load > (best[set.reps]?.load ?? -1) {
                best[set.reps] = (set.load, session.date)
            }
        }
        return best.map { (reps: $0.key, load: $0.value.load, date: $0.value.date) }.sorted { $0.reps < $1.reps }
    }

    /// A record set in `workout`: more reps at a load already lifted, or more load at a rep count
    /// already done, against earlier finished workouts. Nothing comparable means no record.
    struct Record: Equatable {
        enum Kind: Equatable { case moreReps, moreLoad }
        let exerciseID: UUID
        let kind: Kind
        let set: LiftSet
    }

    static func records(in workout: LiftWorkout, earlier workouts: [LiftWorkout]) -> [Record] {
        let past = workouts.filter { $0.id != workout.id && !$0.isActive && $0.startedAt < workout.startedAt }
        return workout.exercises.flatMap { exercise -> [Record] in
            let pastSets = past.flatMap(\.exercises).filter { $0.isComparable(with: exercise) }.flatMap(\.working)
            guard !pastSets.isEmpty else { return [] }
            var moreReps: LiftSet?
            var moreLoad: LiftSet?
            for set in exercise.working {
                if let most = pastSets.filter({ $0.load == set.load }).map(\.reps).max(), set.reps > most,
                   set.reps > (moreReps?.reps ?? 0) {
                    moreReps = set
                }
                // The same rep count only: a heavier set for fewer reps is different, not better.
                if let heaviest = pastSets.filter({ $0.reps == set.reps }).map(\.load).max(), set.load > heaviest,
                   set.load > (moreLoad?.load ?? -1) {
                    moreLoad = set
                }
            }
            var found: [Record] = []
            if let moreReps { found.append(Record(exerciseID: exercise.id, kind: .moreReps, set: moreReps)) }
            if let moreLoad, moreLoad != moreReps { found.append(Record(exerciseID: exercise.id, kind: .moreLoad, set: moreLoad)) }
            return found
        }
    }
}
