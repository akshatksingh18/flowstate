import Foundation

/// The reps of a set done one side at a time (seconds for a hold). The set's own `reps` is the side
/// with fewer, so comparisons, records and estimates never credit reps the other side didn't do.
struct SideReps: Codable, Equatable {
    var left: Int
    var right: Int

    var fewer: Int { min(left, right) }

    /// The reps typed, as a set stores them; `right` is nil for an exercise that isn't logged by side.
    /// Nil when one isn't a number of at least 1.
    static func typed(_ reps: String, right: String?) -> (reps: Int, sides: SideReps?)? {
        guard let first = Int(reps.trimmingCharacters(in: .whitespaces)), first > 0 else { return nil }
        guard let right else { return (first, nil) }
        guard let second = Int(right.trimmingCharacters(in: .whitespaces)), second > 0 else { return nil }
        let sides = SideReps(left: first, right: second)
        return (sides.fewer, sides)
    }

    /// Whether a name says it is done one side at a time.
    static func guess(_ name: String) -> Bool {
        let key = LiftName.key(name).replacingOccurrences(of: "-", with: " ")
        return ["single arm", "one arm", "single leg", "one leg", "unilateral", "split squat", "side plank"].contains { key.contains($0) }
    }
}
