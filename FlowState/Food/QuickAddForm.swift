import Foundation

/// The quick-add form's rules: calories required, protein, carbs and fat optional, blank staying
/// unknown, and the calories the typed macros make for a check. Pure.
enum QuickAddForm {
    /// The fields in order, with their labels; calories in the energy unit, the rest in grams.
    static let fields: [(Nutrient, String)] = FoodForm.nutrientFields.filter { $0.0 != .fiber }

    /// The typed fields as nutrients; nil until calories are a number above zero.
    static func nutrients(_ fields: [Nutrient: String], units: Units = Units(), locale: Locale = .current) -> Nutrients? {
        guard problems(fields, locale: locale).isEmpty else { return nil }
        let nutrients = FoodForm.nutrients(fields.filter { key, _ in self.fields.contains { $0.0 == key } }, units: units, locale: locale)
        guard let energy = nutrients.energy, energy > 0 else { return nil }
        return nutrients
    }

    /// What stops the form, in words; empty when it can be logged.
    static func problems(_ fields: [Nutrient: String], locale: Locale = .current) -> [String] {
        var result = self.fields.filter { !FoodForm.isValid(fields[$0.0] ?? "", locale: locale) }.map { "\($0.1) isn't a number." }
        if result.isEmpty, (FoodForm.number(fields[.energy] ?? "", locale: locale) ?? 0) <= 0 {
            result.append("Type the calories.")
        }
        return result
    }

    /// kcal from a search typed as only an energy ("450", "450 kcal", "1900 kJ"), offered as a quick
    /// add; nil for anything else, which stays a search or a meal. A bare number is in the energy unit.
    static func typedEnergy(_ text: String, units: Units = Units(), locale: Locale = .current) -> Double? {
        let words = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        // "kcal" before "cal", which it ends with.
        let unit = ["kcal", "calories", "cals", "cal", "kj"].first { words.hasSuffix($0) }
        let digits = String(words.dropLast(unit?.count ?? 0)).trimmingCharacters(in: .whitespaces)
        guard let first = digits.first, first.isASCII, first.isNumber,
              digits.allSatisfy({ ($0.isASCII && $0.isNumber) || $0 == "." || $0 == "," }),
              let value = FoodForm.number(digits, locale: locale), value > 0 else { return nil }
        switch unit {
        case nil: return units.energy.kilocalories(value)
        case "kj": return value / Preferences.EnergyUnit.kilojoulesPerKilocalorie
        default: return value
        }
    }

    /// "Protein, carbs and fat make about 540 kcal." once a macro is typed, so a label's numbers can
    /// be checked against its calories; nil without one.
    static func macroNote(_ fields: [Nutrient: String], units: Units = Units(), locale: Locale = .current) -> String? {
        let grams = Nutrients(protein: FoodForm.number(fields[.protein] ?? "", locale: locale),
                              carbs: FoodForm.number(fields[.carbs] ?? "", locale: locale),
                              fat: FoodForm.number(fields[.fat] ?? "", locale: locale))
        guard let kilocalories = FoodForm.macroEnergy(grams) else { return nil }
        return "Protein, carbs and fat make about \(units.energyText(kilocalories)) \(units.energyName)."
    }
}
