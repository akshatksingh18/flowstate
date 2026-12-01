import Foundation

/// A dish cooked from your foods. It is one of My foods (`foodID`), so it is logged like any other;
/// this holds what went in, how it was measured, and the pot it last made. Pure.
struct Recipe: StoredValue {
    static let kind = "recipe"

    /// An ingredient with its nutrients as they were when it was added.
    struct Ingredient: Codable, Equatable {
        var foodID: UUID?
        var name: String
        var amount: Double
        var unit: FoodUnit
        var nutrients: Nutrients

        init(foodID: UUID?, name: String, amount: Double, unit: FoodUnit, nutrients: Nutrients) {
            self.foodID = foodID
            self.name = name
            self.amount = amount
            self.unit = unit
            self.nutrients = nutrients
        }

        init(_ food: Food, amount: Double) {
            self.init(foodID: food.id, name: food.name, amount: amount, unit: food.unit, nutrients: food.nutrients(amount: amount))
        }

        func with(amount new: Double) -> Ingredient {
            var copy = self
            copy.amount = new
            copy.nutrients = amount > 0 ? nutrients.scaled(by: new / amount) : nutrients
            return copy
        }
    }

    let id: UUID
    var foodID: UUID
    var name: String
    var ingredients: [Ingredient]
    var portions: Int
    /// Grams on the scale with the pot, and of the empty pot; nil when it wasn't weighed.
    var withPot: Double?
    var pot: Double?
    var cookedAt: Date
    /// Portions of this pot that went without being logged.
    var taken: Double
    var finishedAt: Date?

    var date: Date { cookedAt }

    static let portionLimit = 20
    /// Days a pot is shown after it was cooked.
    static let potDays = 4
    /// Less than this many portions left counts as none.
    static let leastLeft = 0.05

    /// Grams of cooked food; nil when it wasn't weighed or the pot weighs more.
    var cooked: Double? {
        guard let withPot, withPot > 0 else { return nil }
        let grams = withPot - (pot ?? 0)
        return grams > 0 ? grams : nil
    }

    /// Everything that went in. A nutrient one ingredient doesn't give stays unknown.
    var total: Nutrients { Self.total(ingredients) }

    static func total(_ ingredients: [Ingredient]) -> Nutrients {
        let totals = NutrientTotals(ingredients.map(\.nutrients))
        var total = totals.total
        for nutrient in Nutrient.allCases where !totals.isComplete(nutrient) { total[nutrient] = nil }
        return total
    }

    /// Grams of one portion; nil when it wasn't weighed.
    var portionGrams: Double? { cooked.map { $0 / Double(portions) } }

    /// One portion in the food's unit.
    var portionAmount: Double { portionGrams ?? 1 }

    var portion: Nutrients { total.scaled(by: 1 / Double(portions)) }

    var unit: FoodUnit { cooked == nil ? .portion : .gram }

    /// Nutrients per 100 g cooked, or per portion when it wasn't weighed.
    var perBase: Nutrients {
        guard let cooked else { return portion }
        return total.scaled(by: unit.baseAmount / cooked)
    }

    /// The dish as one of My foods.
    var food: Food {
        Food(id: foodID, name: name, unit: unit, nutrientsPerBase: perBase, servingAmount: portionAmount, servingLabel: "1 portion",
             createdAt: cookedAt)
    }

    /// The same dish cooked again now: the same ingredients and pot, a new weight and a full pot.
    func cookedAgain(now: Date) -> Recipe {
        var copy = self
        copy.withPot = nil
        copy.cookedAt = now
        copy.taken = 0
        copy.finishedAt = nil
        return copy
    }

    // MARK: The pot

    /// Portions of this pot still there, counting what was logged since it was cooked.
    func left(_ entries: [FoodEntry]) -> Double {
        let eaten = entries.filter { $0.foodID == foodID && $0.loggedAt >= cookedAt }.map(portions(in:)).reduce(0, +)
        return max(0, Double(portions) - taken - eaten)
    }

    /// An entry logged before the dish changed between grams and portions counts by its calories.
    private func portions(in entry: FoodEntry) -> Double {
        if entry.unit == unit { return entry.amount / portionAmount }
        guard let eaten = entry.nutrients.energy, let one = portion.energy, one > 0 else { return 0 }
        return eaten / one
    }

    /// Whether the pot is still worth showing: food left, not finished, at most `potDays` days old.
    func isInFridge(left: Double, now: Date, calendar: Calendar = .current) -> Bool {
        guard finishedAt == nil, left >= Self.leastLeft, cookedAt <= now else { return false }
        let last = Day(cookedAt, calendar: calendar).adding(days: Self.potDays - 1, calendar: calendar)
        return Day(now, calendar: calendar) <= last
    }
}

/// A cooked dish with portions left.
struct Pot: Equatable {
    let recipe: Recipe
    let food: Food
    let left: Double

    /// What + logs: one portion, or the rest when less is left.
    var nextPortions: Double { min(1, left) }
    var nextAmount: Double { nextPortions * recipe.portionAmount }
    var next: Nutrients { food.nutrients(amount: nextAmount) }

    /// The pots still in the fridge, the newest first.
    static func all(_ recipes: [Recipe], foods: [Food], entries: [FoodEntry], now: Date, calendar: Calendar = .current) -> [Pot] {
        recipes.sorted { $0.cookedAt > $1.cookedAt }.compactMap { recipe in
            guard let food = foods.first(where: { $0.id == recipe.foodID }) else { return nil }
            let left = recipe.left(entries)
            return recipe.isInFridge(left: left, now: now, calendar: calendar) ? Pot(recipe: recipe, food: food, left: left) : nil
        }
    }
}

/// Hashed by ID, so a recipe can be a navigation value; equality still compares every field.
extension Recipe: Hashable {
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
