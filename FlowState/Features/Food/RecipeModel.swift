import Foundation

/// What the recipe pages and the fridge say. Pure.
enum RecipeModel {
    /// "Recipe · 4 portions · 1,120 g cooked".
    static func sub(_ recipe: Recipe) -> String {
        var parts = ["Recipe", FoodModel.amount(Double(recipe.portions), .portion)]
        if let cooked = recipe.cooked { parts.append("\(Format.number(cooked)) g cooked") }
        return parts.joined(separator: " · ")
    }

    /// "1 portion · 280 g", as the add-food list offers a dish.
    static func oneLine(_ recipe: Recipe) -> String {
        ["1 portion", recipe.portionGrams.map { "\(Format.number($0)) g" }].compactMap { $0 }.joined(separator: " · ")
    }

    /// "214 kcal and 18 g protein per 100 g", or a portion; nil with nothing in it.
    static func result(_ recipe: Recipe, units: Units) -> String? {
        guard let energy = recipe.perBase.energy else { return nil }
        let protein = recipe.perBase.protein.map { " and \(Format.number($0)) g protein" } ?? ""
        return "\(units.energyText(energy)) \(units.energyName)\(protein) \(recipe.cooked == nil ? "a portion" : "per 100 g")"
    }

    /// "3 of 4 portions left · cooked yesterday".
    static func fridge(_ pot: Pot, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let left = Format.number(pot.left, digits: pot.left.rounded() == pot.left ? 0 : 1, locale: locale)
        let of = pot.recipe.portions == 1 ? "1 portion" : "\(pot.recipe.portions) portions"
        let today = Day(now, calendar: calendar)
        let cooked = Day(pot.recipe.cookedAt, calendar: calendar)
        let when = cooked == today ? "today" : FoodModel.dayName(cooked, today: today, calendar: calendar, locale: locale)
        return "\(left) of \(of) left · cooked \(when)"
    }

    /// The portion sheet's picks: half, one, one and a half, two.
    static func picks(_ recipe: Recipe) -> [AmountPick] {
        [(0.5, "½"), (1.0, "1"), (1.5, "1½"), (2.0, "2")].map { value, label in
            AmountPick(label: label, sub: recipe.portionGrams.map { "\(Format.number($0 * value)) g" } ?? "", amount: value)
        }
    }

    /// The typed amount said in the other unit, so switching between portions and grams keeps it; nil
    /// when there is nothing to convert.
    static func converted(_ text: String, toGrams: Bool, portion: Double, locale: Locale = .current) -> String? {
        guard let value = FoodForm.number(text, locale: locale), portion > 0 else { return nil }
        return FoodForm.amountText(toGrams ? value * portion : value / portion, locale: locale)
    }

    /// Why a recipe can't be saved yet; nil when it can.
    static func problem(name: String, ingredients: Int, isWeighed: Bool, cooked: Double?, isAsking: Bool) -> String? {
        if isAsking { return "Answer the question above, or clear it." }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give it a name." }
        if ingredients == 0 { return "Add what goes in." }
        if isWeighed, cooked == nil { return "Type the weight with the pot, more than the pot's own, or choose Just portions." }
        return nil
    }
}
