import Foundation

/// Ready-made splits to start from: workouts with their exercises, sets and rep ranges filled in,
/// saved as the person's own to edit. Multi-joint lifts mostly come first, which favours their
/// strength; order made no difference to growth (Eur J Sport Sci 2021,
/// doi:10.1080/17461391.2020.1733672). Each workout keeps every
/// muscle under about 11 sets a session, past which no added growth was found (Sports Medicine
/// 2026, doi:10.1007/s40279-026-02590-6); sets count as `MuscleWork` counts them. Pure.
struct StarterSplit: Identifiable, Equatable {
    struct Exercise: Equatable {
        let name: String
        let loadMode: LoadMode
        let sets: Int
        let repRange: RepRange
        /// The setup, as in `LiftSplit.Exercise.equipmentNote`.
        var setup: String = ""
        /// Done as a superset with the exercise after it.
        var pairWithNext = false
    }

    struct Workout: Equatable {
        let name: String
        let exercises: [Exercise]
    }

    let id: String
    let name: String
    /// One line on who it suits and how often it runs.
    let summary: String
    /// Sessions a week it is written for.
    let sessionsPerWeek: Int
    /// The weekdays it suggests lifting on (1 Sunday ... 7 Saturday), one per session.
    let liftDays: [Int]
    let workouts: [Workout]

    /// The workouts as split workouts, placed after `existing` in the rotation. A name already
    /// taken gets " (2)", " (3)"... so saving never fails on a duplicate.
    func splits(after existing: [LiftSplit], unit: LoadUnit, now: Date = .now) -> [LiftSplit] {
        var taken = Set(existing.map { LiftName.key($0.name) })
        let start = (existing.compactMap(\.position).max() ?? existing.count - 1) + 1
        return workouts.enumerated().map { offset, workout in
            let name = Self.free(workout.name, taken: taken)
            taken.insert(LiftName.key(name))
            var exercises = workout.exercises.map {
                LiftSplit.Exercise(name: $0.name, loadMode: $0.loadMode, unit: unit, equipmentNote: $0.setup,
                                   targetSets: $0.sets, repRange: $0.repRange, perSide: SideReps.guess($0.name) ? true : nil)
            }
            for index in workout.exercises.indices where workout.exercises[index].pairWithNext {
                Superset.pairWithNext(&exercises, at: index)
            }
            return LiftSplit(name: name, exercises: exercises, createdAt: now, position: start + offset)
        }
    }

    /// Each muscle's sets in one week, run `sessionsPerWeek` times through the rotation.
    func weeklySets() -> [Muscle: Double] {
        var total: [Muscle: Double] = [:]
        let rounds = Double(sessionsPerWeek) / Double(max(1, workouts.count))
        for workout in workouts {
            for (muscle, sets) in Self.sets(workout) { total[muscle, default: 0] += sets * rounds }
        }
        return total
    }

    /// Each muscle's sets in one session of `workout`.
    static func sets(_ workout: Workout) -> [Muscle: Double] {
        var total: [Muscle: Double] = [:]
        for exercise in workout.exercises {
            guard let work = MuscleWork.guess(exercise.name) else { continue }
            for muscle in Muscle.allCases where work.share(muscle) > 0 {
                total[muscle, default: 0] += work.share(muscle) * Double(exercise.sets)
            }
        }
        return total
    }

    private static func free(_ name: String, taken: Set<String>) -> String {
        guard taken.contains(LiftName.key(name)) else { return name }
        var number = 2
        while taken.contains(LiftName.key("\(name) (\(number))")) { number += 1 }
        return "\(name) (\(number))"
    }
}

extension StarterSplit {
    private static func ex(_ name: String, _ mode: LoadMode, _ sets: Int, _ low: Int, _ high: Int,
                           setup: String = "", pair: Bool = false) -> Exercise {
        Exercise(name: name, loadMode: mode, sets: sets, repRange: RepRange(low: low, high: high), setup: setup, pairWithNext: pair)
    }

