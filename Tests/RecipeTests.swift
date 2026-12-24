import SwiftData
import XCTest
@testable import FlowState

/// A recipe's numbers, its food, the pot it leaves, and saving it.
final class RecipeTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let beef = Food(name: "Beef mince", nutrientsPerBase: Nutrients(energy: 200, protein: 20, fiber: 0))
    private let beans = Food(name: "Kidney beans", nutrientsPerBase: Nutrients(energy: 100, protein: 8))
    private let cooked = TestCalendar.date(2026, 11, 28, 18)

    private func chili(portions: Int = 4, withPot: Double? = 2_000, pot: Double? = 1_000) -> Recipe {
        Recipe(id: UUID(), foodID: UUID(), name: "Chili", ingredients: [.init(beef, amount: 500), .init(beans, amount: 400)], portions: portions,
               withPot: withPot, pot: pot, cookedAt: cooked, taken: 0, finishedAt: nil)
    }

    private func entry(_ recipe: Recipe, _ amount: Double, unit: FoodUnit? = nil, logged: Date? = nil) -> FoodEntry {
        let food = recipe.food
        let date = logged ?? cooked.addingTimeInterval(3_600)
        return FoodEntry(id: UUID(), day: Day(date, calendar: calendar), slot: .dinner, group: "", foodID: food.id, name: food.name, amount: amount,
                         unit: unit ?? food.unit, nutrients: food.nutrients(amount: amount), eatenAt: date, loggedAt: date, revision: 1, healthRevision: nil)
    }

    // MARK: Numbers

    func testAWeighedDishIsStatedPer100Grams() {
        let recipe = chili()
        XCTAssertEqual(recipe.cooked, 1_000)
        XCTAssertEqual(recipe.portionGrams, 250)
        XCTAssertEqual(recipe.total.energy ?? 0, 1_400, accuracy: 0.001)
        XCTAssertEqual(recipe.food.unit, .gram)
        XCTAssertEqual(recipe.food.nutrientsPerBase.energy ?? 0, 140, accuracy: 0.001)
        XCTAssertEqual(recipe.food.nutrientsPerBase.protein ?? 0, 13.2, accuracy: 0.001)
        XCTAssertEqual(recipe.food.nutrients(amount: 250).energy ?? 0, 350, accuracy: 0.001)
        XCTAssertEqual(recipe.food.servingAmount, 250)
    }

    func testAnUnweighedDishIsStatedPerPortion() {
        let recipe = chili(withPot: nil, pot: nil)
        XCTAssertNil(recipe.portionGrams)
        XCTAssertEqual(recipe.food.unit, .portion)
        XCTAssertEqual(recipe.food.nutrients(amount: 1.5).energy ?? 0, 525, accuracy: 0.001)
        XCTAssertEqual(FoodModel.amount(1, .portion), "1 portion")
        XCTAssertEqual(FoodModel.amount(1.5, .portion), "1.5 portions")
    }

    func testANutrientOneIngredientLacksStaysUnknown() {
        XCTAssertNil(chili().total.fiber)
        XCTAssertNil(chili().total.carbs)
    }

    func testNoPotWeightIsTheWholeWeightAndAHeavierPotIsNone() {
        XCTAssertEqual(chili(withPot: 900, pot: nil).cooked, 900)
        XCTAssertNil(chili(withPot: 900, pot: 1_000).cooked)
        XCTAssertNil(chili(withPot: 0, pot: nil).cooked)
    }

    func testAnIngredientsAmountScalesItsNutrients() {
        let more = Recipe.Ingredient(beef, amount: 500).with(amount: 250)
        XCTAssertEqual(more.amount, 250)
        XCTAssertEqual(more.nutrients.energy ?? 0, 500, accuracy: 0.001)
    }

    // MARK: The pot

    func testLoggedPortionsLeaveThePot() {
        let recipe = chili()
        XCTAssertEqual(recipe.left([]), 4)
        XCTAssertEqual(recipe.left([entry(recipe, 250), entry(recipe, 125)]), 2.5, accuracy: 0.001)
        XCTAssertEqual(recipe.left([entry(recipe, 250, logged: cooked.addingTimeInterval(-60))]), 4)
        XCTAssertEqual(recipe.left([entry(recipe, 5_000)]), 0)
        XCTAssertEqual(recipe.left([entry(chili(), 250)]), 4)
    }

    func testPortionsTakenLeaveThePot() {
        var recipe = chili()
        recipe.taken = 1
        XCTAssertEqual(recipe.left([]), 3)
    }

    func testAPortionLoggedInAnotherUnitCountsByItsCalories() {
        let before = chili(withPot: nil, pot: nil)
        var after = before
        after.withPot = 2_000
        after.pot = 1_000
        XCTAssertEqual(after.left([entry(before, 2)]), 2, accuracy: 0.001)
    }

    func testThePotLeavesTheFridge() {
        let recipe = chili()
        func shown(_ day: Int, left: Double = 2, _ recipe: Recipe) -> Bool {
            recipe.isInFridge(left: left, now: TestCalendar.date(2026, 11, day, 20), calendar: calendar)
        }
        XCTAssertTrue(shown(28, recipe))
        XCTAssertTrue(recipe.isInFridge(left: 2, now: TestCalendar.date(2026, 12, 1, 20), calendar: calendar))
        XCTAssertFalse(recipe.isInFridge(left: 2, now: TestCalendar.date(2026, 12, 2, 8), calendar: calendar))
        XCTAssertFalse(shown(28, left: 0.01, recipe))
        XCTAssertFalse(shown(27, recipe))
        var finished = recipe
        finished.finishedAt = cooked
        XCTAssertFalse(shown(28, finished))
    }

    func testTheNextPortionIsOneOrTheRest() {
        let recipe = chili()
        XCTAssertEqual(Pot(recipe: recipe, food: recipe.food, left: 2.5).nextAmount, 250)
        XCTAssertEqual(Pot(recipe: recipe, food: recipe.food, left: 0.5).nextAmount, 125)
    }

    func testCookingAgainStartsAFullPot() {
        var recipe = chili()
        recipe.taken = 2
        recipe.finishedAt = cooked
        let later = cooked.addingTimeInterval(7 * 86_400)
        let again = recipe.cookedAgain(now: later)
        XCTAssertEqual(again.id, recipe.id)
        XCTAssertEqual(again.cookedAt, later)
        XCTAssertNil(again.withPot)
        XCTAssertEqual(again.pot, 1_000)
        XCTAssertEqual(again.taken, 0)
        XCTAssertNil(again.finishedAt)
        XCTAssertEqual(again.left([entry(recipe, 250)]), 4)
    }

    // MARK: Saving

    @MainActor
    func testSavingKeepsTheFoodAndPastPortions() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let log = FoodLog(context: container.mainContext, calendar: calendar)
        var recipe = chili()
        recipe.cookedAt = .now.addingTimeInterval(-60)
        XCTAssertNotNil(data.save(recipe))
        let food = try XCTUnwrap(try log.foods().first)
        XCTAssertEqual(food.id, recipe.foodID)
        XCTAssertEqual(data.lastPot(), 1_000)

        let pot = try XCTUnwrap(data.pots(now: .now).first)
        XCTAssertEqual(pot.left, 4)
        let made = try XCTUnwrap(data.log(pot, slot: .dinner, on: Day(.now)))
        XCTAssertEqual(made.first?.nutrients.energy ?? 0, 350, accuracy: 0.001)
        XCTAssertEqual(data.pots(now: .now).first?.left ?? 0, 3, accuracy: 0.001)

        var weaker = recipe
        weaker.ingredients = [.init(beans, amount: 400)]
        XCTAssertNotNil(data.save(weaker))
        XCTAssertEqual(data.entries(on: Day(.now)).first?.nutrients.energy ?? 0, 350, accuracy: 0.001)
        XCTAssertEqual(try log.foods().count, 1)
        XCTAssertEqual(try log.foods().first?.nutrientsPerBase.energy ?? 0, 40, accuracy: 0.001)
    }

    @MainActor
    func testThePotsButtonsAndTheirUndo() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        var recipe = chili()
        recipe.cookedAt = .now.addingTimeInterval(-60)
        XCTAssertNotNil(data.save(recipe))
        let pot = try XCTUnwrap(data.pots(now: .now).first)
        XCTAssertTrue(data.take(pot))
        XCTAssertEqual(data.pots(now: .now).first?.left, 3)
        XCTAssertTrue(data.restore(pot))
        XCTAssertEqual(data.pots(now: .now).first?.left, 4)
        XCTAssertTrue(data.finish(pot))
        XCTAssertTrue(data.pots(now: .now).isEmpty)
        XCTAssertTrue(data.restore(pot))
        data.deleteFood(recipe.foodID)
        XCTAssertTrue(data.recipes().isEmpty)
    }

    @MainActor
    func testChangingHowItIsMeasuredConvertsSavedMealsAndForgetsOldAmounts() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let log = FoodLog(context: container.mainContext)
        let plain = chili(withPot: nil, pot: nil)
        XCTAssertNotNil(data.save(plain))
        let meal = SavedMeal(id: UUID(), name: "Chili night", slot: .dinner, items: [.init(foodID: plain.foodID, amount: 2)], createdAt: .now)
        try log.save(meal)
        let entry = try log.log(plain.food, amount: 1, slot: .dinner, on: Day(.now))
        var weighed = plain
        weighed.withPot = 2_000
        weighed.pot = 1_000
        XCTAssertNotNil(data.save(weighed))
        XCTAssertEqual(try log.meals().first?.items.first?.amount, 500)
        let choices = data.foodChoices(on: Day(.now), slot: .dinner)
        XCTAssertNil(choices.lastAmounts[plain.foodID])
        XCTAssertEqual(choices.recent.map(\.amount), [250])
        XCTAssertNotNil(choices.recipe(weighed.food))
        XCTAssertTrue(FoodPicker.mealItems([entry], foods: try log.foods()).isEmpty)
    }

    @MainActor
    func testWhatCannotBeSaved() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = RecipeLog(context: container.mainContext)
        var unnamed = chili()
        unnamed.name = "  "
        XCTAssertThrowsError(try log.save(unnamed)) { XCTAssertEqual($0 as? FoodLog.Failure, .emptyName) }
        var empty = chili()
        empty.ingredients = []
        XCTAssertThrowsError(try log.save(empty)) { XCTAssertEqual($0 as? RecipeLog.Failure, .noIngredients) }
        XCTAssertThrowsError(try log.save(chili(portions: 0))) { XCTAssertEqual($0 as? RecipeLog.Failure, .invalidPortions) }
        XCTAssertThrowsError(try log.save(chili(withPot: 900))) { XCTAssertEqual($0 as? RecipeLog.Failure, .invalidWeight) }
        XCTAssertTrue(try log.recipes().isEmpty)
    }

    // MARK: Words

    func testThePagesWords() {
        let en = Locale(identifier: "en_US")
        XCTAssertEqual(RecipeModel.oneLine(chili()), "1 portion · 250 g")
        XCTAssertEqual(RecipeModel.oneLine(chili(withPot: nil)), "1 portion")
        XCTAssertEqual(RecipeModel.sub(chili(withPot: nil)), "Recipe · 4 portions")
        XCTAssertEqual(RecipeModel.result(chili(), units: Units()), "140 kcal and 13 g protein per 100 g")
        XCTAssertEqual(RecipeModel.result(chili(withPot: nil), units: Units()), "350 kcal and 33 g protein a portion")
        XCTAssertEqual(RecipeModel.picks(chili()).map(\.sub), ["125 g", "250 g", "375 g", "500 g"])
        let pot = Pot(recipe: chili(), food: chili().food, left: 2.5)
        XCTAssertEqual(RecipeModel.fridge(pot, now: cooked.addingTimeInterval(60), calendar: calendar, locale: en),
                       "2.5 of 4 portions left · cooked today")
        XCTAssertEqual(RecipeModel.fridge(pot, now: cooked.addingTimeInterval(86_400), calendar: calendar, locale: en),
                       "2.5 of 4 portions left · cooked yesterday")
    }

    func testWhatASaveNeeds() {
        func problem(_ name: String = "Chili", _ ingredients: Int = 2, weighed: Bool = true, cooked: Double? = 900, asking: Bool = false) -> String? {
            RecipeModel.problem(name: name, ingredients: ingredients, isWeighed: weighed, cooked: cooked, isAsking: asking)
        }
        XCTAssertNil(problem())
        XCTAssertNil(problem(weighed: false, cooked: nil))
        XCTAssertEqual(problem(" "), "Give it a name.")
        XCTAssertEqual(problem("Chili", 0), "Add what goes in.")
        XCTAssertNotNil(problem(cooked: nil))
        XCTAssertNotNil(problem(asking: true))
    }

    func testSwitchingUnitKeepsTheAmount() {
        let en = Locale(identifier: "en_US")
        XCTAssertEqual(RecipeModel.converted("0.5", toGrams: true, portion: 200, locale: en), "100")
        XCTAssertEqual(RecipeModel.converted("300", toGrams: false, portion: 200, locale: en), "1.5")
        XCTAssertNil(RecipeModel.converted("", toGrams: true, portion: 200, locale: en))
    }
}
