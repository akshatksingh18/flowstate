import Foundation

/// Ways past a stalled exercise, worked out from last time's first set: about 10% lighter for the same
/// reps, or a few more reps at the same load. Offers only; nothing lowers a load by itself. Pure.
struct StallHelp: Equatable {
    static let lighterShare = 0.1

    /// Last time's load and reps; nil when there was no last time.
    let load: Double?
    let reps: Int?
    /// A lighter load that can be loaded; nil when there is nothing lighter.
    let lighter: Double?
    let moreReps: Int?

    init(_ exercise: LiftExercise, last: LiftExercise?, gear: LiftGear = LiftGear()) {
        let first = last?.working.first
        load = first?.load
        reps = first?.reps
        // Two steps, as one more rep is what the next set offers anyway.
        moreReps = first.map { $0.reps + 2 * LiftPlan.repStep(exercise.loadMode) }
        lighter = first.flatMap { set in
            let mode = exercise.loadMode, unit = exercise.unit
            let load = min(gear.rounded(set.load * (1 - Self.lighterShare), mode: mode, unit: unit),
                           gear.stepped(set.load, up: false, mode: mode, unit: unit))
            // Nothing on the bar is still the bar; nothing in the hand or on the stack is no exercise.
            let least = mode == .total ? min(set.load, LiftPlates.bar(unit)) : 0
            return load < set.load && (load > 0 || mode == .platesPerSide) && load >= least ? load : nil
        }
    }
}
