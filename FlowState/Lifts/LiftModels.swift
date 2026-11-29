import Foundation

/// What a set's load number means. Loads are only ever compared within one mode.
enum LoadMode: String, Codable, CaseIterable {
    /// Plates on one side, bar excluded.
    case platesPerSide
    /// One dumbbell or kettlebell.
    case perHand
    /// The machine's pin setting.
    case stack
    /// Load on top of bodyweight; zero is a bodyweight set.
    case addedWeight
    /// Plates on a plate-loaded machine.
    case weightLoaded
    /// Everything lifted, bar included.
    case total
}

enum LoadUnit: String, Codable, CaseIterable {
    case lb, kg
}

struct LiftSet: Codable, Equatable, Identifiable {
    let id: UUID
    var reps: Int
    /// In the exercise's `loadMode` and `unit`, as entered.
    var load: Double
    /// When the set was logged, not a measured start or duration.
    var completedAt: Date

    init(id: UUID = UUID(), reps: Int, load: Double, completedAt: Date) {
        self.id = id
        self.reps = reps
        self.load = load
        self.completedAt = completedAt
    }
}

struct LiftExercise: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var loadMode: LoadMode
    var unit: LoadUnit
    /// The setup ("cable, rope"); part of what makes two sessions comparable.
    var equipmentNote: String
    var sets: [LiftSet]
    /// The split exercise this came from, if any.
    var splitExerciseID: UUID?

    init(id: UUID = UUID(), name: String, loadMode: LoadMode, unit: LoadUnit = .lb, equipmentNote: String = "",
         sets: [LiftSet] = [], splitExerciseID: UUID? = nil) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.loadMode = loadMode
        self.unit = unit
        self.equipmentNote = equipmentNote.trimmingCharacters(in: .whitespacesAndNewlines)
        self.sets = sets
        self.splitExerciseID = splitExerciseID
    }

    /// Sessions compare only with the same name, load meaning, setup and unit.
    func isComparable(with other: LiftExercise) -> Bool {
        LiftName.key(name) == LiftName.key(other.name) && loadMode == other.loadMode
            && LiftName.key(equipmentNote) == LiftName.key(other.equipmentNote) && unit == other.unit
    }
}

enum LiftName {
    static func key(_ name: String) -> String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
}

/// A named template of exercises (Push, Pull, Legs...).
struct LiftSplit: StoredValue {
    static let kind = "liftSplit"
    static let maxNameLength = 40
    static let maxExercises = 40

    struct Exercise: Codable, Equatable, Identifiable {
        let id: UUID
        var name: String
        var loadMode: LoadMode
        var unit: LoadUnit
        var equipmentNote: String

        init(id: UUID = UUID(), name: String, loadMode: LoadMode, unit: LoadUnit = .lb, equipmentNote: String = "") {
            self.id = id
            self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            self.loadMode = loadMode
            self.unit = unit
            self.equipmentNote = equipmentNote.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    let id: UUID
    var name: String
    var exercises: [Exercise]
    var createdAt: Date

    var date: Date { createdAt }

    init(id: UUID = UUID(), name: String, exercises: [Exercise], createdAt: Date = .now) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.exercises = exercises
        self.createdAt = createdAt
    }
}

/// One workout's set log. While `endedAt` is nil it is the active workout; editing a finished
/// one is limited to correcting or removing sets.
struct LiftWorkout: StoredValue {
    static let kind = "liftWorkout"
    /// How long a workout can sit with nothing logged before the app asks whether it is finished.
    static let inactivityLimit: TimeInterval = 3600

    enum Failure: Error, Equatable {
        case emptyName, invalidReps, invalidLoad, exerciseNotFound, setNotFound, finished
    }

    let id: UUID
    var startedAt: Date
    var endedAt: Date?
    var exercises: [LiftExercise]
    var notes: String
    var splitID: UUID?
    var splitName: String?
    /// Split exercises skipped for this workout only, so a split sync does not bring them back.
    var skipped: [UUID]

    var date: Date { startedAt }
    var isActive: Bool { endedAt == nil }
    var setCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    /// When the latest set was logged, or when the workout started.
    var lastActivity: Date {
        exercises.flatMap(\.sets).map(\.completedAt).reduce(startedAt, max)
    }

    init(id: UUID = UUID(), startedAt: Date, endedAt: Date? = nil, exercises: [LiftExercise] = [], notes: String = "",
         splitID: UUID? = nil, splitName: String? = nil, skipped: [UUID] = []) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.exercises = exercises
        self.notes = notes
        self.splitID = splitID
        self.splitName = splitName
        self.skipped = skipped
    }

    /// A new active workout from a split, with every exercise ready to log.
    init(split: LiftSplit, startedAt: Date) {
        self.init(startedAt: startedAt, splitID: split.id, splitName: split.name)
        sync(with: split)
    }

    // MARK: Active workout

    @discardableResult
    mutating func addExercise(_ name: String, loadMode: LoadMode, unit: LoadUnit = .lb, equipmentNote: String = "",
                              splitExerciseID: UUID? = nil) throws -> UUID {
        try requireActive()
        let exercise = LiftExercise(name: name, loadMode: loadMode, unit: unit, equipmentNote: equipmentNote, splitExerciseID: splitExerciseID)
        guard !exercise.name.isEmpty else { throw Failure.emptyName }
        exercises.append(exercise)
        return exercise.id
    }

