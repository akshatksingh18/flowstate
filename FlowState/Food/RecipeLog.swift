import Foundation
import SwiftData

/// Saved recipes. Saving one also saves its food, so portions are logged like any food; portions
/// logged before keep the nutrients they were logged with.
@MainActor
struct RecipeLog {
    enum Failure: Error, Equatable {
        case noIngredients
        case invalidPortions
        /// The empty pot weighs as much as the full one, or more.
        case invalidWeight
    }

    let context: ModelContext

    private var store: RecordStore<Recipe> { RecordStore(context: context) }

    func recipes() throws -> [Recipe] {
        try store.all()
    }

    @discardableResult
    func save(_ recipe: Recipe) throws -> Recipe {
        var recipe = recipe
        recipe.name = recipe.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !recipe.name.isEmpty else { throw FoodLog.Failure.emptyName }
        guard !recipe.ingredients.isEmpty else { throw Failure.noIngredients }
        guard recipe.ingredients.allSatisfy({ $0.amount.isFinite && $0.amount > 0 }) else { throw FoodLog.Failure.invalidAmount }
        guard (1...Recipe.portionLimit).contains(recipe.portions) else { throw Failure.invalidPortions }
        if recipe.withPot != nil, recipe.cooked == nil { throw Failure.invalidWeight }
        let foods = RecordStore<Food>(context: context)
        var food = recipe.food
        if let old = try foods.value(recipe.foodID) {
            food = Food(id: old.id, name: recipe.name, brand: old.brand, category: old.category, barcode: old.barcode, unit: food.unit,
                        nutrientsPerBase: food.nutrientsPerBase, servingAmount: food.servingAmount, servingLabel: food.servingLabel,
                        source: old.source, createdAt: old.createdAt, favorite: old.favorite)
            if let before = try store.value(recipe.id), before.unit != recipe.unit {
                try convertMeals(recipe.foodID, by: recipe.portionAmount / before.portionAmount)
            }
        }
        try foods.save(food)
        try store.save(recipe)
        return recipe
    }

    /// Saved meals hold the dish in the unit it had.
    private func convertMeals(_ foodID: UUID, by factor: Double) throws {
        let meals = RecordStore<SavedMeal>(context: context)
        for var meal in try meals.all() where meal.items.contains(where: { $0.foodID == foodID }) {
            meal.items = meal.items.map { $0.foodID == foodID ? SavedMeal.Item(foodID: foodID, amount: $0.amount * factor) : $0 }
            try meals.save(meal)
        }
    }

    /// Portions that went without being logged.
    func take(_ portions: Double, from recipe: Recipe) throws {
        var recipe = recipe
        recipe.taken += portions
        try store.save(recipe)
    }

    func finish(_ recipe: Recipe, at date: Date) throws {
        var recipe = recipe
        recipe.finishedAt = date
        try store.save(recipe)
    }

    /// Puts a pot back as it was.
    func restore(_ recipe: Recipe) throws {
        try store.save(recipe)
    }
}
