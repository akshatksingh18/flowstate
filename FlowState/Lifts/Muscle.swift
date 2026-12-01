import Foundation

/// The muscle groups sets are counted for, in the order the app lists them.
enum Muscle: String, Codable, CaseIterable, Identifiable {
    case chest, back, shoulders, biceps, triceps, quads, hamstrings, glutes, calves, abs

    var id: String { rawValue }
}

/// What an exercise works: a set counts whole for a main muscle and half for a helper, as the
/// studies on weekly sets count them (Pelland et al. 2025).
struct MuscleWork: Codable, Equatable {
    static let helperShare = 0.5

    var main: [Muscle]
    var helping: [Muscle]

    init(main: [Muscle], helping: [Muscle] = []) {
        self.main = main
        self.helping = helping
    }

    var isEmpty: Bool { main.isEmpty && helping.isEmpty }

    /// How much one set counts for `muscle`.
    func share(_ muscle: Muscle) -> Double {
        if main.contains(muscle) { return 1 }
        return helping.contains(muscle) ? Self.helperShare : 0
    }

    enum Role: String, CaseIterable, Identifiable {
        case none, helps, main
        var id: String { rawValue }
    }

    func role(_ muscle: Muscle) -> Role {
        if main.contains(muscle) { return .main }
        return helping.contains(muscle) ? .helps : .none
    }

    /// The same work with one muscle's role changed, in the list's order.
    func with(_ muscle: Muscle, _ role: Role) -> MuscleWork {
        func list(_ current: [Muscle], _ wanted: Bool) -> [Muscle] {
            Muscle.allCases.filter { $0 == muscle ? wanted : current.contains($0) }
        }
        return MuscleWork(main: list(main, role == .main), helping: list(helping, role == .helps))
    }

    /// A guess from a common name; nil when the name says nothing.
    static func guess(_ name: String) -> MuscleWork? {
        let words = " " + name.lowercased().replacingOccurrences(of: "-", with: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        for rule in rules where rule.names.contains(where: { words.contains(" " + $0) }) { return rule.work }
        return nil
    }

    private struct Rule {
        let names: [String]
        let work: MuscleWork
    }

    private static func rule(_ names: [String], _ main: [Muscle], _ helping: [Muscle] = []) -> Rule {
        Rule(names: names, work: MuscleWork(main: main, helping: helping))
    }

    /// The first rule whose words start a word of the name wins, so the narrower ones come first.
    private static let rules: [Rule] = [
        rule(["leg curl", "hamstring curl", "nordic"], [.hamstrings]),
        rule(["leg extension", "knee extension", "sissy squat"], [.quads]),
        rule(["leg press", "hack squat"], [.quads], [.glutes]),
        rule(["romanian", "rdl", "stiff leg", "good morning"], [.hamstrings], [.glutes, .back]),
        rule(["deadlift"], [.hamstrings, .glutes], [.back]),
        rule(["hip thrust", "glute", "hip abduct"], [.glutes], [.hamstrings]),
        rule(["squat", "lunge", "step up"], [.quads], [.glutes]),
        rule(["calf", "calves"], [.calves]),
        rule(["crunch", "plank", "leg raise", "knee raise", "sit up", "situp", "abs", "ab wheel", "russian twist"], [.abs]),
        rule(["reverse fly", "reverse pec", "rear delt", "face pull"], [.shoulders], [.back]),
        rule(["close grip bench", "close grip press"], [.triceps], [.chest, .shoulders]),
        rule(["tricep", "pushdown", "push down", "pressdown", "skull", "kickback"], [.triceps]),
        rule(["lateral raise", "side raise", "front raise"], [.shoulders]),
        rule(["shoulder press", "overhead press", "military", "arnold", "ohp"], [.shoulders], [.triceps]),
        rule(["upright row"], [.shoulders], [.back]),
        rule(["preacher", "curl"], [.biceps]),
        rule(["pull up", "pullup", "chin up", "chinup", "lat pull", "pulldown", "pull down", "row"], [.back], [.biceps]),
        rule(["pullover", "shrug", "back extension"], [.back]),
        rule(["fly", "flies", "pec deck", "cable crossover"], [.chest], [.shoulders]),
        rule(["bench", "chest press", "push up", "pushup", "incline", "decline", "dip"], [.chest], [.triceps, .shoulders]),
    ]
}

/// What each exercise of the log works, looked up by name: as chosen in the split, else as chosen
/// in the newest session, else the name's guess. One choice covers every past session.
struct MuscleBook {
    private var chosen: [String: MuscleWork] = [:]

    init(splits: [LiftSplit], finished: [LiftWorkout]) {
        for exercise in splits.flatMap(\.exercises) { add(exercise.name, exercise.muscles) }
        for workout in finished.sorted(by: { $0.startedAt > $1.startedAt }) {
            for exercise in workout.exercises { add(exercise.name, exercise.muscles) }
        }
    }

    func work(_ name: String) -> MuscleWork? {
        chosen[LiftName.key(name)] ?? MuscleWork.guess(name)
    }

    private mutating func add(_ name: String, _ work: MuscleWork?) {
        let key = LiftName.key(name)
        if let work, chosen[key] == nil { chosen[key] = work }
    }
}
