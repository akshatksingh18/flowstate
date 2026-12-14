import Foundation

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
    /// Akshat's note for the whole workout (which rack, what to stretch first), shown on Train's
    /// next session and at the top of each of its sessions; nil for none.
    var note: String?

    var date: Date { createdAt }

    init(id: UUID = UUID(), name: String, exercises: [Exercise], createdAt: Date = .now, position: Int? = nil) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.exercises = exercises
        self.createdAt = createdAt
        self.position = position
    }

    /// Sets the workout's note, trimmed to `ExerciseNote.maxLength`; empty removes it.
    mutating func setNote(_ text: String) {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ExerciseNote.maxLength))
        note = trimmed.isEmpty ? nil : trimmed
    }
}
