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
    /// How many more reps were possible, as answered after the set; `mostRepsLeft` is that many or more.
    var repsLeft: Int?
    var warmUp: Bool?
    /// Done straight after the set before it at a lighter load, with no rest.
    var drop: Bool?

    static let mostRepsLeft = 4

    /// A warm-up is kept but never counted, compared or a record.
    var isWarmUp: Bool { warmUp == true }
    /// A drop set counts toward the week's sets but is never compared or a record.
    var isDrop: Bool { drop == true && !isWarmUp }

    init(id: UUID = UUID(), reps: Int, load: Double, completedAt: Date, repsLeft: Int? = nil, warmUp: Bool = false, drop: Bool = false) {
        self.id = id
        self.reps = reps
        self.load = load
        self.completedAt = completedAt
        self.repsLeft = repsLeft
        self.warmUp = warmUp ? true : nil
        self.drop = drop && !warmUp ? true : nil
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
    /// What it works as chosen; nil follows the name.
    var muscles: MuscleWork?
    /// The reps aimed for; nil for no aim. A linked split exercise's own comes first.
    var repRange: RepRange?
    /// The planned exercise this one stands in for today, when swapped.
    var insteadOf: String?
    /// Shared with the one exercise it is a superset with.
    var pair: UUID?

    /// The straight sets: the ones numbered, compared with last time and made records.
    var working: [LiftSet] { sets.filter { !$0.isWarmUp && !$0.isDrop } }
    var warmUps: [LiftSet] { sets.filter(\.isWarmUp) }
    var drops: [LiftSet] { sets.filter(\.isDrop) }
    /// Every set the week counts: the straight sets and the drop sets.
    var counted: [LiftSet] { sets.filter { !$0.isWarmUp } }

    init(id: UUID = UUID(), name: String, loadMode: LoadMode, unit: LoadUnit = .lb, equipmentNote: String = "",
         sets: [LiftSet] = [], splitExerciseID: UUID? = nil, muscles: MuscleWork? = nil, repRange: RepRange? = nil) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.loadMode = loadMode
        self.unit = unit
        self.equipmentNote = equipmentNote.trimmingCharacters(in: .whitespacesAndNewlines)
        self.sets = sets
        self.splitExerciseID = splitExerciseID
        self.muscles = muscles
        self.repRange = repRange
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

/// A named workout of the split (Push A, Pull A, Legs...). The workouts' `position` sets the
/// order they come round in.
struct LiftSplit: StoredValue {
    static let kind = "liftSplit"
    static let maxNameLength = 40
    static let maxExercises = 40
    static let defaultSets = 3
    /// Seconds of rest after a set when the exercise sets none.
    static let defaultRest = 150
    /// The same for an exercise of one small muscle: past 90 s rest brings no more growth
    /// (Frontiers in Sports and Active Living 2024, doi:10.3389/fspor.2024.1429789).
    static let smallRest = 90
    /// Muscles small enough to rest `smallRest` when an exercise works only them.
    static let smallMuscles: Set<Muscle> = [.biceps, .triceps, .shoulders, .calves, .abs]

    /// The rest when the exercise sets none: `smallRest` when it works only small muscles and has
    /// no helpers (a curl, a lateral raise), else `defaultRest`.
    static func defaultRest(for work: MuscleWork?) -> Int {
        guard let work, !work.main.isEmpty, work.helping.isEmpty, work.main.allSatisfy(smallMuscles.contains) else { return defaultRest }
        return smallRest
    }

    static func defaultRest(name: String, muscles: MuscleWork?) -> Int {
        defaultRest(for: muscles ?? MuscleWork.guess(name))
    }

    struct Exercise: Codable, Equatable, Identifiable {
        let id: UUID
        var name: String
        var loadMode: LoadMode
        var unit: LoadUnit
        var equipmentNote: String
        /// Sets planned; nil is `LiftSplit.defaultSets`.
        var targetSets: Int?
        /// Rest after each set, seconds; nil is `LiftSplit.defaultRest`.
        var restSeconds: Int?
        /// The reps aimed for in each set; nil for no aim.
        var repRange: RepRange?
        /// What it works as chosen; nil follows the name.
        var muscles: MuscleWork?
        /// Shared with the one exercise it is a superset with.
        var pair: UUID?

        init(id: UUID = UUID(), name: String, loadMode: LoadMode, unit: LoadUnit = .lb, equipmentNote: String = "",
             targetSets: Int? = nil, restSeconds: Int? = nil, repRange: RepRange? = nil, muscles: MuscleWork? = nil, pair: UUID? = nil) {
            self.id = id
            self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            self.loadMode = loadMode
            self.unit = unit
            self.equipmentNote = equipmentNote.trimmingCharacters(in: .whitespacesAndNewlines)
            self.targetSets = targetSets
            self.restSeconds = restSeconds
            self.repRange = repRange
            self.muscles = muscles
            self.pair = pair
        }

        var sets: Int { targetSets ?? LiftSplit.defaultSets }
        var rest: Int { restSeconds ?? LiftSplit.defaultRest(name: name, muscles: muscles) }
    }

    let id: UUID
    var name: String
    var exercises: [Exercise]
    var createdAt: Date
    /// Place in the rotation; nil sorts after the placed ones, by creation.
    var position: Int?

    var date: Date { createdAt }

    init(id: UUID = UUID(), name: String, exercises: [Exercise], createdAt: Date = .now, position: Int? = nil) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.exercises = exercises
        self.createdAt = createdAt
        self.position = position
    }
}

