import XCTest
@testable import FlowState

final class FoodFormTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let german = Locale(identifier: "de_DE")
    private let day = Day(year: 2026, month: 11, day: 28)

    private func food(_ name: String, serving: Double? = nil, unit: FoodUnit = .gram) -> Food {
        Food(name: name, unit: unit, nutrientsPerBase: Nutrients(energy: 100), servingAmount: serving)
    }

    private func entry(_ food: Food?, amount: Double, hour: Int, loggedHour: Int? = nil) -> FoodEntry {
        FoodEntry(id: UUID(), day: day, slot: .lunch, group: "", foodID: food?.id, name: food?.name ?? "Gone", amount: amount,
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

    func testChoicesRememberTheNewestAmountLogged() {
        let oats = food("Oats")
        let entries = [entry(oats, amount: 60, hour: 12, loggedHour: 12), entry(oats, amount: 40, hour: 8, loggedHour: 20)]
        let choices = FoodPicker.choices(entries: entries, foods: [oats], meals: [])
        XCTAssertEqual(choices.lastAmounts[oats.id], 40)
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
