import Foundation

/// A lift session's calories from the log: corrected METs (multiples of the resting rate) over its
/// lifting minutes, more as more sets work big muscles, plus 10% afterburn. A gap of over 5 minutes
/// between sets counts as awake time. No method measures lifting well, so it is a range of ±40% on
/// what it adds above rest, and heart rate stays out. Rules and sources: scores.md.
struct LiftEnergy: Equatable {
    /// Compendium 02054, several exercises at 8 to 15 reps.
    static let baseMET = 3.5
    /// Added in proportion to the share of sets for big muscles, up to 5.0 (02052, squats and deadlifts).
    static let bigMuscleMET = 1.5
    /// Compendium 02055, circuits: most sets under a minute apart.
    static let denseMET = 5.8
    static let denseRest: TimeInterval = 60
    static let longGap: TimeInterval = 5 * 60
    static let afterburn = 0.10
    static let spread = 0.40
    static let bigMuscles: [Muscle] = [.quads, .glutes, .hamstrings, .back]

    let interval: DateInterval
    /// Minutes in long gaps, counted as awake time.
    let gapMinutes: Double
    let longGaps: Int
    /// The share of counted sets whose main muscles include a big one.
    let bigShare: Double
    /// The big muscles worked, in `bigMuscles` order.
    let big: [Muscle]
    let dense: Bool
    let met: Double
    let kilocalories: Double
    let low: Double
    let high: Double

    var minutes: Double { interval.duration / 60 }
    var liftingMinutes: Double { minutes - gapMinutes }

    /// Nil for a session with no counted sets or no time.
    static func estimate(_ workout: LiftWorkout, book: MuscleBook, person: Energy.Person, now: Date = .now) -> LiftEnergy? {
        let end = workout.endedAt ?? now
        guard end > workout.startedAt else { return nil }
        let counted = workout.exercises.flatMap { exercise in
            exercise.counted.map { (set: $0, muscles: (exercise.muscles ?? book.work(exercise.name))?.main ?? []) }
        }
        guard !counted.isEmpty else { return nil }

        let bigSets = counted.filter { !Set($0.muscles).isDisjoint(with: bigMuscles) }
        let worked = Set(bigSets.flatMap(\.muscles))
        let times = workout.exercises.flatMap(\.sets).map(\.completedAt).filter { $0 >= workout.startedAt && $0 <= end }.sorted()
        let marks = [workout.startedAt] + times + [end]
        let gaps = zip(marks, marks.dropFirst()).map { $1.timeIntervalSince($0) }
        let long = gaps.filter { $0 > longGap }
        // The rests between sets, without the walk-in before the first and after the last.
        let rests = Array(gaps.dropFirst().dropLast())
        let dense = !rests.isEmpty && Double(rests.filter { $0 < denseRest }.count) > Double(rests.count) / 2

        let share = Double(bigSets.count) / Double(counted.count)
        let met = dense ? denseMET : baseMET + bigMuscleMET * share
        let gapMinutes = long.reduce(0, +) / 60
        let lifting = max(0, end.timeIntervalSince(workout.startedAt) / 60 - gapMinutes)
        let rest = person.perMinute * lifting
        let above = (met * person.perMinute * lifting - rest) * (1 + afterburn)
        let gapKilocalories = gapMinutes * person.perMinute * Energy.awakeFactor
        return LiftEnergy(
            interval: DateInterval(start: workout.startedAt, end: end), gapMinutes: gapMinutes, longGaps: long.count, bigShare: share,
            big: bigMuscles.filter(worked.contains), dense: dense, met: met,
            kilocalories: rest + above + gapKilocalories,
            low: rest + above * (1 - spread) + gapKilocalories, high: rest + above * (1 + spread) + gapKilocalories
        )
    }

    /// The session as the day counts it: the middle of the range.
    func session(id: UUID, title: String) -> Energy.Session {
        Energy.Session(kind: .lift, id: id, title: title, interval: interval, kilocalories: kilocalories, low: low, high: high)
    }
}
