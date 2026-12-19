import Foundation

/// Meals typed as a sentence, recipes, the pots they leave, and foods brought in from WHOOP.
extension ScreenData {
    /// What a WHOOP database export would add to My foods; throws when the file can't be read.
    func whoopFoodPlan(_ url: URL) throws -> WhoopFoods.Plan {
        let rows = try WhoopFoodFile.rows(at: url)
        guard let foods = read("My foods", { try FoodLog(context: $0).foods() }) else {
            throw WhoopFoodFile.Failure.unreadable("My foods didn't open.")
        }
        return WhoopFoods.plan(rows, existing: foods)
    }

    /// Adds foods to My foods.
    func addFoods(_ foods: [Food]) -> Bool {
        write("Adding \(foods.count) foods") { context in
            let log = FoodLog(context: context)
            for food in foods { try log.save(food) }
        }
    }

    func log(_ reading: MealSentence.Reading, slot: MealSlot, on day: Day, draft: MealDraft? = nil) -> [FoodEntry]? {
        made("Logging the meal") { try FoodLog(context: $0).log(reading, slot: reading.slot ?? slot, on: day, draft: draft) }
    }

    func mealDrafts() -> [MealDraft] {
        read("Meal drafts") { try RecordStore<MealDraft>(context: $0).all().sorted { $0.date > $1.date } } ?? []
    }

    func saveDraft(_ draft: MealDraft, replacing original: MealDraft? = nil) -> Bool {
        write("Saving the draft") { context in
            let store = RecordStore<MealDraft>(context: context)
            guard try store.value(draft.id) == original else { throw CocoaError(.fileReadNoSuchFile) }
            try store.save(draft)
        }
    }

    func discardDraft(_ id: UUID) {
        write("Discarding the draft") { try RecordStore<MealDraft>(context: $0).delete(id) }
    }

    /// Logs typed calories and macros without a saved food.
    func quickAdd(_ nutrients: Nutrients, name: String, slot: MealSlot, on day: Day) -> FoodEntry? {
        made("Adding the calories") { try FoodLog(context: $0).quickAdd(nutrients, name: name, slot: slot, on: day) }
    }

    /// Remembers that `word` means this food.
    @discardableResult
    func remember(_ word: String, as food: Food) -> Bool {
        made("Remembering “\(word)”") { try FoodLog(context: $0).remember(word, as: food.id) } != nil
    }

    /// The empty pot of the dish cooked last, offered for the next one.
    func lastPot() -> Double? {
        recipes().filter { $0.pot != nil }.max { $0.cookedAt < $1.cookedAt }?.pot
    }

    func recipes() -> [Recipe] {
        read("Recipes") { try RecipeLog(context: $0).recipes() } ?? []
    }

    func save(_ recipe: Recipe) -> Recipe? {
        made("Saving \(recipe.name)") { try RecipeLog(context: $0).save(recipe) }
    }

    /// The cooked dishes with portions left.
    func pots(now: Date, calendar: Calendar = .current) -> [Pot] {
        read("The fridge") { context in
            let log = FoodLog(context: context, calendar: calendar)
            return Pot.all(try RecipeLog(context: context).recipes(), foods: try log.foods(),
                           entries: try log.entries(endingOn: Day(now, calendar: calendar), days: FoodPicker.recentDays), now: now, calendar: calendar)
        } ?? []
    }

    /// Logs the pot's next portion.
    func log(_ pot: Pot, slot: MealSlot, on day: Day) -> [FoodEntry]? {
        made("Logging \(pot.food.name)") { [try FoodLog(context: $0).log(pot.food, amount: pot.nextAmount, slot: slot, on: day)] }
    }

    /// Someone else ate one.
    func take(_ pot: Pot) -> Bool {
        made("Changing \(pot.food.name)") { try RecipeLog(context: $0).take(pot.nextPortions, from: pot.recipe) } != nil
    }

    func finish(_ pot: Pot, now: Date = .now) -> Bool {
        made("Finishing \(pot.food.name)") { try RecipeLog(context: $0).finish(pot.recipe, at: now) } != nil
    }

    /// Puts the pot back as it was shown.
    func restore(_ pot: Pot) -> Bool {
        made("Undoing it") { try RecipeLog(context: $0).restore(pot.recipe) } != nil
    }
}
