import Foundation

/// Today's eaten calories, goal, maintenance estimate and Apple's burn on one line: what it marks,
/// where the labels go and the sentence below.
struct FuelLine: Equatable {
    enum Kind: Equatable { case eaten, goal, estimate, apple }

    struct Mark: Equatable {
        let kind: Kind
        let value: Double
        let label: String
    }

    let eaten: Double
    /// Eaten and the goal, lowest first, labelled above the line.
    let above: [Mark]
    /// The estimate and Apple's burn, one label row each, below the line.
    let below: [Mark]
    /// kcal at the line's right end.
    let scale: Double
    let note: String
    /// The unit the labels and note read in; the marks' values stay kcal.
    let unit: String

    /// nil without a goal or an estimate to set the food against.
    static func make(_ food: FoodToday, units: Units = Units()) -> FuelLine? {
        let eaten = food.eaten.energy ?? 0
        let goal = food.goal?.energy
        guard goal != nil || food.maintenance != nil else { return nil }
        func mark(_ kind: Kind, _ name: String, _ value: Double?) -> Mark? {
            value.map { Mark(kind: kind, value: $0, label: "\(name) \(units.energyText($0))") }
        }
        let above = [mark(.eaten, "Eaten", eaten), mark(.goal, "Goal", goal)].compactMap { $0 }.sorted { $0.value < $1.value }
        let below = [mark(.estimate, "Burned", food.maintenance), mark(.apple, "Burned, says Apple", food.appleEnergy)].compactMap { $0 }
        let highest = (above + below).map(\.value).max() ?? 0
        return FuelLine(eaten: eaten, above: above, below: below, scale: max(1, highest * 1.03),
                        note: note(eaten: eaten, goal: goal, estimate: food.maintenance, units: units), unit: units.energyName)
    }

    /// "You can eat 859 kcal more and stay on goal. Your goal is 182 less than you've burned so far."
    static func note(eaten: Double, goal: Double?, estimate: Double?, units: Units = Units()) -> String {
        guard let goal else {
            guard let estimate else { return "" }
            return "You've eaten \(units.energyText(eaten)) \(units.energyName), \(gap(eaten, estimate, units))."
        }
        let left = goal - eaten
        let lead = left >= 0 ? "You can eat \(units.energyText(left)) \(units.energyName) more and stay on goal"
            : "You're \(units.energyText(-left)) \(units.energyName) over your goal"
        guard let estimate else { return "\(lead)." }
        let gap = gap(max(goal, eaten), estimate, units)
        return left >= 0 ? "\(lead). Your goal is \(gap)." : "\(lead), \(gap)."
    }

    /// Today's estimate counts the walking and food so far, so the wording says so.
    private static func gap(_ value: Double, _ estimate: Double, _ units: Units) -> String {
        let gap = (estimate - value).rounded()
        if gap == 0 { return "what you've burned so far" }
        return "\(units.energyText(abs(gap))) \(gap > 0 ? "less" : "more") than you've burned so far"
    }

    /// Left edges for one or two labels centred on their marks, kept inside `total` and `gap` apart.
    static func positions(_ centers: [Double], widths: [Double], total: Double, gap: Double = 8) -> [Double] {
        var edges = zip(centers, widths).map { center, width in min(max(0, center - width / 2), max(0, total - width)) }
        guard edges.count == 2 else { return edges }
        let overlap = edges[0] + widths[0] + gap - edges[1]
        guard overlap > 0 else { return edges }
        let moved = min(overlap, edges[0])
        edges[0] -= moved
        edges[1] = min(edges[1] + overlap - moved, max(0, total - widths[1]))
        return edges
    }
}