    static let fullBody = StarterSplit(
        id: "full-body", name: "Full body", summary: "Two full-body workouts, alternated 3 days a week. A simple start.",
        sessionsPerWeek: 3, liftDays: [2, 4, 6], workouts: [
            Workout(name: "Full body A", exercises: [
                ex("Squat", .platesPerSide, 3, 6, 10), ex("Bench press", .platesPerSide, 3, 6, 10),
                ex("Seated cable row", .stack, 3, 8, 12), ex("Romanian deadlift", .platesPerSide, 2, 8, 10),
                ex("Lateral raise", .perHand, 3, 12, 15), ex("Tricep pushdown", .stack, 2, 10, 15),
            ]),
            Workout(name: "Full body B", exercises: [
                ex("Leg press", .platesPerSide, 3, 8, 12), ex("Incline dumbbell press", .perHand, 3, 8, 12),
                ex("Lat pulldown", .stack, 3, 8, 12), ex("Leg curl", .stack, 2, 10, 15),
                ex("Dumbbell curl", .perHand, 3, 10, 15), ex("Calf raise", .stack, 3, 10, 15),
            ]),
        ])

    static let upperLower = StarterSplit(
        id: "upper-lower", name: "Upper/Lower", summary: "Two upper and two lower workouts, 4 days a week.",
        sessionsPerWeek: 4, liftDays: [2, 3, 5, 6], workouts: [
            Workout(name: "Upper A", exercises: [
                ex("Bench press", .platesPerSide, 3, 6, 10), ex("Seated cable row", .stack, 3, 8, 12),
                ex("Shoulder press", .perHand, 2, 8, 12), ex("Lat pulldown", .stack, 3, 8, 12),
                ex("Lateral raise", .perHand, 3, 12, 15), ex("Tricep pushdown", .stack, 2, 10, 15, pair: true),
                ex("Dumbbell curl", .perHand, 2, 10, 15),
            ]),
            Workout(name: "Lower A", exercises: [
                ex("Squat", .platesPerSide, 3, 6, 10), ex("Romanian deadlift", .platesPerSide, 3, 8, 10),
                ex("Leg extension", .stack, 2, 10, 15), ex("Leg curl", .stack, 2, 10, 15, pair: true),
                ex("Calf raise", .stack, 3, 10, 15),
            ]),
            Workout(name: "Upper B", exercises: [
                ex("Incline dumbbell press", .perHand, 3, 8, 12), ex("Lat pulldown", .stack, 3, 8, 12, setup: "close grip"),
                ex("Chest-supported row", .stack, 3, 8, 12), ex("Cable fly", .stack, 2, 12, 15),
                ex("Cable lateral raise", .stack, 3, 12, 15), ex("Overhead cable tricep extension", .stack, 2, 10, 15, pair: true),
                ex("Hammer curl", .perHand, 2, 10, 15),
            ]),
            Workout(name: "Lower B", exercises: [
                ex("Leg press", .platesPerSide, 3, 8, 12), ex("Hip thrust", .platesPerSide, 3, 8, 12),
                ex("Leg curl", .stack, 3, 10, 15), ex("Leg extension", .stack, 2, 12, 15),
                ex("Calf raise", .stack, 3, 10, 15), ex("Cable crunch", .stack, 3, 10, 15),
            ]),
        ])

