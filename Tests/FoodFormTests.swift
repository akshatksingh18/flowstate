import XCTest
@testable import FlowState

final class FoodFormTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let german = Locale(identifier: "de_DE")
    private let day = Day(year: 2026, month: 11, day: 28)

    private func food(_ name: String, serving: Double? = nil, unit: FoodUnit = .gram) -> Food {
        Food(name: name, unit: unit, nutrientsPerBase: Nutrients(energy: 100), servingAmount: serving)
    }

    private func entry(_ food: Food?, amount: Double, hour: Int, loggedHour: Int? = nil, day: Day? = nil, slot: MealSlot = .lunch,
                       group: String = "") -> FoodEntry {
        FoodEntry(id: UUID(), day: day ?? self.day, slot: slot, group: group, foodID: food?.id, name: food?.name ?? "Gone", amount: amount,
                  unit: .gram, nutrients: Nutrients(energy: amount), eatenAt: TestCalendar.date(2026, 11, 28, hour),
                  loggedAt: TestCalendar.date(2026, 11, 28, loggedHour ?? hour), revision: 1, healthRevision: nil)
    }

    // MARK: FoodForm

    func testNumbersAcceptEitherDecimalMarkAndRejectTheRest() {
        XCTAssertEqual(FoodForm.number("12.5", locale: us), 12.5)
        XCTAssertEqual(FoodForm.number(" 12,5 ", locale: german), 12.5)
        XCTAssertNil(FoodForm.number("", locale: us))
        XCTAssertNil(FoodForm.number("-3", locale: us))
        XCTAssertNil(FoodForm.number("lots", locale: us))
        XCTAssertTrue(FoodForm.isValid("  ", locale: us))
        XCTAssertFalse(FoodForm.isValid("lots", locale: us))
    }

    func testFieldsShowOneDecimalAndBlankForUnknown() {
        XCTAssertEqual(FoodForm.text(2, locale: us), "2")
        XCTAssertEqual(FoodForm.text(2.26, locale: us), "2.3")
        XCTAssertEqual(FoodForm.text(1500, locale: us), "1500")
        XCTAssertEqual(FoodForm.text(nil, locale: us), "")
    }

    func testBlankNutrientsStayUnknown() {
        let nutrients = FoodForm.nutrients([.energy: "200", .protein: "", .fat: "3.5"], locale: us)
        XCTAssertEqual(nutrients, Nutrients(energy: 200, fat: 3.5))
        XCTAssertNil(nutrients.protein)
        XCTAssertEqual(FoodForm.fields(nutrients, locale: us)[.protein], "")
    }

    func testCaloriesAreTypedInTheEnergyUnit() throws {
        let kilojoules = Units(energy: .kJ)
        let typed = FoodForm.nutrients([.energy: "418.4", .protein: "10"], units: kilojoules, locale: us)
        XCTAssertEqual(try XCTUnwrap(typed.energy), 100, accuracy: 1e-9)
        XCTAssertEqual(typed.protein, 10)
        XCTAssertNil(FoodForm.nutrients([.energy: ""], units: kilojoules, locale: us).energy)
        XCTAssertEqual(FoodForm.fields(Nutrients(energy: 100, protein: 10), units: kilojoules, locale: us)[.energy], "418.4")
        XCTAssertEqual(FoodForm.fields(Nutrients(energy: 100, protein: 10), units: kilojoules, locale: us)[.protein], "10")
        XCTAssertEqual(FoodForm.fields(Nutrients(), units: kilojoules, locale: us)[.energy], "")
    }

    func testCaloriesLeftAloneKeepTheirExactValue() throws {
        let kilojoules = Units(energy: .kJ)
        let goal = Nutrients(energy: 2_301, protein: 150)
        var fields = FoodForm.fields(goal, units: kilojoules, locale: us)
        XCTAssertEqual(FoodForm.nutrients(fields, units: kilojoules, prefill: goal, locale: us), goal)

        fields[.energy] = "8368"
        XCTAssertEqual(try XCTUnwrap(FoodForm.nutrients(fields, units: kilojoules, prefill: goal, locale: us).energy), 2_000,
                       accuracy: 1e-9)
        fields[.energy] = ""
        XCTAssertNil(FoodForm.nutrients(fields, units: kilojoules, prefill: goal, locale: us).energy)
    }

    func testServingNutritionIsNormalizedAndScalesToThePortionEaten() throws {
        let label = Nutrients(energy: 120, protein: 24, fat: 1.2, caffeine: nil)
        let basis = FoodForm.LabelBasis.serving
        let serving = try XCTUnwrap(basis.amount(unit: .gram, serving: 30))
        let stored = try XCTUnwrap(FoodForm.storedValues(label, unit: .gram, amount: serving))
        XCTAssertEqual(stored.energy ?? 0, 400, accuracy: 0.00001)
        XCTAssertEqual(stored.protein ?? 0, 80, accuracy: 0.00001)
        XCTAssertNil(stored.carbs)
        let whey = Food(name: "Example whey", nutrientsPerBase: stored, servingAmount: serving)
        XCTAssertEqual(whey.nutrients(amount: 45).energy ?? 0, 180, accuracy: 0.00001)
        XCTAssertEqual(whey.nutrients(amount: 45).protein ?? 0, 36, accuracy: 0.00001)
        let shown = FoodForm.labelValues(stored, unit: .gram, amount: serving)
        XCTAssertEqual(shown.energy ?? 0, 120, accuracy: 0.00001)
        XCTAssertEqual(shown.fat ?? 0, 1.2, accuracy: 0.00001)
        XCTAssertNil(FoodForm.storedValues(label, unit: .gram, amount: nil))
        XCTAssertNil(FoodForm.storedValues(label, unit: .gram, amount: 0))
        XCTAssertEqual(FoodForm.LabelBasis.standard.amount(unit: .milliliter, serving: nil), 100)
        XCTAssertEqual(FoodForm.storedValues(Nutrients(energy: 300), unit: .piece, amount: 6)?.energy, 50)
    }

    func testEditingServingPreservesUnchangedNutritionAndEnergyUnits() throws {
        let units = Units(energy: .kJ)
        let stored = Nutrients(energy: 119.1234, protein: 12.3456, carbs: 3.3333)
        let label = FoodForm.labelValues(stored, unit: .milliliter, amount: 125)
        let fields = FoodForm.fields(label, units: units, locale: german)
        let saved = FoodForm.nutrients(fields, units: units, prefill: label, locale: german)
        XCTAssertEqual(saved, label)
        let restored = try XCTUnwrap(FoodForm.storedValues(saved, unit: .milliliter, amount: 125))
        XCTAssertEqual(restored.energy ?? 0, stored.energy ?? 0, accuracy: 1e-10)
        XCTAssertEqual(restored.protein ?? 0, stored.protein ?? 0, accuracy: 1e-10)
        XCTAssertNil(restored.fat)
    }

    func testPortionPromptHasNoGuessedWeightAndListUsesServing() {
        let rice = food("Rice")
        XCTAssertNil(FoodPicker.loggingAmount(rice, last: nil))
        XCTAssertEqual(FoodPicker.labelAmount(rice), 100)
        XCTAssertEqual(FoodPicker.loggingAmount(rice, last: 42), 42)
        let oats = food("Oats", serving: 35)
        XCTAssertEqual(FoodPicker.labelAmount(oats), 35)
        XCTAssertEqual(FoodPicker.loggingAmount(oats, last: nil), 35)
        XCTAssertEqual(FoodPicker.loggingAmount(oats, last: 42), 42)
        XCTAssertEqual(FoodPicker.loggingAmount(food("Egg", unit: .piece), last: nil), 1)
    }

    func testNewFoodNeedsANameCaloriesAndNumbers() {
        XCTAssertEqual(FoodForm.problems(name: " ", fields: [:], locale: us), [.noName, .noCalories])
        XCTAssertEqual(FoodForm.problems(name: "Oats", fields: [.energy: "lots"], locale: us), [.badNumber("Calories")])
        XCTAssertEqual(FoodForm.problems(name: "Oats", fields: [.energy: "380", .fiber: "x"],
                                         others: [(label: "Serving", text: "30")], locale: us), [.badNumber("Fibre")])
        XCTAssertEqual(FoodForm.problems(name: "Oats", fields: [.energy: "380"], others: [(label: "Serving", text: "a")], locale: us),
                       [.badNumber("Serving")])
        XCTAssertEqual(FoodForm.problems(name: "Oats", fields: [.energy: "380"], locale: us), [])
    }

    func testMacroEnergyUsesFourFourNine() {
        XCTAssertEqual(FoodForm.macroEnergy(Nutrients(protein: 100, carbs: 200, fat: 50)), 1650)
        XCTAssertEqual(FoodForm.macroEnergy(Nutrients(energy: 2000, protein: 150)), 600)
        XCTAssertNil(FoodForm.macroEnergy(Nutrients(energy: 2000)))
        XCTAssertEqual(FoodForm.energyMacros(Nutrients(energy: 2000, protein: 150)), ["protein"])
        XCTAssertEqual(FoodForm.energyMacros(Nutrients(protein: 100, carbs: 200, fat: 50)), ["protein", "carbs", "fat"])
    }

    func testLeftNeedsATarget() {
        let left = FoodForm.left(goal: Nutrients(energy: 2000, protein: 150), eaten: Nutrients(energy: 500))
        XCTAssertEqual(left.kcal, 1500)
        XCTAssertEqual(left.protein, 150)
        let none = FoodForm.left(goal: nil, eaten: Nutrients(energy: 500))
        XCTAssertNil(none.kcal)
        XCTAssertNil(none.protein)
    }

    // MARK: FoodPicker

    func testRecentIsOnePerFoodNewestFirstAndSkipsDeletedFoods() {
        let oats = food("Oats"), milk = food("Milk")
        let entries = [entry(oats, amount: 40, hour: 8), entry(milk, amount: 200, hour: 9), entry(oats, amount: 60, hour: 12),
                       entry(nil, amount: 10, hour: 13), entry(food("Deleted"), amount: 5, hour: 14)]
        let recent = FoodPicker.recent(entries, foods: [oats, milk])
        XCTAssertEqual(recent.map(\.food.name), ["Oats", "Milk"])
        XCTAssertEqual(recent.first?.amount, 60)
        XCTAssertEqual(FoodPicker.recent(entries, foods: [oats, milk], limit: 1).count, 1)
    }

    func testUsualFoodsOfTheMealComeFirst() {
        let oats = food("Oats"), milk = food("Milk"), rice = food("Rice"), tea = food("Tea")
        let days = [1, 2, 3].map { Day(year: 2026, month: 11, day: 28 - $0) }
        var entries = days.map { entry(oats, amount: 40, hour: 8, day: $0, slot: .breakfast) }
        entries += days.prefix(2).map { entry(milk, amount: 200, hour: 9, day: $0, slot: .breakfast) }
        // Twice on one day isn't a habit, and lunch doesn't count for breakfast.
        entries += [entry(tea, amount: 1, hour: 10, slot: .breakfast), entry(tea, amount: 1, hour: 11, slot: .breakfast)]
        entries += days.map { entry(rice, amount: 150, hour: 13, day: $0, slot: .lunch) }

        let breakfast = FoodPicker.recent(entries, foods: [oats, milk, rice, tea], slot: .breakfast)
        XCTAssertEqual(breakfast.map(\.food.name), ["Oats", "Milk", "Rice", "Tea"])
        XCTAssertEqual(breakfast.map(\.usual), [true, true, false, false])
        XCTAssertEqual(FoodPicker.recent(entries, foods: [oats, milk, rice, tea], slot: .lunch).first?.food.name, "Rice")
        XCTAssertFalse(FoodPicker.recent(entries, foods: [oats, milk, rice, tea]).contains(where: \.usual))
        XCTAssertEqual(FoodPicker.recent(entries, foods: [oats, milk, rice, tea], slot: .breakfast, limit: 1).map(\.food.name), ["Oats"])
    }

    func testRowsKeepTheirPlaceWhileFoodsAreAdded() {
        let oats = food("Oats"), milk = food("Milk"), rice = food("Rice")
        let shown = [FoodPicker.Recent(food: oats, amount: 40, usual: true), FoodPicker.Recent(food: milk, amount: 200)]
        let new = [FoodPicker.Recent(food: rice, amount: 150), FoodPicker.Recent(food: milk, amount: 250, usual: true),
                   FoodPicker.Recent(food: oats, amount: 40, usual: true)]
        let kept = FoodPicker.keepingOrder(new, of: shown)
        XCTAssertEqual(kept.map(\.food.name), ["Oats", "Milk", "Rice"])
        XCTAssertEqual(kept.map(\.usual), [true, false, false])
        XCTAssertEqual(kept[1].amount, 250)
    }

    func testAddedCountsThisVisitAndUndoesTheLastTap() {
        let oats = food("Oats"), milk = food("Milk")
        let bowl = SavedMeal(id: UUID(), name: "Bowl", slot: .lunch, items: [], createdAt: TestCalendar.date(2026, 11, 1, 12))
        let earlier = entry(oats, amount: 40, hour: 8)
        let entries = [earlier, entry(oats, amount: 40, hour: 9), entry(oats, amount: 60, hour: 10),
                       entry(milk, amount: 200, hour: 11, group: "Bowl"), entry(oats, amount: 30, hour: 11, group: "Bowl")]
        let added = FoodPicker.added(entries, before: [earlier.id])
        XCTAssertEqual(added.count, 4)
        XCTAssertEqual(added.nutrients.energy, 330)
        XCTAssertEqual(added.times(oats), 2)
        XCTAssertEqual(added.times(milk), 0)
        XCTAssertEqual(added.times(bowl), 1)
        XCTAssertEqual(added.latest.map(\.amount), [200, 30])
        XCTAssertEqual(FoodPicker.added([earlier], before: [earlier.id]), .none)
        XCTAssertTrue(FoodPicker.Added.none.latest.isEmpty)
    }

    func testPastMealsAreEarlierDaysNewestFirst() {
        let oats = food("Oats"), milk = food("Milk")
        let days = [1, 3].map { Day(year: 2026, month: 11, day: 28 - $0) }
        let entries = [entry(oats, amount: 40, hour: 8, day: days[1], slot: .breakfast), entry(milk, amount: 200, hour: 9, day: days[0], slot: .breakfast),
                       entry(oats, amount: 50, hour: 8, day: days[0], slot: .breakfast), entry(oats, amount: 60, hour: 8, slot: .breakfast),
                       entry(milk, amount: 100, hour: 13, day: days[0], slot: .lunch)]
        let past = FoodPicker.pastMeals(entries, slot: .breakfast, before: day)
        XCTAssertEqual(past.map(\.day), days)
        XCTAssertEqual(past.first?.entries.map(\.name), ["Oats", "Milk"])
        XCTAssertTrue(FoodPicker.pastMeals(entries, slot: .dinner, before: day).isEmpty)
    }

    func testChoicesRememberTheNewestAmountLogged() {
        let oats = food("Oats")
        let entries = [entry(oats, amount: 60, hour: 12, loggedHour: 12), entry(oats, amount: 40, hour: 8, loggedHour: 20)]
        let choices = FoodPicker.choices(entries: entries, foods: [oats], meals: [])
        XCTAssertEqual(choices.lastAmounts[oats.id], 40)
    }

    func testFavoritesLeadByNameAndLeaveRecent() {
        var yogurt = food("yogurt", serving: 170)
        yogurt.favorite = true
        var bread = food("Bread")
        bread.favorite = true
        let oats = food("Oats")
        let entries = [entry(yogurt, amount: 200, hour: 8), entry(oats, amount: 40, hour: 9)]
        let choices = FoodPicker.choices(entries: entries, foods: [yogurt, oats, bread], meals: [])
        XCTAssertEqual(choices.favorites.map(\.food.name), ["Bread", "yogurt"])
        // At the amount last logged, else the serving, else the base amount.
        XCTAssertEqual(choices.favorites.map(\.amount), [100, 200])
        XCTAssertEqual(choices.recent.map(\.food.name), ["Oats"], "a favorite isn't listed twice")
        XCTAssertFalse(oats.isFavorite)
        XCTAssertTrue(FoodPicker.choices(entries: entries, foods: [oats], meals: []).favorites.isEmpty)
    }

    func testOnlyCaloriesTypedInTheSearchAreAQuickAdd() {
        XCTAssertEqual(QuickAddForm.typedEnergy("450", locale: us), 450)
        XCTAssertEqual(QuickAddForm.typedEnergy(" 450 kcal ", locale: us), 450)
        XCTAssertEqual(QuickAddForm.typedEnergy("450cal", locale: us), 450)
        XCTAssertEqual(QuickAddForm.typedEnergy("1,200 Calories", locale: us), 1_200)
        XCTAssertEqual(QuickAddForm.typedEnergy("4184 kJ", locale: us) ?? 0, 1_000, accuracy: 0.001)
        XCTAssertEqual(QuickAddForm.typedEnergy("4184", units: Units(energy: .kJ), locale: us) ?? 0, 1_000, accuracy: 0.001)
        for text in ["", "0", "kcal", "2 eggs", "eggs 450", "-450", "450 g", "½"] {
            XCTAssertNil(QuickAddForm.typedEnergy(text, locale: us), text)
        }
    }

    func testSearchMatchesEveryWordIgnoringCaseAndAccents() {
        XCTAssertTrue(FoodPicker.matches("greek yog", "Greek Yogurt", "Fage"))
        XCTAssertTrue(FoodPicker.matches("fage", "Greek Yogurt", "Fage"))
        XCTAssertTrue(FoodPicker.matches("creme", "Crème fraîche"))
        XCTAssertTrue(FoodPicker.matches("  ", "Anything"))
        XCTAssertFalse(FoodPicker.matches("greek milk", "Greek Yogurt"))
    }

    func testQuickAmountsAreServingLastTimeAndBaseWithoutRepeats() {
        let oats = food("Oats", serving: 30)
        XCTAssertEqual(FoodPicker.quickAmounts(oats, last: 30), [30, 100])
        XCTAssertEqual(FoodPicker.quickAmounts(oats, last: 45), [30, 45, 100])
        XCTAssertEqual(FoodPicker.quickAmounts(food("Egg", unit: .piece), last: nil), [1])
        XCTAssertEqual(FoodPicker.defaultAmount(oats, last: 45), 45)
        XCTAssertEqual(FoodPicker.defaultAmount(oats, last: nil), 30)
        XCTAssertEqual(FoodPicker.defaultAmount(food("Rice"), last: nil), 100)
    }

    func testMealFollowsTheTimeOfDay() {
        let calendar = TestCalendar.utc
        XCTAssertEqual(FoodPicker.slot(at: TestCalendar.date(2026, 11, 28, 7), calendar: calendar), .breakfast)
        XCTAssertEqual(FoodPicker.slot(at: TestCalendar.date(2026, 11, 28, 12), calendar: calendar), .lunch)
        XCTAssertEqual(FoodPicker.slot(at: TestCalendar.date(2026, 11, 28, 18), calendar: calendar), .dinner)
        XCTAssertEqual(FoodPicker.slot(at: TestCalendar.date(2026, 11, 28, 22), calendar: calendar), .snack)
        XCTAssertEqual(FoodPicker.slot(at: TestCalendar.date(2026, 11, 28, 2), calendar: calendar), .snack)
    }

    func testSavedMealKeepsKnownFoodsInEatenOrder() {
        let oats = food("Oats"), milk = food("Milk")
        let items = FoodPicker.mealItems([entry(milk, amount: 200, hour: 9), entry(oats, amount: 40, hour: 8),
                                          entry(food("Deleted"), amount: 5, hour: 10)], foods: [oats, milk])
        XCTAssertEqual(items, [SavedMeal.Item(foodID: oats.id, amount: 40), SavedMeal.Item(foodID: milk.id, amount: 200)])
    }
}
