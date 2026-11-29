import Foundation

/// The nutrients FlowState tracks. Energy is kcal; the rest are grams.
enum Nutrient: String, Codable, CaseIterable {
    case energy, protein, carbs, fat, fiber
}

/// An amount of each nutrient. A nil field means unknown, never zero: a food label that omits
/// fibre has no fibre value, and totals say which entries were missing it.
struct Nutrients: Codable, Equatable {
    var energy: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var fiber: Double?

    static let unknown = Nutrients()

    subscript(nutrient: Nutrient) -> Double? {
        get {
            switch nutrient {
            case .energy: energy
            case .protein: protein
            case .carbs: carbs
            case .fat: fat
            case .fiber: fiber
            }
        }
        set {
            switch nutrient {
            case .energy: energy = newValue
            case .protein: protein = newValue
            case .carbs: carbs = newValue
            case .fat: fat = newValue
            case .fiber: fiber = newValue
            }
        }
    }

    /// kcal spent digesting this item, for the maintenance estimate: 20% of protein energy, 5% of
    /// carbohydrate and 0% of fat at 4 kcal/g (the low end of each range, Westerterp 2004); 5% of
    /// its energy when a macro is unknown; nil when that is unknown too.
    var digestionEnergy: Double? {
        if let protein, let carbs, fat != nil { return 0.2 * 4 * protein + 0.05 * 4 * carbs }
        return energy.map { 0.05 * $0 }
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
/// counts, per nutrient, the entries that had no value for it.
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
                } else {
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
