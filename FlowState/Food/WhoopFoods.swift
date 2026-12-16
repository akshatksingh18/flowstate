import Foundation

/// Saved foods from the WHOOP app's database export (its `food_def` table), as foods for My foods.
/// Only the food list comes across, with calories, protein, carbs, fat and fibre per 100 g or
/// 100 ml; WHOOP's saved meals, diary and other nutrients stay behind.
enum WhoopFoods {
    struct Plan: Equatable {
        /// The foods to add, A–Z.
        var add: [Food]
        /// Already in My foods, or in the file twice, by name and brand.
        var alreadyThere: Int
        /// Without a name or any of the five nutrients.
        var unusable: Int
    }

    static func plan(_ rows: [WhoopFoodFile.Row], existing: [Food], now: Date = .now) -> Plan {
        var seen = Set(existing.map { matchKey(name: $0.name, brand: $0.brand) })
        var add: [Food] = []
        var alreadyThere = 0
        var unusable = 0
        for row in rows {
            guard let food = food(row, now: now) else {
                unusable += 1
                continue
            }
            guard seen.insert(matchKey(name: food.name, brand: food.brand)).inserted else {
                alreadyThere += 1
                continue
            }
            add.append(food)
        }
        add.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return Plan(add: add, alreadyThere: alreadyThere, unusable: unusable)
    }

    /// The food for one row, or nil when it has no name or none of the five nutrients.
    static func food(_ row: WhoopFoodFile.Row, now: Date = .now) -> Food? {
        let name = tidy(row.name)
        let nutrients = Nutrients(energy: amount(row.energy), protein: amount(row.protein), carbs: amount(row.carbs),
                                  fat: amount(row.fat), fiber: amount(row.fiber))
        guard !name.isEmpty, nutrients != .unknown else { return nil }
        let barcode = row.source == "barcode" && isBarcode(row.key) ? row.key : nil
        return Food(name: name, brand: tidy(row.brand), category: tidy(row.category), barcode: barcode,
                    unit: row.unit.lowercased() == "ml" ? .milliliter : .gram, nutrientsPerBase: nutrients,
                    servingAmount: amount(row.servingAmount).flatMap { $0 > 0 ? $0 : nil },
                    servingLabel: tidy(row.servingLabel), source: barcode == nil ? .label : .barcode,
                    createdAt: row.createdAt ?? now)
    }

    /// Name and brand, case and spacing ignored.
    static func matchKey(name: String, brand: String) -> String {
        "\(tidy(name).lowercased())|\(tidy(brand).lowercased())"
    }

    private static func tidy(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func amount(_ value: Double?) -> Double? {
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }

    private static func isBarcode(_ key: String) -> Bool {
        (8...14).contains(key.count) && key.allSatisfy(\.isASCII) && key.allSatisfy(\.isNumber)
    }
}
