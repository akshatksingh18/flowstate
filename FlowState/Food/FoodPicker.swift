import Foundation

/// What the add-food search offers: foods eaten recently, My foods and saved meals, filtered by
/// the search text, plus the quick amounts and the meal for the time of day. Pure.
enum FoodPicker {
    struct Recent: Equatable {
        let food: Food
        /// The amount last logged, in the food's unit.
        let amount: Double
    }

    struct Meal: Equatable {
        let meal: SavedMeal
        let nutrients: Nutrients
    }

    /// Everything the add-food list offers, loaded once per sheet.
    struct Choices: Equatable {
        var recent: [Recent]
        var foods: [Food]
        var meals: [Meal]
        /// The newest logged amount of each food, from the recent entries.
        var lastAmounts: [UUID: Double]

        static let empty = Choices(recent: [], foods: [], meals: [], lastAmounts: [:])
    }

    static func choices(entries: [FoodEntry], foods: [Food], meals: [SavedMeal]) -> Choices {
        var last: [UUID: Double] = [:]
        for entry in entries.sorted(by: { $0.loggedAt < $1.loggedAt }) {
            if let id = entry.foodID { last[id] = entry.amount }
        }
        return Choices(recent: recent(entries, foods: foods), foods: foods, meals: self.meals(meals, foods: foods), lastAmounts: last)
    }

    static let recentLimit = 8
    static let recentDays = 14

    /// Foods still in My foods, newest entry first, one line per food.
    static func recent(_ entries: [FoodEntry], foods: [Food], limit: Int = recentLimit) -> [Recent] {
        let byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen: Set<UUID> = []
        var result: [Recent] = []
        for entry in entries.sorted(by: { $0.loggedAt > $1.loggedAt }) {
            guard let id = entry.foodID, let food = byID[id], seen.insert(id).inserted else { continue }
            result.append(Recent(food: food, amount: entry.amount))
            if result.count == limit { break }
        }
        return result
    }

    /// Case- and accent-insensitive; every word of the query must appear in the name or brand.
    static func matches(_ query: String, _ texts: String...) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let haystack = texts.joined(separator: " ")
        return words.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    static func meals(_ meals: [SavedMeal], foods: [Food]) -> [Meal] {
        let byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return meals.map { meal in
            Meal(meal: meal, nutrients: NutrientTotals(meal.items.compactMap { byID[$0.foodID]?.nutrients(amount: $0.amount) }).total)
        }
    }

    /// Up to three amounts to tap: the pack serving, the amount last time, and one base amount.
    static func quickAmounts(_ food: Food, last: Double?) -> [Double] {
        var amounts: [Double] = []
        for amount in [food.servingAmount, last, food.unit.baseAmount].compactMap({ $0 }) where amount > 0 && !amounts.contains(amount) {
            amounts.append(amount)
        }
        return Array(amounts.prefix(3))
    }

    /// The first amount offered: last time's, else the serving, else one base amount.
    static func defaultAmount(_ food: Food, last: Double?) -> Double {
        last ?? food.servingAmount ?? food.unit.baseAmount
    }

    /// Breakfast before 11:00, lunch before 16:00, dinner before 21:00, a snack otherwise.
    static func slot(at date: Date, calendar: Calendar = .current) -> MealSlot {
        switch calendar.component(.hour, from: date) {
        case 4..<11: .breakfast
        case 11..<16: .lunch
        case 16..<21: .dinner
        default: .snack
        }
    }

    /// The saved meal's items from a slot's entries; entries whose food was deleted are left out.
    static func mealItems(_ entries: [FoodEntry], foods: [Food]) -> [SavedMeal.Item] {
        let known = Set(foods.map(\.id))
        return entries.sorted { $0.eatenAt < $1.eatenAt }.compactMap { entry in
            entry.foodID.flatMap { known.contains($0) ? SavedMeal.Item(foodID: $0, amount: entry.amount) : nil }
        }
    }
}

/// Hashed by ID, so a food or meal can be a navigation value; equality still compares every field.
extension Food: Hashable {
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension SavedMeal: Hashable {
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension FoodEntry: Hashable {
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension MealSlot {
    var title: String { rawValue.capitalized }
}