/// One workout's set log. While `endedAt` is nil it is the active workout; editing a finished
/// one is limited to correcting or removing sets.
struct LiftWorkout: StoredValue {
    static let kind = "liftWorkout"
    /// How long a workout can sit with nothing logged before the app asks whether it is finished.
    static let inactivityLimit: TimeInterval = 3600

    enum Failure: Error, Equatable {
        case emptyName, invalidReps, invalidLoad, exerciseNotFound, setNotFound, finished, started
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
    /// The strength workout saved to Apple Health for this session, if one was.
    var healthWorkoutID: UUID?
    /// A short session's sets for each exercise (`LiftPlan.short`); nil follows the split.
    var setsEach: Int?

    var date: Date { startedAt }
    var isActive: Bool { endedAt == nil }
    /// Warm-ups aren't counted; drop sets are.
    var setCount: Int { exercises.reduce(0) { $0 + $1.counted.count } }
    /// Whether anything was logged, warm-ups included.
    var isEmpty: Bool { exercises.allSatisfy(\.sets.isEmpty) }

    /// The newest set that counts, and its place among its exercise's.
    var newestSet: (exercise: LiftExercise, number: Int, set: LiftSet)? {
        let sets: [(exercise: LiftExercise, number: Int, set: LiftSet)] = exercises.flatMap { exercise in
            exercise.working.enumerated().map { (exercise: exercise, number: $0.offset + 1, set: $0.element) }
        }
        return sets.max { $0.set.completedAt < $1.set.completedAt }
    }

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

    /// A new active workout from a split, with every exercise ready to log; with `minutes`, a short
    /// one: the first exercises at fewer sets, the rest skipped for today.
    init(split: LiftSplit, startedAt: Date, minutes: Int? = nil) {
        self.init(startedAt: startedAt, splitID: split.id, splitName: split.name)
        if let minutes, let short = LiftPlan.short(split, minutes: minutes) {
            setsEach = short.setsEach
            skipped = short.skipped
        }
        sync(with: split)
    }

    /// The split as this workout follows it: a short session's sets capped.
    func plan(_ split: LiftSplit?) -> LiftSplit? {
        guard var split, let setsEach else { return split }
        for index in split.exercises.indices {
            split.exercises[index].targetSets = min(split.exercises[index].sets, setsEach)
        }
        return split
    }

    // MARK: Active workout

    @discardableResult
    mutating func addExercise(_ name: String, loadMode: LoadMode, unit: LoadUnit = .lb, equipmentNote: String = "",
                              splitExerciseID: UUID? = nil, muscles: MuscleWork? = nil, repRange: RepRange? = nil) throws -> UUID {
        try requireActive()
        let exercise = LiftExercise(name: name, loadMode: loadMode, unit: unit, equipmentNote: equipmentNote,
                                    splitExerciseID: splitExerciseID, muscles: muscles, repRange: repRange)
        guard !exercise.name.isEmpty else { throw Failure.emptyName }
        exercises.append(exercise)
        return exercise.id
    }

    /// Logs a set. An exercise's first set moves it up to sit after those already done, so the
    /// third exercise done sits third.
    @discardableResult
    mutating func addSet(to exerciseID: UUID, reps: Int, load: Double, at date: Date, warmUp: Bool = false, drop: Bool = false) throws -> LiftSet {
        try requireActive()
        try Self.validate(reps: reps, load: load)
        var index = try indexOf(exerciseID)
        if exercises[index].sets.isEmpty {
            let done = exercises.filter { !$0.sets.isEmpty }.count
            let exercise = exercises.remove(at: index)
            index = min(done, exercises.count)
            exercises.insert(exercise, at: index)
        }
        let set = LiftSet(reps: reps, load: load, completedAt: date, warmUp: warmUp, drop: drop)
        exercises[index].sets.append(set)
        return set
    }

    mutating func removeExercise(_ exerciseID: UUID) throws {
        try requireActive()
        exercises.remove(at: try indexOf(exerciseID))
        Superset.tidy(&exercises)
    }

    /// Takes an exercise off this workout only; a split sync will not bring it back.
    mutating func skip(_ exerciseID: UUID) throws {
        try requireActive()
        let exercise = exercises.remove(at: try indexOf(exerciseID))
        if let linked = exercise.splitExerciseID { skipped.append(linked) }
        Superset.tidy(&exercises)
    }

    /// Makes the exercise a superset with the one after it in today's list.
    mutating func pairWithNext(_ exerciseID: UUID) throws {
        try requireActive()
        Superset.pairWithNext(&exercises, at: try indexOf(exerciseID))
    }

