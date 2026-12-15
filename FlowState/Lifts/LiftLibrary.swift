import Foundation

/// Every exercise in the lift log, once per setup (name, load type, unit and setup, as
/// `LiftExercise.isComparable` decides), with its finished sessions; grouped by the first main
/// muscle the `MuscleBook` gives it. An exercise counts once a finished session has a straight
/// set of it. Pure.
struct LiftLibrary: Equatable {
    /// A set and the day it was lifted.
    struct Best: Equatable {
        let set: LiftSet
        let date: Date
    }

    struct Entry: Equatable, Identifiable {
        /// The newest logged instance; its name and setup name the entry.
        let exercise: LiftExercise
        /// Newest first.
        let sessions: [LiftProgress.Session]
        let muscle: Muscle?

        var id: String { Self.id(exercise) }
        var identity: LiftMerge.Identity { LiftMerge.Identity(exercise) }
        var trend: LiftProgress.Trend { LiftProgress.trend(sessions) }
        var lastDone: Date? { sessions.first?.date }

        /// The key of one setup: two exercises with the same key are one entry.
        static func id(_ exercise: LiftExercise) -> String {
            [LiftName.key(exercise.name), exercise.loadMode.rawValue, exercise.unit.rawValue,
             LiftName.key(exercise.equipmentNote)].joined(separator: "|")
        }

        /// The heaviest straight set (more reps on a tie); nil when no set had a load.
        var heaviest: Best? {
            let best = straightSets.max { a, b in
                a.set.load != b.set.load ? a.set.load < b.set.load : a.set.reps < b.set.reps
            }
            return best.flatMap { $0.set.load > 0 ? $0 : nil }
        }

        /// The straight set with the most reps (heavier on a tie).
        var mostReps: Best? {
            straightSets.max { a, b in a.set.reps != b.set.reps ? a.set.reps < b.set.reps : a.set.load < b.set.load }
        }

        private var straightSets: [Best] {
            sessions.flatMap { session in session.exercise.working.map { Best(set: $0, date: session.date) } }
        }
    }

    struct Group: Equatable, Identifiable {
        /// Nil for exercises with no main muscle.
        let muscle: Muscle?
        let entries: [Entry]

        var id: String { muscle?.rawValue ?? "other" }
    }

    let groups: [Group]

    var entries: [Entry] { groups.flatMap(\.entries) }

    init(finished: [LiftWorkout], splits: [LiftSplit]) {
        let book = MuscleBook(splits: splits, finished: finished)
        let done = finished.filter { !$0.isActive }.sorted { $0.startedAt > $1.startedAt }
        var seen = Set<String>()
        var entries: [Entry] = []
        for exercise in done.flatMap(\.exercises) where !exercise.working.isEmpty {
            guard seen.insert(Entry.id(exercise)).inserted else { continue }
            entries.append(Entry(exercise: exercise, sessions: LiftProgress.history(of: exercise, in: done),
                                 muscle: book.work(exercise.name)?.main.first))
        }
        groups = Self.grouped(entries)
    }

    func entry(_ id: String) -> Entry? {
        entries.first { $0.id == id }
    }

    /// The groups with only entries whose name contains `text` (any case); all for blank text.
    func filtered(_ text: String) -> [Group] {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return groups }
        return Self.grouped(entries.filter { $0.exercise.name.localizedCaseInsensitiveContains(wanted) })
    }

    /// The entries `entry` can merge into: other setups loaded the same way in the same unit
    /// (`LiftMerge.check`), by name.
    func mergeTargets(for entry: Entry) -> [Entry] {
        entries.filter { $0.id != entry.id && (try? LiftMerge.check(entry.identity, into: $0.identity)) != nil }
            .sorted { $0.exercise.name.localizedStandardCompare($1.exercise.name) == .orderedAscending }
    }

    /// Muscles in their usual order, then the rest; the most-done exercise first in each.
    private static func grouped(_ entries: [Entry]) -> [Group] {
        let muscles: [Muscle?] = Muscle.allCases.map { $0 } + [nil]
        return muscles.compactMap { muscle in
            let members = entries.filter { $0.muscle == muscle }.sorted { a, b in
                a.sessions.count != b.sessions.count ? a.sessions.count > b.sessions.count
                    : a.exercise.name.localizedStandardCompare(b.exercise.name) == .orderedAscending
            }
            return members.isEmpty ? nil : Group(muscle: muscle, entries: members)
        }
    }
}
