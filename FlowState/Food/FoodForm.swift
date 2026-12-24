import Foundation

/// The rules behind the food forms (new food, amount, goal): number fields, blank-means-unknown
/// nutrients and the macro energy check. Pure.
enum FoodForm {
    /// The quantity described by the numbers on a label. Stored nutrients remain per base unit.
    enum LabelBasis: String, CaseIterable, Hashable {
        case serving, standard

        func amount(unit: FoodUnit, serving: Double?) -> Double? {
            switch self {
            case .serving: serving.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            case .standard: unit.baseAmount
            }
        }
    }

    static func labelValues(_ stored: Nutrients, unit: FoodUnit, amount: Double) -> Nutrients {
        stored.scaled(by: amount / unit.baseAmount)
    }

    static func storedValues(_ label: Nutrients, unit: FoodUnit, amount: Double?) -> Nutrients? {
        guard let amount, amount.isFinite, amount > 0 else { return nil }
        let values = label.scaled(by: unit.baseAmount / amount)
        guard Nutrient.allCases.allSatisfy({ values[$0]?.isFinite ?? true }) else { return nil }
        return values
    }

    enum Problem: Equatable {
        case noName
        case noCalories
        case badNumber(String)
    }

    /// The goal's fields in order, with their labels. Calories are typed in the energy unit,
    /// the rest in grams.
    static let nutrientFields: [(Nutrient, String)] = [
        (.energy, "Calories"), (.protein, "Protein"), (.carbs, "Carbs"), (.fat, "Fat"), (.fiber, "Fibre"),
    ]

    /// A food's fields: the goal's, then caffeine in mg, which has no goal.
    static let foodFields: [(Nutrient, String)] = nutrientFields + [(.caffeine, "Caffeine")]

    /// The unit beside a field.
    static func unitName(_ nutrient: Nutrient, units: Units = Units()) -> String {
        switch nutrient {
        case .energy: units.energyName
        case .caffeine: "mg"
        default: "g"
        }
    }

    /// A typed number: blank is nil; the locale's decimal mark or a point both work; negative or
    /// unreadable text is nil.
    static func number(_ text: String, locale: Locale = .current) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        let value = formatter.number(from: trimmed)?.doubleValue ?? Double(trimmed.replacingOccurrences(of: ",", with: "."))
        guard let value, value.isFinite, value >= 0 else { return nil }
        return value
    }

    /// True when the text is blank or a valid number, so the form can mark a bad field.
    static func isValid(_ text: String, locale: Locale = .current) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || number(text, locale: locale) != nil
    }

    /// A value as a field shows it: up to one decimal, no grouping; nil is blank.
    static func text(_ value: Double?, locale: Locale = .current) -> String {
        guard let value else { return "" }
        return value.formatted(.number.precision(.fractionLength(0...1)).grouping(.never).locale(locale))
    }

    /// Portion and measure fields keep fractional amounts such as 1.25 scoops.
    static func amountText(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(locale))
    }

    /// Typed fields to nutrients. Unchanged fields retain their exact prefilled values.
    static func nutrients(
        _ fields: [Nutrient: String], units: Units = Units(), prefill: Nutrients? = nil, locale: Locale = .current
    ) -> Nutrients {
        var result = Nutrients()
        let originals = prefill.map { Self.fields($0, units: units, locale: locale) }
        for nutrient in Nutrient.allCases {
            if let original = prefill?[nutrient], fields[nutrient] == originals?[nutrient] {
                result[nutrient] = original
            } else {
                let value = fields[nutrient].flatMap { number($0, locale: locale) }
                result[nutrient] = nutrient == .energy ? value.map(units.energy.kilocalories) : value
            }
        }
        return result
    }

    static func fields(_ nutrients: Nutrients, units: Units = Units(), locale: Locale = .current) -> [Nutrient: String] {
        var result = Dictionary(uniqueKeysWithValues: Nutrient.allCases.map { ($0, text(nutrients[$0], locale: locale)) })
        result[.energy] = energyText(nutrients.energy, units, locale: locale)
        return result
    }

    private static func energyText(_ kilocalories: Double?, _ units: Units, locale: Locale) -> String {
        text(kilocalories.map(units.energy.value(fromKilocalories:)), locale: locale)
    }

    /// The new-food form's checks: a name, calories, and every filled field a number.
    static func problems(name: String, fields: [Nutrient: String], others: [(label: String, text: String)] = [], locale: Locale = .current) -> [Problem] {
        var problems: [Problem] = []
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { problems.append(.noName) }
        for (nutrient, label) in foodFields where !isValid(fields[nutrient] ?? "", locale: locale) {
            problems.append(.badNumber(label))
        }
        if number(fields[.energy] ?? "", locale: locale) == nil, isValid(fields[.energy] ?? "", locale: locale) {
            problems.append(.noCalories)
        }
        for other in others where !isValid(other.text, locale: locale) { problems.append(.badNumber(other.label)) }
        return problems
    }

    /// kcal from the gram targets at 4 / 4 / 9 kcal per g of protein, carbs and fat; blank
    /// targets are skipped; nil when none is set.
    static func macroEnergy(_ targets: Nutrients) -> Double? {
        let parts = [targets.protein.map { 4 * $0 }, targets.carbs.map { 4 * $0 }, targets.fat.map { 9 * $0 }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.reduce(0, +)
    }

    /// Which of protein, carbs and fat have a target, as said in a sentence.
    static func energyMacros(_ targets: Nutrients) -> [String] {
        [(targets.protein, "protein"), (targets.carbs, "carbs"), (targets.fat, "fat")].compactMap { $0 == nil ? nil : $1 }
    }

    /// What is left of the goal after `eaten`: kcal and protein, each nil without a target.
    static func left(goal: Nutrients?, eaten: Nutrients) -> (kcal: Double?, protein: Double?) {
        (goal?.energy.map { $0 - (eaten.energy ?? 0) }, goal?.protein.map { $0 - (eaten.protein ?? 0) })
    }
}