    /// Ends the exercise's superset for today.
    mutating func unpair(_ exerciseID: UUID) throws {
        try requireActive()
        Superset.unpair(&exercises, at: try indexOf(exerciseID))
    }

    /// Puts `choice` in the exercise's place for this workout only, before its first set; the split
    /// keeps the planned one, and a split sync will not bring it back. Returns the one replaced,
    /// for `unswap`.
    @discardableResult
    mutating func swap(_ exerciseID: UUID, for choice: LiftSplit.Exercise) throws -> LiftExercise {
        try requireActive()
        let index = try indexOf(exerciseID)
        let planned = exercises[index]
        guard planned.sets.isEmpty else { throw Failure.started }
        let swapped = LiftExercise(id: planned.id, name: choice.name, loadMode: choice.loadMode, unit: choice.unit, equipmentNote: choice.equipmentNote,
                                   muscles: choice.muscles, repRange: choice.repRange)
        guard !swapped.name.isEmpty else { throw Failure.emptyName }
        var placed = swapped
        placed.insteadOf = planned.insteadOf ?? planned.name
        placed.pair = planned.pair
        exercises[index] = placed
        if let linked = planned.splitExerciseID, !skipped.contains(linked) { skipped.append(linked) }
        return planned
    }

    /// Takes a swap back: `planned` returns to the place of `exerciseID`, while that has no sets.
    mutating func unswap(_ exerciseID: UUID, back planned: LiftExercise) throws {
        try requireActive()
        let index = try indexOf(exerciseID)
        guard exercises[index].sets.isEmpty else { throw Failure.started }
        exercises[index] = planned
        if let linked = planned.splitExerciseID { skipped.removeAll { $0 == linked } }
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
        Superset.tidy(&exercises)
        endedAt = max(date, startedAt)
    }

    // MARK: Any workout

    /// Corrects a set's reps and load, and whether it was a warm-up; it keeps its logged time.
    mutating func updateSet(_ setID: UUID, in exerciseID: UUID, reps: Int, load: Double, warmUp: Bool? = nil) throws {
        try Self.validate(reps: reps, load: load)
        try change(setID, in: exerciseID) { set in
            set.reps = reps
            set.load = load
            guard let warmUp else { return }
            set.warmUp = warmUp ? true : nil
            if warmUp {
                set.repsLeft = nil
                set.drop = nil
            }
        }
    }

    /// Answers how many more reps a set had in it; nil takes the answer back.
    mutating func setRepsLeft(_ left: Int?, of setID: UUID, in exerciseID: UUID) throws {
        try change(setID, in: exerciseID) { $0.repsLeft = left.map { min(max($0, 0), LiftSet.mostRepsLeft) } }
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
                exercise.pair = source.pair
                if exercise.sets.isEmpty {
                    exercise.name = source.name
                    exercise.loadMode = source.loadMode
                    exercise.unit = source.unit
                    exercise.equipmentNote = source.equipmentNote
                    exercise.muscles = source.muscles
                    exercise.repRange = source.repRange
                }
                return exercise
            }
            guard !exercise.sets.isEmpty else { return nil }
            exercise.splitExerciseID = nil
            return exercise
        }

        let linked = Set(exercises.compactMap(\.splitExerciseID))
        for source in split.exercises where !linked.contains(source.id) && !skipped.contains(source.id) {
            var added = LiftExercise(name: source.name, loadMode: source.loadMode, unit: source.unit,
                                     equipmentNote: source.equipmentNote, splitExerciseID: source.id,
                                     muscles: source.muscles, repRange: source.repRange)
            added.pair = source.pair
            exercises.append(added)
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
        Superset.tidy(&exercises)
    }

    // MARK: Helpers

    static func validate(reps: Int, load: Double) throws {
        guard reps > 0 else { throw Failure.invalidReps }
        guard load.isFinite, load >= 0 else { throw Failure.invalidLoad }
    }

    private mutating func change(_ setID: UUID, in exerciseID: UUID, _ edit: (inout LiftSet) -> Void) throws {
        let index = try indexOf(exerciseID)
        guard let setIndex = exercises[index].sets.firstIndex(where: { $0.id == setID }) else { throw Failure.setNotFound }
        edit(&exercises[index].sets[setIndex])
    }

    private func requireActive() throws {
        guard isActive else { throw Failure.finished }
    }

    private func indexOf(_ exerciseID: UUID) throws -> Int {
        guard let index = exercises.firstIndex(where: { $0.id == exerciseID }) else { throw Failure.exerciseNotFound }
        return index
    }
}

extension LiftWorkout.Failure: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyName: "The exercise needs a name."
        case .invalidReps: "Reps must be at least 1."
        case .invalidLoad: "The load must be zero or more."
        case .exerciseNotFound: "That exercise is no longer in the session."
        case .setNotFound: "That set is no longer in the session."
        case .finished: "The session is already finished."
        case .started: "A set is logged, so it can't be swapped now."
        }
    }
}