    /// Upper/Lower with a third upper workout for chest and shoulders, on machines, dumbbells and
    /// cables (no pec deck): Upper 1, Lower 1, Upper 2, Lower 2, Upper 3.
    static let upperLowerFive = StarterSplit(
        id: "upper-lower-5", name: "Upper/Lower, 5 days",
        summary: "Upper/Lower plus a third upper workout for chest and shoulders, 5 days a week.",
        sessionsPerWeek: 5, liftDays: [1, 2, 4, 5, 6], workouts: [
            Workout(name: "Upper 1", exercises: [
                ex("Incline press machine", .stack, 3, 6, 10), ex("Lat pulldown", .stack, 3, 8, 10),
                ex("Chest press machine", .stack, 3, 8, 10), ex("Seated row machine", .stack, 3, 8, 10),
                ex("Chest-supported lateral raise", .perHand, 4, 12, 15),
                ex("Preacher curl machine", .stack, 3, 10, 12, pair: true), ex("Tricep pushdown", .stack, 3, 10, 12, setup: "cable"),
            ]),
            Workout(name: "Lower 1", exercises: [
                ex("Leg press", .platesPerSide, 3, 8, 10), ex("Leg extension", .stack, 3, 12, 15),
                ex("Prone leg curl", .stack, 3, 10, 12, pair: true), ex("Standing calf raise", .stack, 3, 12, 15),
                ex("Ab crunch machine", .stack, 3, 12, 15),
            ]),
            Workout(name: "Upper 2", exercises: [
                ex("Chest-supported lateral raise", .perHand, 4, 12, 15), ex("Incline press machine", .stack, 3, 8, 10),
                ex("Overhead press machine", .stack, 2, 8, 10), ex("Assisted chin-up", .stack, 3, 6, 8, setup: "assist"),
                ex("Seated row machine", .stack, 3, 8, 10), ex("Rear delt fly machine", .stack, 2, 12, 15),
                ex("Overhead cable tricep extension", .stack, 3, 10, 12, pair: true), ex("Preacher curl machine", .stack, 3, 10, 12),
            ]),
            Workout(name: "Lower 2", exercises: [
                ex("Romanian deadlift", .perHand, 3, 8, 10, setup: "dumbbells"), ex("Leg press", .platesPerSide, 3, 8, 10, setup: "feet high and wide"),
                ex("Prone leg curl", .stack, 3, 10, 12, pair: true), ex("Standing calf raise", .stack, 3, 12, 15),
                ex("Ab crunch machine", .stack, 3, 12, 15),
            ]),
            Workout(name: "Upper 3", exercises: [
                ex("Incline press machine", .stack, 3, 8, 12), ex("Cable fly", .stack, 3, 10, 15),
                ex("Cable lateral raise", .stack, 4, 12, 20), ex("Rear delt fly machine", .stack, 2, 12, 20),
            ]),
        ])

    static let pushPullLegs = StarterSplit(
        id: "push-pull-legs", name: "Push/Pull/Legs", summary: "Push, Pull and Legs, twice through for 6 days a week.",
        sessionsPerWeek: 6, liftDays: [2, 3, 4, 5, 6, 7], workouts: [
            Workout(name: "Push", exercises: [
                ex("Bench press", .platesPerSide, 3, 6, 10), ex("Incline dumbbell press", .perHand, 3, 8, 12),
                ex("Shoulder press", .perHand, 2, 8, 12), ex("Lateral raise", .perHand, 3, 12, 15),
                ex("Tricep pushdown", .stack, 3, 10, 15),
            ]),
            Workout(name: "Pull", exercises: [
                ex("Lat pulldown", .stack, 3, 8, 12), ex("Seated cable row", .stack, 3, 8, 12),
                ex("Rear delt fly", .stack, 2, 12, 15), ex("Dumbbell curl", .perHand, 3, 10, 15),
                ex("Hammer curl", .perHand, 2, 10, 15),
            ]),
            Workout(name: "Legs", exercises: [
                ex("Squat", .platesPerSide, 3, 6, 10), ex("Romanian deadlift", .platesPerSide, 3, 8, 10),
                ex("Leg press", .platesPerSide, 2, 10, 12), ex("Leg curl", .stack, 3, 10, 15),
                ex("Calf raise", .stack, 3, 10, 15),
            ]),
        ])

    static let all = [fullBody, upperLower, upperLowerFive, pushPullLegs]
}
