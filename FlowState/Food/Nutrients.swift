import Foundation

/// The nutrients FlowState tracks. Energy is kcal; the rest are grams.
enum Nutrient: String, Codable, CaseIterable {
    case energy, protein, carbs, fat, fiber, caffeine
}

/// An amount of each nutrient. A nil field means unknown, never zero: a food label that omits
/// fibre has no fibre value, and totals say which entries were missing it.
struct Nutrients: Codable, Equatable {
    var energy: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var fiber: Double?
    /// mg; the other nutrients are grams, energy kcal.
    var caffeine: Double?

    static let unknown = Nutrients()

    subscript(nutrient: Nutrient) -> Double? {
        get {
            switch nutrient {
            case .energy: energy
            case .protein: protein
            case .carbs: carbs
            case .fat: fat
            case .fiber: fiber
            case .caffeine: caffeine
            }
        }
        set {
            switch nutrient {
            case .energy: energy = newValue
            case .protein: protein = newValue
            case .carbs: carbs = newValue
            case .fat: fat = newValue
            case .fiber: fiber = newValue
            case .caffeine: caffeine = newValue
            }
        }
    }

    /// kcal spent digesting this item, for calories burned: 25% of protein energy, 7.5% of
    /// carbohydrate (4 kcal/g each) and 1.5% of fat (9 kcal/g), the middle of each range
    /// (Westerterp 2004); 10% of its energy, a mixed diet's, when a macro is unknown; nil when that
    /// is unknown too.
    var digestionEnergy: Double? {
        if let protein, let carbs, let fat { return 0.25 * 4 * protein + 0.075 * 4 * carbs + 0.015 * 9 * fat }
        return energy.map { 0.1 * $0 }
    }

    func scaled(by factor: Double) -> Nutrients {
        var result = Nutrients()
        for nutrient in Nutrient.allCases {
            result[nutrient] = self[nutrient].map { $0 * factor }
        }
        return result
    }
}

/// A sum of entries that keeps unknowns visible: `total` adds the known values, and `missing`
/// counts, per nutrient, the entries that had no value for it. Caffeine is the exception: labels
/// rarely list it, so a food without it counts as none rather than unknown.
struct NutrientTotals: Equatable {
    let total: Nutrients
    let missing: [Nutrient: Int]
    let entryCount: Int

    init(_ items: [Nutrients]) {
        var total = Nutrients()
        var missing: [Nutrient: Int] = [:]
        for item in items {
            for nutrient in Nutrient.allCases {
                if let value = item[nutrient] {
                    total[nutrient] = (total[nutrient] ?? 0) + value
                } else if nutrient != .caffeine {
                    missing[nutrient, default: 0] += 1
                }
            }
        }
        self.total = total
        self.missing = missing
        self.entryCount = items.count
    }

    /// True when every entry had a value for `nutrient`.
    func isComplete(_ nutrient: Nutrient) -> Bool { missing[nutrient] == nil }
}