    /// Logs a set. An exercise's first set moves it up to sit after those already done, so the
    /// third exercise done sits third.
    @discardableResult
    mutating func addSet(to exerciseID: UUID, reps: Int, load: Double, at date: Date) throws -> LiftSet {
        try requireActive()
        try Self.validate(reps: reps, load: load)
        var index = try indexOf(exerciseID)
        if exercises[index].sets.isEmpty {
            let done = exercises.filter { !$0.sets.isEmpty }.count
            let exercise = exercises.remove(at: index)
            index = min(done, exercises.count)
            exercises.insert(exercise, at: index)
        }
        let set = LiftSet(reps: reps, load: load, completedAt: date)
        exercises[index].sets.append(set)
        return set
    }

    mutating func removeExercise(_ exerciseID: UUID) throws {
        try requireActive()
        exercises.remove(at: try indexOf(exerciseID))
    }

    /// Takes an exercise off this workout only; a split sync will not bring it back.
    mutating func skip(_ exerciseID: UUID) throws {
        try requireActive()
        let exercise = exercises.remove(at: try indexOf(exerciseID))
        if let linked = exercise.splitExerciseID { skipped.append(linked) }
    }

    /// Reorders today's exercises only, as a list drag reports it.
    mutating func moveExercise(from: Int, to: Int) throws {
        try requireActive()
        guard exercises.indices.contains(from) else { return }
        let exercise = exercises.remove(at: from)
        exercises.insert(exercise, at: min(max(to, 0), exercises.count))
    }

    /// Ends the workout. Exercises with no sets drop off; every performed set stays.
    mutating func finish(at date: Date) throws {
        try requireActive()
        exercises.removeAll { $0.sets.isEmpty }
        endedAt = max(date, startedAt)
    }

    // MARK: Any workout

    /// Corrects a set's reps and load; it keeps its logged time.
    mutating func updateSet(_ setID: UUID, in exerciseID: UUID, reps: Int, load: Double) throws {
        try Self.validate(reps: reps, load: load)
        let index = try indexOf(exerciseID)
        guard let setIndex = exercises[index].sets.firstIndex(where: { $0.id == setID }) else { throw Failure.setNotFound }
        exercises[index].sets[setIndex].reps = reps
        exercises[index].sets[setIndex].load = load
    }

    /// Removes a set. In a finished workout an exercise left with no sets leaves the log.
    mutating func removeSet(_ setID: UUID, from exerciseID: UUID) throws {
        let index = try indexOf(exerciseID)
        guard let setIndex = exercises[index].sets.firstIndex(where: { $0.id == setID }) else { throw Failure.setNotFound }
        exercises[index].sets.remove(at: setIndex)
        if !isActive { exercises.removeAll { $0.sets.isEmpty } }
    }

    // MARK: Split sync

    /// Brings the active workout in step with its edited split: new split exercises join;
    /// removed ones go unless sets were logged (those stay, unlinked); unlogged ones take
    /// renames and setup changes; unstarted ones follow the split's order; skips stay skipped.
    mutating func sync(with split: LiftSplit) {
        guard isActive else { return }
        splitID = split.id
        splitName = split.name
        let byID = Dictionary(uniqueKeysWithValues: split.exercises.map { ($0.id, $0) })

        // Link unlinked exercises to a same-named split exercise not yet taken.
        for index in exercises.indices where exercises[index].splitExerciseID == nil {
            let taken = Set(exercises.compactMap(\.splitExerciseID))
            let name = LiftName.key(exercises[index].name)
            let match = split.exercises.first { !taken.contains($0.id) && LiftName.key($0.name) == name }
            exercises[index].splitExerciseID = match?.id
        }

        exercises = exercises.compactMap { exercise -> LiftExercise? in
            guard let linked = exercise.splitExerciseID else { return exercise }
            var exercise = exercise
            if let source = byID[linked] {
                if exercise.sets.isEmpty {
                    exercise.name = source.name
                    exercise.loadMode = source.loadMode
                    exercise.unit = source.unit
                    exercise.equipmentNote = source.equipmentNote
                }
                return exercise
            }
            guard !exercise.sets.isEmpty else { return nil }
            exercise.splitExerciseID = nil
            return exercise
        }

        let linked = Set(exercises.compactMap(\.splitExerciseID))
        for source in split.exercises where !linked.contains(source.id) && !skipped.contains(source.id) {
            exercises.append(LiftExercise(name: source.name, loadMode: source.loadMode, unit: source.unit,
                                          equipmentNote: source.equipmentNote, splitExerciseID: source.id))
        }

        let order = Dictionary(uniqueKeysWithValues: split.exercises.enumerated().map { ($0.element.id, $0.offset) })
        let current = exercises
        let unstarted = current.indices.compactMap { index -> (slot: Int, rank: Int)? in
            guard current[index].sets.isEmpty, let rank = current[index].splitExerciseID.flatMap({ order[$0] }) else { return nil }
            return (index, rank)
        }
        let arranged = unstarted.sorted { $0.rank < $1.rank }
        for (target, source) in zip(unstarted, arranged) { exercises[target.slot] = current[source.slot] }
        skipped = skipped.filter { order[$0] != nil }
    }

    // MARK: Helpers

    static func validate(reps: Int, load: Double) throws {
        guard reps > 0 else { throw Failure.invalidReps }
        guard load.isFinite, load >= 0 else { throw Failure.invalidLoad }
    }

    private func requireActive() throws {
        guard isActive else { throw Failure.finished }
    }

    private func indexOf(_ exerciseID: UUID) throws -> Int {
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { throw Failure.exerciseNotFound }
        return index
    }
}
