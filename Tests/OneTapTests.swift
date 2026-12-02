import SwiftData
import XCTest
@testable import FlowState

/// The usual meal, the copied day, the morning weigh-in and what each tap saves.
final class OneTapTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 28)
    private let oats = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 400, protein: 17))
    private let yogurt = Food(name: "Yogurt", nutrientsPerBase: Nutrients(energy: 100, protein: 10))
    private let cake = Food(name: "Cake", nutrientsPerBase: Nutrients(energy: 450, protein: 5))
    private var foods: [Food] { [oats, yogurt, cake] }

    private func entry(_ food: Food, _ back: Int, _ slot: MealSlot = .breakfast, amount: Double = 100) -> FoodEntry {
        let day = today.adding(days: -back, calendar: calendar)
        return FoodEntry(id: UUID(), day: day, slot: slot, group: "", foodID: food.id, name: food.name, amount: amount, unit: .gram,
                         nutrients: food.nutrients(amount: amount), eatenAt: day.start(calendar: calendar).addingTimeInterval(8 * 3_600),
                         loggedAt: .now, revision: 1, healthRevision: nil)
    }

    private var habit: [FoodEntry] {
        (1...4).map { entry(oats, $0, amount: $0 == 4 ? 300 : 80) } + (1...3).map { entry(yogurt, $0, amount: 150) } + [entry(cake, 2)]
    }

    private func current(_ entries: [FoodEntry], hour: Int) -> UsualMeal? {
        UsualMeal.current(entries, foods: foods, now: TestCalendar.date(2026, 11, 28, hour), calendar: calendar)
    }

    // MARK: Usual meal

    func testTheFoodsEatenTogetherOnThreeDaysAreTheUsualMeal() throws {
        let meal = try XCTUnwrap(current(habit, hour: 8))
        XCTAssertEqual(meal.slot, .breakfast)
        XCTAssertEqual(meal.items.map(\.food.name), ["Oats", "Yogurt"])
        XCTAssertEqual(meal.items.map(\.amount), [80, 150])
        XCTAssertEqual(meal.title, "Usual breakfast")
        XCTAssertEqual(meal.names, "Oats, Yogurt")
        XCTAssertEqual(meal.nutrients.energy ?? 0, 470, accuracy: 0.001)
    }

    func testNoUsualMealWithoutAHabitOrOnceLogged() {
        XCTAssertNil(current([entry(oats, 1), entry(oats, 2)], hour: 8))
        XCTAssertNil(current(habit + [entry(cake, 0)], hour: 8))
        XCTAssertNil(current(habit, hour: 12))
        XCTAssertNil(current(habit, hour: 23))
        // Foods eaten on different days are not one meal.
        let apart = (1...3).map { entry(oats, $0) } + (4...6).map { entry(yogurt, $0) }
        XCTAssertEqual(current(apart, hour: 8)?.items.count, 1)
        // A food deleted from My foods can't be logged.
        XCTAssertNil(UsualMeal.current(habit, foods: [cake], now: TestCalendar.date(2026, 11, 28, 8), calendar: calendar))
    }

    func testTheNextUsualMealLooksADayAhead() {
        func next(_ entries: [FoodEntry], hour: Int) -> MealSlot? {
            UsualMeal.next(entries, foods: foods, now: TestCalendar.date(2026, 11, 28, hour), calendar: calendar)?.slot
        }
        let dinners = (1...3).map { entry(cake, $0, .dinner) }
        XCTAssertEqual(next(habit + dinners, hour: 8), .breakfast)
        XCTAssertEqual(next(habit + dinners, hour: 12), .dinner)
        XCTAssertEqual(next(habit + dinners, hour: 22), .breakfast)
        XCTAssertEqual(next(habit + dinners + [entry(oats, 0)], hour: 8), .dinner)
        XCTAssertNil(next([], hour: 8))
        XCTAssertNotNil(UsualMeal.unlogged(.dinner, dinners, foods: foods, now: TestCalendar.date(2026, 11, 28, 8), calendar: calendar))
    }

    // MARK: Copying a day

    func testPastDaysAreNewestFirst() {
        let days = FoodPicker.pastDays([entry(oats, 3), entry(cake, 1, .snack), entry(yogurt, 1), entry(oats, 0)], before: today)
        XCTAssertEqual(days.map(\.day), [today.adding(days: -1, calendar: calendar), today.adding(days: -3, calendar: calendar)])
        XCTAssertEqual(days.first?.entries.count, 2)
        XCTAssertEqual(days.first?.nutrients.energy ?? 0, 550, accuracy: 0.001)
        XCTAssertEqual(FoodModel.mealNames(days.first?.entries ?? []), "Breakfast, snack")
    }

    func testDayNames() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(FoodModel.dayName(today.adding(days: -1, calendar: calendar), today: today, calendar: calendar, locale: us), "yesterday")
        XCTAssertEqual(FoodModel.dayName(today.adding(days: -3, calendar: calendar), today: today, calendar: calendar, locale: us), "Wednesday")
    }

    func testToastSaysTheCalories() {
        XCTAssertEqual(FoodModel.toast("Breakfast logged", Nutrients(energy: 731)), "Breakfast logged, 731 kcal")
        XCTAssertEqual(FoodModel.toast("Breakfast logged", Nutrients()), "Breakfast logged")
    }

    func testADinnerIdeaKeepsItsMealForThePlus() {
        let meal = SavedMeal(id: UUID(), name: "Salmon plate", slot: .dinner, items: [.init(foodID: oats.id, amount: 100)], createdAt: .now)
        let diary = FoodDiary(day: today, entries: [entry(oats, 0)], goal: Nutrients(energy: 2_000, protein: 100), maintenance: nil,
                              kilograms: nil, profile: Profile(), bank: nil, spread: .even,
                              meals: [FoodDiary.MealOption(name: meal.name, nutrients: Nutrients(energy: 600, protein: 45), meal: meal)])
        XCTAssertEqual(FoodModel.make(diary, today: today, calendar: calendar).dinner?.options.first?.meal, meal)
    }

    // MARK: Morning weight

    private func reading(_ kilograms: Double, _ back: Int) -> WeightReading {
        let day = today.adding(days: -back, calendar: calendar)
        return WeightReading(id: UUID(), day: day, kilograms: kilograms, enteredUnit: .kg, measuredAt: day.start(calendar: calendar),
                             revision: 1, healthRevision: nil)
    }

    func testMorningWeightStartsFromTheLastOne() throws {
        func current(_ readings: [WeightReading], hour: Int) -> MorningWeight? {
            MorningWeight.current(readings, preferred: nil, now: TestCalendar.date(2026, 11, 28, hour), calendar: calendar)
        }
        let weight = try XCTUnwrap(current([reading(79, 3), reading(78.44, 1)], hour: 7))
        XCTAssertEqual(weight.start, 78.4)
        XCTAssertEqual(weight.unit, .kg)
        XCTAssertNil(current([reading(78, 1)], hour: 12))
        XCTAssertNil(current([reading(78, 1)], hour: 3))
        XCTAssertNil(current([reading(78, 0)], hour: 7))
        XCTAssertNil(current([], hour: 7))
        XCTAssertEqual(MorningWeight.stepped(78.4, by: -0.1), 78.3)
        XCTAssertEqual(MorningWeight.stepped(0, by: -0.1), 0)
    }

    // MARK: Saving and taking back

    @MainActor
    func testEachTapSavesAndUndoes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext)
        for food in foods { try log.save(food) }
        let now = Date.now, day = Day(now)
        let data = ScreenData(container: container, storeError: nil)
        let meal = UsualMeal(slot: .lunch, items: [.init(food: oats, amount: 80), .init(food: yogurt, amount: 150)])

        let made = try XCTUnwrap(data.log(meal, on: day, now: now))
        XCTAssertEqual(made.count, 2)
        XCTAssertEqual(data.entries(on: day).map(\.slot), [.lunch, .lunch])

        let tomorrow = day.adding(days: 1)
        let past = try XCTUnwrap(data.pastDays(before: tomorrow).first)
        XCTAssertEqual(past.day, day)
        let copied = try XCTUnwrap(data.copy(past, to: tomorrow))
        XCTAssertEqual(Set(data.entries(on: tomorrow).map(\.id)), Set(copied.map(\.id)))
        XCTAssertTrue(data.delete(copied))
        XCTAssertTrue(data.entries(on: tomorrow).isEmpty)

        XCTAssertTrue(data.delete(made))
        XCTAssertTrue(data.entries(on: day).isEmpty)

        let weighed = try XCTUnwrap(data.weigh(78.2, .kg, at: now))
        XCTAssertEqual(data.weighIns().map(\.id), [weighed.id])
        XCTAssertTrue(data.deleteWeight(weighed.id))
        XCTAssertTrue(data.weighIns().isEmpty)
        XCTAssertNil(data.weigh(-1, .kg, at: now))
        XCTAssertNotNil(data.error)
    }

    // MARK: Way back

    func testTheWayBackStartsFromTheLastWeightAtAnyHour() throws {
        let weight = try XCTUnwrap(MorningWeight.latest([reading(79, 12), reading(78.44, 9)], preferred: nil))
        XCTAssertEqual(weight.start, 78.4)
        XCTAssertNil(MorningWeight.latest([], preferred: nil))
    }

    @MainActor
    func testTheWayBackOffersTheUsualMealFromBeforeTheBreak() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: calendar)
        for food in foods { try log.save(food) }
        // Breakfast every day from Nov 18 to Fri, Nov 27, then nothing.
        for offset in 0..<10 {
            let day = Day(year: 2026, month: 11, day: 18).adding(days: offset, calendar: calendar)
            let at = day.start(calendar: calendar).addingTimeInterval(8 * 3_600)
            try log.log(oats, amount: 80, slot: .breakfast, on: day, now: at)
            try log.log(yogurt, amount: 150, slot: .breakfast, on: day, now: at)
        }
        _ = try BodyLog(context: container.mainContext, calendar: calendar).logWeight(78.6, .kg, at: TestCalendar.date(2026, 11, 23, 7))
        let data = ScreenData(container: container, storeError: nil)
        let morning = TestCalendar.date(2026, 12, 2, 8)

        let back = try XCTUnwrap(data.wayBack(now: morning, calendar: calendar))
        XCTAssertEqual(back.lastFood, Day(year: 2026, month: 11, day: 27))
        XCTAssertEqual(back.lastWeighIn, Day(year: 2026, month: 11, day: 23))
        XCTAssertEqual(back.meal?.title, "Usual breakfast")
        XCTAssertEqual(back.meal?.names, "Oats, Yogurt")
        // No lunch habit, so at lunch it offers breakfast's.
        XCTAssertEqual(data.wayBack(now: TestCalendar.date(2026, 12, 2, 13), calendar: calendar)?.meal?.slot, .breakfast)

        XCTAssertTrue(data.setPreferences { $0.wayBackHiddenUntil = Day(year: 2026, month: 12, day: 9) })
        XCTAssertNil(data.wayBack(now: morning, calendar: calendar))
        XCTAssertNotNil(data.wayBack(now: TestCalendar.date(2026, 12, 9, 8), calendar: calendar))
    }

    // MARK: Filling in a meal

    func testTheFillInListIsTheMealsHabitWithLastTimesAmounts() {
        let fill = MealFill.make(habit + [entry(oats, 0, amount: 999)], foods: foods, slot: .breakfast, today: today, list: nil,
                                 calendar: calendar)
        // Oats on four days, yogurt on three; cake once is not a habit, and today's breakfast is left out.
        XCTAssertEqual(fill.rows.map(\.food.name), ["Oats", "Yogurt"])
        XCTAssertEqual(fill.rows.map(\.last), [80, 150])
        XCTAssertTrue(fill.canRepeat)
        XCTAssertEqual(fill.lastAmounts, [oats.id: 80, yogurt.id: 150])
        XCTAssertTrue(MealFill.make(habit, foods: foods, slot: .dinner, today: today, list: nil, calendar: calendar).rows.isEmpty)
    }

    func testEmptyBoxesAreSkippedAndTheRestAddUp() {
        let fill = MealFill.make(habit, foods: foods, slot: .breakfast, today: today, list: nil, calendar: calendar)
        let amounts: [UUID: Double] = [yogurt.id: 200, oats.id: 0, cake.id: 50]
        // Only foods on the list with an amount over zero are logged.
        XCTAssertEqual(fill.items(amounts).map(\.food.name), ["Yogurt"])
        XCTAssertEqual(fill.total(amounts).energy ?? 0, 200, accuracy: 0.001)
        XCTAssertEqual(fill.total(amounts).protein ?? 0, 20, accuracy: 0.001)
        XCTAssertTrue(fill.items([:]).isEmpty)
        XCTAssertTrue(fill.items([oats.id: .infinity]).isEmpty)
    }

    func testEditingTheListAddsAndRemovesFoods() {
        var list = MealList(slot: .breakfast)
        list.add(cake.id)
        list.remove(oats.id)
        var fill = MealFill.make(habit, foods: foods, slot: .breakfast, today: today, list: list, calendar: calendar)
        XCTAssertEqual(fill.rows.map(\.food.name), ["Yogurt", "Cake"])
        // Cake wasn't at the last breakfast, so it has no amount from last time.
        XCTAssertNil(fill.rows.last?.last)
        list.add(oats.id)
        list.remove(cake.id)
        fill = MealFill.make(habit, foods: foods, slot: .breakfast, today: today, list: list, calendar: calendar)
        XCTAssertEqual(fill.rows.map(\.food.name), ["Oats", "Yogurt"])
        XCTAssertEqual(list.added, [oats.id])
        XCTAssertEqual(list.removed, [cake.id])
    }

    @MainActor
    func testAFilledInMealLogsSavesItsListAndUndoes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext)
        for food in foods { try log.save(food) }
        let now = Date.now, day = Day(now)
        for back in 1...2 {
            let past = day.adding(days: -back)
            _ = try log.log(oats, amount: 60, slot: .breakfast, on: past, now: now.addingTimeInterval(Double(-back) * 86_400))
        }
        let data = ScreenData(container: container, storeError: nil)
        var fill = data.mealFill(.breakfast, on: day)
        XCTAssertEqual(fill.rows.map(\.food.name), ["Oats"])
        XCTAssertEqual(fill.rows.first?.last, 60)

        XCTAssertTrue(data.changeMealList(.breakfast) { $0.add(self.yogurt.id) })
        fill = data.mealFill(.breakfast, on: day)
        XCTAssertEqual(fill.rows.map(\.food.name), ["Oats", "Yogurt"])

        let made = try XCTUnwrap(data.log(fill, amounts: [oats.id: 70, yogurt.id: 120], on: day, now: now))
        XCTAssertEqual(made.map(\.amount), [70, 120])
        XCTAssertEqual(data.entries(on: day).map(\.slot), [.breakfast, .breakfast])
        XCTAssertNil(data.log(fill, amounts: [:], on: day, now: now))
        XCTAssertTrue(data.delete(made))
        XCTAssertTrue(data.entries(on: day).isEmpty)
    }
}
