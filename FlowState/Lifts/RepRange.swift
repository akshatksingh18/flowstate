import Foundation

/// The reps an exercise aims for in each set, and what reaching the top of them means: one step
/// more load next time (double progression). Pure.
struct RepRange: Codable, Equatable, Hashable {
    let low: Int
    let high: Int

    /// What the editors offer.
    static let choices = [
        RepRange(low: 3, high: 5), RepRange(low: 5, high: 8), RepRange(low: 6, high: 8), RepRange(low: 8, high: 10),
        RepRange(low: 8, high: 12), RepRange(low: 10, high: 12), RepRange(low: 12, high: 15), RepRange(low: 15, high: 20),
    ]
    /// What a new exercise starts with.
    static let usual = RepRange(low: 8, high: 12)

    /// What the editors offer for a timed exercise, in seconds.
    static let timedChoices = [
        RepRange(low: 10, high: 20), RepRange(low: 20, high: 30), RepRange(low: 20, high: 40), RepRange(low: 30, high: 45),
        RepRange(low: 30, high: 60), RepRange(low: 45, high: 60), RepRange(low: 60, high: 90), RepRange(low: 60, high: 120),
    ]
    static let timedUsual = RepRange(low: 30, high: 60)

    /// The aim once an exercise's load type changes: seconds never stand for reps, or reps for seconds.
    static func kept(_ range: RepRange?, from old: LoadMode, to new: LoadMode) -> RepRange? {
        guard let range, (old == .timed) != (new == .timed) else { return range }
        return new == .timed ? timedUsual : usual
    }

    /// The choices, with one that isn't among them added in order.
    static func choices(including range: RepRange?, mode: LoadMode = .total) -> [RepRange] {
        let choices = mode == .timed ? timedChoices : self.choices
        guard let range, !choices.contains(range) else { return choices }
        return (choices + [range]).sorted { ($0.low, $0.high) < ($1.low, $1.high) }
    }

    enum Aim: Equatable {
        /// Reach the top on every set, then lift `next`; nil with no load to go up from.
        case reach(next: Double?)
        /// Every planned set reached the top, today or in the last session: lift `next`.
        case goUp(next: Double, today: Bool)
    }

    /// Where the exercise stands, from today's working sets, or last time's before the first.
    func aim(today: [LiftSet], last: [LiftSet], planned: Int, unit: LoadUnit, mode: LoadMode = .total,
             gear: LiftGear = LiftGear()) -> Aim {
        let sets = today.isEmpty ? last : today
        guard let heaviest = sets.map(\.load).max() else { return .reach(next: nil) }
        // A hold with no weight only gets longer.
        guard mode != .timed || heaviest > 0 else { return .reach(next: nil) }
        let next = gear.stepped(heaviest, up: true, mode: mode, unit: unit)
        let done = sets.count >= planned && sets.allSatisfy { $0.reps >= high && $0.load == heaviest }
        return done ? .goUp(next: next, today: !today.isEmpty) : .reach(next: next)
    }
}
