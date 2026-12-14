import Foundation

/// Exercises done before that work the two muscles with the fewest sets a week over 12 weeks
/// (`MuscleSpan.fewest`), offered first when adding an exercise. A quicker way to add one, never a
/// target: nothing shows before the 12-week view exists.
struct FewestPicks: Equatable {
    static let limit = 4

    struct Pick: Equatable, Identifiable {
        let exercise: LiftSplit.Exercise
        /// Which of the fewest it works, main ones first.
        let muscles: [Muscle]
        var id: UUID { exercise.id }
    }

    /// The fewest, fewest first.
    let muscles: [Muscle]
    let picks: [Pick]

    /// Up to `limit` of `doneBefore` (newest first) working a fewest muscle, those working one as a
    /// main muscle first, leaving out the names in `excluding`; nil when there is nothing to offer.
    static func compute(span: MuscleSpan?, doneBefore: [LiftSplit.Exercise], book: MuscleBook,
                        excluding: [String] = []) -> FewestPicks? {
        guard let fewest = span?.fewest, !fewest.isEmpty else { return nil }
        let skip = Set(excluding.map(LiftName.key))
        var seen = Set<String>()
        var main: [Pick] = []
        var helping: [Pick] = []
        for exercise in doneBefore {
            let key = LiftName.key(exercise.name)
            guard !skip.contains(key), !seen.contains(key),
                  let work = exercise.muscles ?? book.work(exercise.name) else { continue }
            let mains = fewest.filter { work.main.contains($0) }
            let helps = fewest.filter { work.helping.contains($0) }
            guard !mains.isEmpty || !helps.isEmpty else { continue }
            seen.insert(key)
            let pick = Pick(exercise: exercise, muscles: mains + helps)
            if mains.isEmpty { helping.append(pick) } else { main.append(pick) }
        }
        let picks = Array((main + helping).prefix(limit))
        return picks.isEmpty ? nil : FewestPicks(muscles: fewest, picks: picks)
    }

}
