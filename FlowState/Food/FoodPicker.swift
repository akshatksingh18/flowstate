import Foundation

/// What the add-food list offers: foods usual for the meal, foods eaten recently, My foods and saved
/// meals, filtered by the search text; the quick amounts, the meal for the time of day, what one
/// visit to the list added, and earlier days' meals to copy. Pure.
enum FoodPicker {
    struct Recent: Equatable {
        let food: Food
        /// The amount last logged, in the food's unit.
        let amount: Double
        /// Logged into the meal on `usualDays` days or more.
        var usual = false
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
        /// What you call some foods.
        var words: [FoodWord] = []
        /// The foods that are dishes of yours.
        var recipes: [Recipe] = []
        /// Starred foods, by name, at the amount last logged; never repeated in `recent`.
        var favorites: [Recent] = []

        func recipe(_ food: Food) -> Recipe? { recipes.first { $0.foodID == food.id } }

        static let empty = Choices(recent: [], foods: [], meals: [], lastAmounts: [:])
    }

    /// A dish is offered by the portion, since the next pot's weighs something else than the last one's.
    static func choices(entries: [FoodEntry], foods: [Food], meals: [SavedMeal], slot: MealSlot? = nil, words: [FoodWord] = [],
                        recipes: [Recipe] = []) -> Choices {
        let units = Dictionary(foods.map { ($0.id, $0.unit) }, uniquingKeysWith: { first, _ in first })
        let dishes = Set(recipes.map(\.foodID))
        var last: [UUID: Double] = [:]
        for entry in entries.sorted(by: { $0.loggedAt < $1.loggedAt }) {
            if let id = entry.foodID, units[id] == entry.unit, !dishes.contains(id) { last[id] = entry.amount }
        }
        let recent = self.recent(entries, foods: foods.filter { !$0.isFavorite }, slot: slot).map { item in
            dishes.contains(item.food.id) ? Recent(food: item.food, amount: defaultAmount(item.food, last: nil), usual: item.usual) : item
        }
        let favorites = foods.filter(\.isFavorite)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .map { Recent(food: $0, amount: defaultAmount($0, last: dishes.contains($0.id) ? nil : last[$0.id])) }
        return Choices(recent: recent, foods: foods, meals: self.meals(meals, foods: foods), lastAmounts: last, words: words, recipes: recipes,
                       favorites: favorites)
    }

    /// One observation per meal date. Use the middle observed portion, never an invented serving.
    struct Portions: Equatable {
        let usual: Double
        let last: Double

        static func learn(_ entries: [FoodEntry], food: Food, slot: MealSlot, through day: Day,
                          preferences: Preferences) -> Self? {
            let start = day.adding(days: -55)
            var latest: [Day: FoodEntry] = [:]
            for item in entries where item.foodID == food.id && item.unit == food.unit && item.slot == slot
                && item.amount.isFinite && item.amount > 0 && item.day >= start && item.day <= day {
                guard !preferences.partial(item.day), preferences.style(on: item.day) != .gentle else { continue }
                if let saved = latest[item.day], saved.loggedAt >= item.loggedAt { continue }
                latest[item.day] = item
            }
            guard latest.count >= 3, let mostRecent = latest.keys.max(), let last = latest[mostRecent] else { return nil }
            let sorted = latest.values.map(\.amount).sorted()
            return Self(usual: sorted[(sorted.count - 1) / 2], last: last.amount)
        }
    }

    static let recentLimit = 8
    static let recentDays = 14
    /// The days a food needs in a meal, of the recent ones, to count as usual there.
    static let usualDays = 2

    /// Foods still in My foods, one line per food: those usual for `slot` first, the most frequent
    /// leading, then the newest entries.
    static func recent(_ entries: [FoodEntry], foods: [Food], slot: MealSlot? = nil, limit: Int = recentLimit) -> [Recent] {
        let byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var days: [UUID: Set<Day>] = [:]
        for entry in entries where slot != nil && entry.slot == slot {
            if let id = entry.foodID { days[id, default: []].insert(entry.day) }
        }
        var seen: Set<UUID> = []
        var result: [Recent] = []
        for entry in entries.sorted(by: { $0.loggedAt > $1.loggedAt }) {
            guard let id = entry.foodID, let food = byID[id], seen.insert(id).inserted else { continue }
            let amount = entry.unit == food.unit ? entry.amount : defaultAmount(food, last: nil)
            result.append(Recent(food: food, amount: amount, usual: (days[id]?.count ?? 0) >= usualDays))
        }
        let usual = result.enumerated().filter { $0.element.usual }.sorted { a, b in
            let counts = (days[a.element.food.id]?.count ?? 0, days[b.element.food.id]?.count ?? 0)
            return counts.0 == counts.1 ? a.offset < b.offset : counts.0 > counts.1
        }
        .map { $0.element }
        return Array((usual + result.filter { !$0.usual }).prefix(limit))
    }

