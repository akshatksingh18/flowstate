import Foundation

/// Saved foods from the WHOOP app's database export (its `food_def` table), as foods for My foods.
/// Only the food list comes across, with calories, protein, carbs, fat and fibre; WHOOP's saved
/// meals, diary and other nutrients stay behind.
///
/// WHOOP stores each nutrient per 100 of the food's unit. That unit is g, ml or a name of its own
/// ("link", "scoop"), so a sausage at 110 kcal a link is stored as 11,000 per 100 links. A named
/// unit becomes a piece here, with the nutrients of one and the unit's name as its serving. WHOOP's
/// measures ("1 scoop = 29 g", "1 link = 71 g") become the serving, so a food pre-fills the amount
/// it was logged in there.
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
        let unit = Self.unit(row.unit)
        let scale = unit == .piece ? 0.01 : 1
        func perBase(_ value: Double?) -> Double? { amount(value).map { $0 * scale } }
        let nutrients = Nutrients(energy: perBase(row.energy), protein: perBase(row.protein), carbs: perBase(row.carbs),
                                  fat: perBase(row.fat), fiber: perBase(row.fiber))
        guard !name.isEmpty, nutrients != .unknown else { return nil }
        let barcode = row.source == "barcode" && isBarcode(row.key) ? row.key : nil
        let serving = serving(row, unit: unit)
        return Food(name: name, brand: tidy(row.brand), category: tidy(row.category), barcode: barcode,
                    unit: unit, nutrientsPerBase: nutrients, servingAmount: serving.amount,
                    servingLabel: serving.label, source: barcode == nil ? .label : .barcode,
                    createdAt: row.createdAt ?? now)
    }

    /// One of WHOOP's measures: one `label` is `amount` of the food's unit; `count` is how many the
    /// label listed ("6 pieces = 85 g" is a piece of 85/6 g, count 6).
    struct Measure: Equatable {
        var label: String
        var amount: Double
        var count: Double
    }

    /// The measures in `json`, as WHOOP reads them: at most two, each named with a positive amount.
    static func measures(_ json: String) -> [Measure] {
        guard let data = json.data(using: .utf8),
              let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        let found = list.compactMap { item -> Measure? in
            guard let label = (item["l"] as? String).map(tidy), !label.isEmpty,
                  let amount = (item["a"] as? NSNumber)?.doubleValue, amount.isFinite, amount > 0 else { return nil }
            let count = (item["n"] as? NSNumber)?.doubleValue ?? 1
            return Measure(label: label, amount: amount, count: count.isFinite && count > 0 ? count : 1)
        }
        return Array(found.prefix(2))
    }

    /// The serving FlowState pre-fills, in the food's unit. A piece is one of WHOOP's own unit, with its
    /// weight when WHOOP knew it ("1 link (71 g)"). A food by weight takes its first named measure
    /// ("1 scoop", 29 g), then WHOOP's own serving.
    static func serving(_ row: WhoopFoodFile.Row, unit: FoodUnit) -> (amount: Double?, label: String) {
        let label = tidy(row.servingLabel)
        let measures = measures(row.measures)
        if unit == .piece {
            let weight = measures.first { [.gram, .milliliter].contains(Self.unit($0.label)) }
            let weighs = weight.map { " (\(short(1 / $0.amount)) \(Self.unit($0.label) == .gram ? "g" : "ml"))" } ?? ""
            return (1, label.isEmpty ? "1 \(tidy(row.unit))\(weighs)" : label)
        }
        if let measure = measures.first(where: { Self.unit($0.label) == .piece }) {
            return (measure.amount * measure.count, label.isEmpty ? portion(measure.count, measure.label) : label)
        }
        return (amount(row.servingAmount).flatMap { $0 > 0 ? $0 : nil }, label)
    }

    /// "1 scoop", "6 pieces".
    private static func portion(_ count: Double, _ name: String) -> String {
        count == 1 || name.hasSuffix("s") ? "\(short(count)) \(name)" : "\(short(count)) \(name)s"
    }

    // MARK: Words

    /// "142 saved foods in this file".
    static func title(_ plan: Plan) -> String {
        let total = plan.add.count + plan.alreadyThere + plan.unusable
        return "\(count(total, "saved food")) in this file"
    }

    /// What is skipped and why, or nil when nothing is.
    static func skipped(_ plan: Plan) -> String? {
        var parts: [String] = []
        if plan.alreadyThere > 0 {
            parts.append("\(plan.alreadyThere) \(plan.alreadyThere == 1 ? "is" : "are") already in My foods by name and brand, so skipped.")
        }
        if plan.unusable > 0 {
            parts.append("\(plan.unusable) without a name or any of the five nutrients \(plan.unusable == 1 ? "is" : "are") left out.")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// "Add 133 foods".
    static func button(_ plan: Plan) -> String { "Add \(count(plan.add.count, "food"))" }

    /// "Added 133 foods to My foods. 9 were already there."
    static func added(_ plan: Plan) -> String {
        let there = plan.alreadyThere == 0 ? "" : " \(plan.alreadyThere) \(plan.alreadyThere == 1 ? "was" : "were") already there."
        return "Added \(count(plan.add.count, "food")) to My foods.\(there)"
    }

    /// g and ml (and an empty unit, from before WHOOP had units) stay as they are; any other name
    /// is a piece.
    static func unit(_ name: String) -> FoodUnit {
        switch tidy(name).lowercased() {
        case "", "g", "gram", "grams": .gram
        case "ml", "millilitre", "milliliter", "millilitres", "milliliters": .milliliter
        default: .piece
        }
    }

    /// "Fage · Dairy · P 10.3 C 3.6 F 0.2 Fi 0 per 100 g"; "P 13 C 1 F 6 per link".
    static func line(_ food: Food) -> String {
        let n = food.nutrientsPerBase
        let macros = [("P", n.protein), ("C", n.carbs), ("F", n.fat), ("Fi", n.fiber)]
            .compactMap { letter, value in value.map { "\(letter) \(short($0))" } }
        let per = switch food.unit {
        case .gram: "per 100 g"
        case .milliliter: "per 100 ml"
        case .piece, .portion:
            food.servingAmount == 1 && food.servingLabel.hasPrefix("1 ")
                ? "per \(food.servingLabel.dropFirst(2))" : "per piece"
        }
        let tail = macros.isEmpty ? per : "\(macros.joined(separator: " ")) \(per)"
        return ([food.brand, food.category].filter { !$0.isEmpty } + [tail]).joined(separator: " · ")
    }

    private static func count(_ number: Int, _ noun: String) -> String {
        "\(number) \(noun)\(number == 1 ? "" : "s")"
    }

    private static func short(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(rounded)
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
