import Foundation
import SwiftData

/// The lift log's operations: the one active workout, finished history, splits and exercise notes. Workout
/// edits themselves are `LiftWorkout`'s mutating methods; this saves the result. A session reaches
/// Apple Health only as a strength workout, when the finish summary's switch is on.
@MainActor
struct LiftLog {
    enum Failure: Error, Equatable {
        case workoutAlreadyActive
        case emptySplitName
        case splitNameTooLong
        case duplicateSplitName
        case tooManyExercises
    }

    let context: ModelContext

    private var workouts: RecordStore<LiftWorkout> { RecordStore(context: context) }
    private var splitsStore: RecordStore<LiftSplit> { RecordStore(context: context) }
    private var notesStore: RecordStore<ExerciseNote> { RecordStore(context: context) }

    // MARK: Workouts

    /// The workout in progress, if any; there is at most one.
    func active() throws -> LiftWorkout? {
        try workouts.all().last { $0.isActive }
    }

    /// Finished workouts, newest first.
    func finished() throws -> [LiftWorkout] {
        try workouts.all().filter { !$0.isActive }.reversed()
    }

    @discardableResult
    func start(split: LiftSplit? = nil, minutes: Int? = nil, at date: Date = .now) throws -> LiftWorkout {
        guard try active() == nil else { throw Failure.workoutAlreadyActive }
        let history = try finished()
        let workout = split.map {
            let timing = RoutineTiming($0, finished: history, now: date)
            return LiftWorkout(split: $0, startedAt: date, minutes: minutes, timing: timing)
        } ?? LiftWorkout(startedAt: date)
        try workouts.save(workout)
        return workout
    }

    func save(_ workout: LiftWorkout) throws {
        try workouts.save(workout)
    }

    /// Finishes the workout; one with no sets is deleted rather than kept empty.
    func finish(_ workout: LiftWorkout, at date: Date = .now) throws {
        var workout = workout
        try workout.finish(at: date)
        if workout.isEmpty {
            try workouts.delete(workout.id)
        } else {
            try workouts.save(workout)
        }
    }

    func delete(_ id: UUID) throws {
        try workouts.delete(id)
    }

    /// The last finished session of a comparable exercise, every set of it.
    func lastPerformance(of exercise: LiftExercise, excluding workoutID: UUID? = nil) throws -> LiftProgress.Session? {
        LiftProgress.history(of: exercise, in: try finished(), excluding: workoutID).first
    }

    // MARK: Splits

    func splits() throws -> [LiftSplit] {
        try splitsStore.all()
    }

    /// Saves a split and brings the active workout in step with it if it came from this split.
    func save(_ split: LiftSplit) throws {
        var split = split
        Superset.tidy(&split.exercises)
        guard !split.name.isEmpty else { throw Failure.emptySplitName }
        guard split.name.count <= LiftSplit.maxNameLength else { throw Failure.splitNameTooLong }
        guard split.exercises.count <= LiftSplit.maxExercises else { throw Failure.tooManyExercises }
        guard !split.exercises.contains(where: \.name.isEmpty) else { throw LiftWorkout.Failure.emptyName }
        let others = try splitsStore.all().filter { $0.id != split.id }
        guard !others.contains(where: { LiftName.key($0.name) == LiftName.key(split.name) }) else { throw Failure.duplicateSplitName }
        try splitsStore.save(split)
        if var workout = try active(), workout.splitID == split.id {
            workout.sync(with: split)
            try workouts.save(workout)
        }
    }

    func deleteSplit(_ id: UUID) throws {
        try splitsStore.delete(id)
    }

    /// Saves a starter's workouts after the existing ones in the rotation; returns them.
    @discardableResult
    func addStarter(_ starter: StarterSplit, unit: LoadUnit, now: Date = .now) throws -> [LiftSplit] {
        let added = starter.splits(after: try splits(), unit: unit, now: now)
        for split in added { try save(split) }
        return added
    }

    /// Merges every instance of `source` into `target` across sessions and splits, and joins
    /// their notes. Returns what changed.
    @discardableResult
    func merge(_ source: LiftMerge.Identity, into target: LiftMerge.Identity) throws -> LiftMerge.Changes {
        let changes = try LiftMerge.merge(source, into: target, workouts: try workouts.all(), splits: try splits())
        for workout in changes.workouts { try workouts.save(workout) }
        for split in changes.splits { try splitsStore.save(split) }
        let notes = try notes()
        let sourceKey = LiftName.key(source.name), targetKey = LiftName.key(target.name)
        if sourceKey != targetKey, let sourceNote = notes[sourceKey] {
            try setNote(LiftMerge.note(source: sourceNote, target: notes[targetKey]), for: target.name)
            try setNote("", for: source.name)
        }
        return changes
    }

    // MARK: Notes

    /// Each exercise's note, by `LiftName.key` of its name.
    func notes() throws -> [String: String] {
        Dictionary(try notesStore.all().map { (LiftName.key($0.name), $0.text) }, uniquingKeysWith: { _, newest in newest })
    }

    /// Writes the note for the exercise named `name`; empty text deletes it.
    func setNote(_ text: String, for name: String, now: Date = .now) throws {
        let key = LiftName.key(name)
        let existing = try notesStore.all().filter { LiftName.key($0.name) == key }
        let note = ExerciseNote(id: existing.first?.id ?? UUID(), name: name, text: text, updatedAt: now)
        for extra in existing.dropFirst() { try notesStore.delete(extra.id) }
        if note.text.isEmpty {
            if let first = existing.first { try notesStore.delete(first.id) }
        } else {
            guard !note.name.isEmpty else { throw LiftWorkout.Failure.emptyName }
            try notesStore.save(note)
        }
    }
}

extension LiftLog.Failure: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .workoutAlreadyActive: "A session is already in progress."
        case .emptySplitName: "The workout needs a name."
        case .splitNameTooLong: "Workout names are at most \(LiftSplit.maxNameLength) characters."
        case .duplicateSplitName: "Another workout in the split has that name."
        case .tooManyExercises: "A workout holds at most \(LiftSplit.maxExercises) exercises."
        }
    }
}