    /// The new list with the lines already on screen left in their order, so a row doesn't move as
    /// it's tapped; foods new to the list come after them.
    static func keepingOrder(_ new: [Recent], of shown: [Recent]) -> [Recent] {
        let places = Dictionary(shown.enumerated().map { ($0.element.food.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
        let usual = Dictionary(shown.map { ($0.food.id, $0.usual) }, uniquingKeysWith: { first, _ in first })
        let kept = new.filter { places[$0.food.id] != nil }
            .sorted { (places[$0.food.id] ?? 0) < (places[$1.food.id] ?? 0) }
            .map { Recent(food: $0.food, amount: $0.amount, usual: usual[$0.food.id] ?? $0.usual) }
        return kept + new.filter { places[$0.food.id] == nil }.map { Recent(food: $0.food, amount: $0.amount) }
    }

    /// What one visit to the add-food list put in the day's diary.
    struct Added: Equatable {
        let entries: [FoodEntry]
        let nutrients: Nutrients

        var count: Int { entries.count }

        /// What the last tap added: one food, or a saved meal's foods together.
        var latest: [FoodEntry] {
            guard let time = entries.map(\.loggedAt).max() else { return [] }
            return entries.filter { $0.loggedAt == time }
        }

        /// Times the food was added by itself.
        func times(_ food: Food) -> Int {
            entries.filter { $0.foodID == food.id && $0.group.isEmpty }.count
        }

        /// Times the saved meal was added.
        func times(_ meal: SavedMeal) -> Int {
            Set(entries.filter { $0.group == meal.name }.map(\.loggedAt)).count
        }

        static let none = Added(entries: [], nutrients: Nutrients())
    }

    /// The day's entries that weren't there when the list opened.
    static func added(_ entries: [FoodEntry], before: Set<UUID>) -> Added {
        let new = entries.filter { !before.contains($0.id) }
        return Added(entries: new, nutrients: NutrientTotals(new.map(\.nutrients)).total)
    }

    /// One earlier day's food in a meal.
    struct PastMeal: Equatable {
        let day: Day
        let entries: [FoodEntry]
    }

    /// The days before `day` with food in the meal, newest first.
    static func pastMeals(_ entries: [FoodEntry], slot: MealSlot, before day: Day) -> [PastMeal] {
        Dictionary(grouping: entries.filter { $0.slot == slot && $0.day < day }, by: \.day)
            .map { PastMeal(day: $0.key, entries: $0.value.sorted { $0.eatenAt < $1.eatenAt }) }
            .sorted { $0.day > $1.day }
    }

    /// Everything logged on one earlier day.
    struct PastDay: Equatable {
        let day: Day
        let entries: [FoodEntry]

        var nutrients: Nutrients { NutrientTotals(entries.map(\.nutrients)).total }
    }

    /// The days before `day` with food, newest first.
    static func pastDays(_ entries: [FoodEntry], before day: Day) -> [PastDay] {
        Dictionary(grouping: entries.filter { $0.day < day }, by: \.day)
            .map { PastDay(day: $0.key, entries: $0.value.sorted { $0.eatenAt < $1.eatenAt }) }
            .sorted { $0.day > $1.day }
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

    /// The nutrition reference shown in food lists. Prefer the labelled serving when known.
    static func labelAmount(_ food: Food) -> Double {
        food.servingAmount.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            ?? food.ownUnits.first?.amount ?? food.unit.baseAmount
    }

    /// A weight or volume without any known serving or previous portion needs an entered amount.
    static func loggingAmount(_ food: Food, last: Double?) -> Double? {
        if let last, last.isFinite, last > 0 { return last }
        if let serving = food.servingAmount, serving.isFinite, serving > 0 { return serving }
        if let own = food.ownUnits.first { return own.amount }
        return food.unit == .piece || food.unit == .portion ? 1 : nil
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

    /// The saved meal's items from a slot's entries; entries whose food was deleted, or is measured
    /// another way now, are left out.
    static func mealItems(_ entries: [FoodEntry], foods: [Food]) -> [SavedMeal.Item] {
        let units = Dictionary(foods.map { ($0.id, $0.unit) }, uniquingKeysWith: { first, _ in first })
        return entries.sorted { $0.eatenAt < $1.eatenAt }.compactMap { entry in
            entry.foodID.flatMap { units[$0] == entry.unit ? SavedMeal.Item(foodID: $0, amount: entry.amount) : nil }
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
