import SwiftData
import XCTest
@testable import FlowState

final class FoodModelTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let monday = Day(year: 2026, month: 11, day: 23)
    /// The Sunday that ends the mockup week.
    private var sunday: Day { monday.adding(days: 6, calendar: calendar) }

    private func entry(
        _ name: String, _ slot: MealSlot, hour: Int, group: String = "", amount: Double = 1, unit: FoodUnit = .piece,
        _ nutrients: Nutrients
    ) -> FoodEntry {
        FoodEntry(id: UUID(), day: sunday, slot: slot, group: group, foodID: nil, name: name, amount: amount, unit: unit,
                  nutrients: nutrients, eatenAt: TestCalendar.date(2026, 11, 29, hour), loggedAt: .now, revision: 1, healthRevision: nil)
    }

    private func diary(
        _ entries: [FoodEntry], day: Day? = nil, goal: Nutrients? = Nutrients(energy: 2_300, protein: 150),
        bank: CalorieBank? = nil, meals: [FoodDiary.MealOption] = []
    ) -> FoodDiary {
        FoodDiary(day: day ?? sunday, entries: entries, goal: goal, energy: nil, kilograms: nil, profile: Profile(),
                  bank: bank, spread: .even, meals: meals)
    }

    private func mockupBank() throws -> CalorieBank {
        let eaten: [Double] = [2_050, 2_180, 1_920, 2_610, 2_240, 2_050, 1_441]
        let estimates: [Double] = [2_390, 2_455, 2_310, 2_520, 2_405, 2_560]
        let days = (0..<7).map { monday.adding(days: $0, calendar: calendar) }
        return try XCTUnwrap(CalorieBank.make(
            today: sunday, weekday: 2, goal: { _ in 2_300 },
            eaten: Dictionary(uniqueKeysWithValues: zip(days, eaten)),
            maintenance: Dictionary(uniqueKeysWithValues: zip(days, estimates)),
            bmr: 1_800, spread: .even, calendar: calendar
        ))
    }

    func testSavedMealEntriesShareOneLine() {
        let entries = [
            entry("Chicken", .lunch, hour: 13, group: "Chicken bowl", Nutrients(energy: 300, protein: 40)),
            entry("Eggs", .lunch, hour: 12, amount: 2, Nutrients(energy: 140, protein: 12)),
            entry("Rice", .lunch, hour: 13, group: "Chicken bowl", Nutrients(energy: 200, protein: 4)),
            entry("Tea", .snack, hour: 16, amount: 250, unit: .milliliter, Nutrients()),
        ]
        let model = FoodModel.make(diary(entries), today: sunday, calendar: calendar)
        XCTAssertEqual(model.meals.map(\.title), ["Breakfast", "Lunch", "Dinner", "Snack"])
        XCTAssertTrue(model.meals[0].lines.isEmpty)
        XCTAssertEqual(model.meals[1].lines, [
            FoodModel.Line(label: "Eggs", sub: "2 pieces", kcal: 140),
            FoodModel.Line(label: "Chicken bowl", sub: "2 items", kcal: 500),
        ])
        XCTAssertEqual(model.meals[1].kcal, 640)
        XCTAssertEqual(model.meals[3].lines, [FoodModel.Line(label: "Tea", sub: "250 ml", kcal: nil)])
        XCTAssertEqual(model.eaten, 640)
        XCTAssertEqual(model.remaining, 1_660)
        XCTAssertFalse(model.macros[0].complete)
        XCTAssertEqual(model.macros.map(\.name), ["Protein", "Carbs", "Fat", "Fibre"])
        XCTAssertEqual(model.macros[0].eaten, 56)
        XCTAssertEqual(model.macros[0].goal, 150)
        XCTAssertEqual(model.macros[0].amount, "56")
        XCTAssertEqual(model.macros[1].amount, "—", "no food gave carbs, so none is claimed")
        XCTAssertFalse(model.macros[1].known)
        XCTAssertTrue(model.summary.hasSuffix(" 1 item has no calories, so this is a little low."))
        XCTAssertNil(model.burned)
        XCTAssertNil(model.burnedNote)
    }

    func testCaffeineIsAFoodFieldInMilligramsButNotAGoal() {
        XCTAssertEqual(FoodForm.foodFields.last?.0, .caffeine)
        XCTAssertFalse(FoodForm.nutrientFields.contains { $0.0 == .caffeine })
        XCTAssertEqual(FoodForm.unitName(.caffeine), "mg")
        XCTAssertEqual(FoodForm.unitName(.protein), "g")
        XCTAssertEqual(FoodForm.problems(name: "Espresso", fields: [.energy: "2", .caffeine: "x"]), [.badNumber("Caffeine")])
        XCTAssertEqual(FoodForm.nutrients([.energy: "2", .caffeine: "63"]).caffeine, 63)
        XCTAssertEqual(Nutrients(energy: 2, caffeine: 40).scaled(by: 2.4).caffeine ?? 0, 96, accuracy: 1e-9)
        let entry = FoodEntry(id: UUID(), day: Day(year: 2026, month: 11, day: 28), slot: .breakfast, group: "", foodID: nil, name: "Coffee",
                              amount: 240, unit: .milliliter, nutrients: Nutrients(energy: 2, caffeine: 96), eatenAt: .now, loggedAt: .now,
                              revision: 1, healthRevision: nil)
        XCTAssertTrue(entry.healthSamples.contains { $0.field == .caffeine && $0.value == 96 })
    }

    func testSummaryWithoutAGoal() {
        let totals = NutrientTotals([Nutrients(energy: 500)])
        XCTAssertEqual(FoodModel.summary(totals, goal: nil), "You've eaten \(Format.number(500)) kcal. Tap Goal at the top to set a daily goal.")
        XCTAssertEqual(FoodModel.summary(totals, goal: 2_300), "You've eaten \(Format.number(500)) of your \(Format.number(2_300)) kcal goal.")
        for allowance in [3100.0, 2000.0] {
            let text = FoodModel.summary(totals, goal: 2300, allowance: allowance)
            XCTAssertEqual(text, "Eaten \(Format.number(500)) of \(Format.number(allowance)) kcal today. Base \(Format.number(2300)) · Bank \(Units().signedEnergy(allowance - 2300)) kcal.")
        }
        XCTAssertEqual(FoodModel.summary(totals, goal: 2_300, allowance: 2_300), FoodModel.summary(totals, goal: 2_300))
    }

    func testEachMealSaysWhereFoodGoes() {
        XCTAssertEqual(FoodModel.addTitle(.breakfast), "Add to breakfast")
        XCTAssertEqual(FoodModel.addLabel(.lunch), "Add lunch")
        XCTAssertEqual(FoodModel.addLabel(.snack), "Add a snack")
        XCTAssertEqual(FoodModel.usualTitle(.lunch), "Usually at lunch")
        XCTAssertEqual(FoodModel.usualTitle(.snack), "Usually as a snack")
    }

    func testCopyNamesTheDayItComesFrom() {
        let calendar = TestCalendar.utc
        let us = Locale(identifier: "en_US")
        let today = Day(year: 2026, month: 11, day: 28)
        XCTAssertEqual(FoodModel.copyTitle(.breakfast, from: today.adding(days: -1, calendar: calendar), today: today, calendar: calendar, locale: us),
                       "Copy yesterday's breakfast")
        XCTAssertEqual(FoodModel.copyTitle(.lunch, from: today.adding(days: -2, calendar: calendar), today: today, calendar: calendar, locale: us),
                       "Copy Thursday's lunch")
    }

    func testAddedBarSaysWhatWasAddedAndWhatIsLeft() {
        func entry(_ nutrients: Nutrients) -> FoodEntry {
            FoodEntry(id: UUID(), day: Day(year: 2026, month: 11, day: 28), slot: .lunch, group: "", foodID: nil, name: "Food", amount: 1,
                      unit: .gram, nutrients: nutrients, eatenAt: TestCalendar.date(2026, 11, 28, 12),
                      loggedAt: TestCalendar.date(2026, 11, 28, 12), revision: 1, healthRevision: nil)
        }
        let added = FoodPicker.added([entry(Nutrients(energy: 300, protein: 10)), entry(Nutrients(energy: 79, protein: 3))], before: [])
        XCTAssertEqual(FoodModel.addedLine(added), "2 added · 379 kcal · 13 g protein")
        XCTAssertEqual(FoodModel.addedLine(FoodPicker.added([entry(Nutrients())], before: [])), "1 added")

        func left(_ kcal: Double?, _ protein: Double?, isToday: Bool = true) -> String? {
            FoodModel.leftLine(kcal: kcal, protein: protein, added: added.nutrients, isToday: isToday)
        }
        XCTAssertEqual(left(879, 53), "500 kcal and 40 g protein left today")
        XCTAssertEqual(left(879, 13), "500 kcal left today")
        XCTAssertEqual(left(nil, 53), "40 g protein left today")
        XCTAssertEqual(left(300, 53, isToday: false), "79 kcal over the goal that day")
        XCTAssertNil(left(nil, nil))
    }

    func testGapWeightNeverReadsZero() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(FoodModel.gapWeight(-355.0 / 7_700, locale: locale), "under 0.1 kg")
        XCTAssertEqual(FoodModel.gapWeight(-1_590.0 / 7_700, locale: locale), "about 0.2 kg")
        XCTAssertEqual(FoodModel.gapWeight(0.06, locale: locale), "about 0.1 kg")
    }

    func testBankRowsForTheMockupWeek() throws {
        let model = FoodModel.make(diary([], bank: try mockupBank()), today: sunday, calendar: calendar)
        let bank = try XCTUnwrap(model.bank)
        XCTAssertEqual(bank.weekLeft, 1_609)
        XCTAssertEqual(bank.goal, 2_300)
        XCTAssertEqual(bank.allowance, 3_050)
        XCTAssertTrue(model.usesBank)
        XCTAssertEqual(model.remaining, 3_050)
        XCTAssertEqual(bank.bars.count, 7)
        XCTAssertEqual(bank.bars.last, FoodModel.Bar(label: "Today", eaten: 1_441, isToday: true))
        XCTAssertEqual(bank.rows.map(\.label), ["Goal for the week", "Eaten so far", "Less than you burned"])
        XCTAssertEqual(bank.rows[0].sub, "7 days × your \(Format.number(2_300)) goal")
        XCTAssertEqual(bank.rows[0].value, Format.number(16_100))
        XCTAssertEqual(bank.rows[2].value, Format.number(1_590))
        XCTAssertEqual(bank.since, "Since \(Format.weekday(monday, calendar: calendar))")
        let thursday = monday.adding(days: 3, calendar: calendar)
        XCTAssertEqual(bank.saved.label,
                       "Banked, \(Format.weekday(monday, calendar: calendar))–\(Format.weekday(sunday.adding(days: -1, calendar: calendar), calendar: calendar))")
        XCTAssertEqual(bank.saved.sub, "Under goal on 5 days, \(Format.number(310)) over on \(Format.weekday(thursday, calendar: calendar))")
        XCTAssertEqual(bank.saved.value, Format.signed(750))
        // The week's last day takes the whole bank, so there's nothing to choose.
        XCTAssertEqual(bank.today.sub, "Goal \(Format.number(2_300)) + all \(Format.number(750)) banked")
        XCTAssertEqual(bank.today.value, Format.number(3_050))
        XCTAssertTrue(bank.today.emphasised)
        XCTAssertNil(bank.choice)

        let earlier = FoodModel.make(diary([], day: monday, bank: try mockupBank()), today: sunday, calendar: calendar)
        XCTAssertNil(earlier.bank)
        XCTAssertFalse(earlier.usesBank)
        XCTAssertEqual(earlier.remaining, 2_300)
    }

    /// A Sunday week at 1,500 a day with 400 under on each of Sunday to Thursday: Friday shares the
    /// 2,000 banked with Saturday, or takes it all.
    func testFridayCanTakeTheWholeBank() throws {
        let sunday = Day(year: 2026, month: 12, day: 13)
        let friday = sunday.adding(days: 5, calendar: calendar)
        let eaten = Dictionary(uniqueKeysWithValues: (0..<5).map { (sunday.adding(days: $0, calendar: calendar), 1_100.0) })
        func week(_ spread: CalorieBank.Spread) throws -> CalorieBank {
            try XCTUnwrap(CalorieBank.make(today: friday, weekday: 1, goal: { _ in 1_500 }, eaten: eaten, maintenance: [:],
                                           bmr: 1_700, spread: spread, calendar: calendar))
        }
        let shared = FoodModel.bank(try week(.even), spread: .even, calendar: calendar)
        XCTAssertEqual(shared.since, "Since \(Format.weekday(sunday, calendar: calendar))")
        XCTAssertEqual(shared.saved.value, Format.signed(2_000))
        XCTAssertEqual(shared.today.value, Format.number(2_500))
        XCTAssertEqual(shared.today.sub, "Goal \(Format.number(1_500)) + \(Format.number(1_000)), a share of what's banked")
        XCTAssertEqual(shared.choice, FoodModel.Bank.Choice(daysLeft: 2, allToday: false))

        let all = FoodModel.bank(try week(.whole), spread: .even, allToday: true, calendar: calendar)
        XCTAssertEqual(all.today.value, Format.number(3_500))
        XCTAssertEqual(all.today.sub, "Goal \(Format.number(1_500)) + all \(Format.number(2_000)) banked")
        XCTAssertEqual(all.choice, FoodModel.Bank.Choice(daysLeft: 2, allToday: true))

        // All at once in Settings already gives today everything, so the card offers no choice.
        XCTAssertNil(FoodModel.bank(try week(.whole), spread: .whole, calendar: calendar).choice)
    }

    /// A goal under BMR is a deliberate deficit: the bank never lifts it, and going over stops at it.
    func testAGoalUnderBMRIsKept() throws {
        let sunday = Day(year: 2026, month: 12, day: 13)
        let monday = sunday.adding(days: 1, calendar: calendar)
        func today(eaten: Double?) throws -> FoodModel.Bank {
            let bank = try XCTUnwrap(CalorieBank.make(
                today: monday, weekday: 1, goal: { _ in 1_500 }, eaten: eaten.map { [sunday: $0] } ?? [:], maintenance: [:],
                bmr: 1_700, spread: .even, calendar: calendar))
            return FoodModel.bank(bank, spread: .even, calendar: calendar)
        }
        let fresh = try today(eaten: nil)
        XCTAssertEqual(fresh.allowance, 1_500)
        XCTAssertEqual(fresh.today.sub, "Your goal; nothing banked to add")
        XCTAssertNil(fresh.choice)
        let over = try today(eaten: 2_700)
        XCTAssertEqual(over.allowance, 1_500)
        XCTAssertEqual(over.today.sub, "Kept at your goal, as it's already under what your body burns at rest")
    }

    func testDinnerIdeasFitTheCaloriesLeft() {
        let breakfast = entry("Oats", .breakfast, hour: 8, Nutrients(energy: 1_500, protein: 100))
        let meals = [
            FoodDiary.MealOption(name: "Salmon plate", nutrients: Nutrients(energy: 600, protein: 45)),
            FoodDiary.MealOption(name: "Steak dinner", nutrients: Nutrients(energy: 900, protein: 60)),
            FoodDiary.MealOption(name: "Tofu stir-fry", nutrients: Nutrients(energy: 400, protein: 30)),
            FoodDiary.MealOption(name: "Salad", nutrients: Nutrients(energy: 200)),
        ]
        let dinner = FoodModel.make(diary([breakfast], meals: meals), today: sunday, calendar: calendar).dinner
        XCTAssertEqual(dinner?.protein, 50)
        XCTAssertEqual(dinner?.kcal, 800)
        XCTAssertEqual(dinner?.options.map(\.label), ["Salmon plate", "Tofu stir-fry"])

        let eaten = [breakfast, entry("Soup", .dinner, hour: 19, Nutrients(energy: 300, protein: 20))]
        XCTAssertNil(FoodModel.make(diary(eaten, meals: meals), today: sunday, calendar: calendar).dinner)
    }

    func testTodayCardBankLine() throws {
        let food = FoodToday(eaten: Nutrients(energy: 1_441), entryCount: 3, goal: Nutrients(energy: 2_300), maintenance: nil,
                             bank: try mockupBank())
        let line = try XCTUnwrap(FoodToday.bankLine(food))
        XCTAssertEqual(line, "\(Format.signed(750)) kcal banked this week")
        XCTAssertNil(FoodToday.bankLine(.empty))
    }

    func testFoodReadsInKilojoules() throws {
        let units = Units(energy: .kJ)
        XCTAssertEqual(FoodModel.summary(NutrientTotals([Nutrients(energy: 500)]), goal: nil, units: units),
                       "You've eaten \(Format.number(2_092)) kJ. Tap Goal at the top to set a daily goal.")

        let bank = try XCTUnwrap(FoodModel.make(diary([], bank: try mockupBank()), today: sunday, units: units, calendar: calendar).bank)
        XCTAssertEqual(bank.weekLeft, 1_609)
        XCTAssertEqual(bank.rows[0].sub, "7 days × your \(Format.number(9_623)) goal")
        XCTAssertEqual(bank.rows[0].value, Format.number(67_362))
        XCTAssertEqual(bank.saved.value, Format.signed(3_138))

        let food = FoodToday(eaten: Nutrients(energy: 1_441), entryCount: 3, goal: Nutrients(energy: 2_300), maintenance: 2_482,
                             bank: try mockupBank())
        let line = try XCTUnwrap(FoodToday.bankLine(food, units: units))
        XCTAssertEqual(line, "\(Format.signed(3_138)) kJ banked this week")

        let fuel = try XCTUnwrap(FuelLine.make(food, units: units))
        XCTAssertEqual(fuel.unit, "kJ")
        XCTAssertEqual(fuel.eaten, 1_441)
        XCTAssertEqual(fuel.note, "Your goal is 761 kJ less than you've burned so far.")
    }

    func testTheBodyGoalsRateSaysWhatToEatToday() throws {
        let cut = GoalPhase(phase: .cut, startDay: Day(year: 2026, month: 12, day: 1), ratePerWeek: -0.5)
        XCTAssertEqual(try XCTUnwrap(FuelLine.plannedGap(cut)), 550, accuracy: 0.001)
        XCTAssertNil(FuelLine.plannedGap(GoalPhase(phase: .maintain, startDay: cut.startDay, ratePerWeek: 0)))
        XCTAssertNil(FuelLine.plannedGap(GoalPhase(phase: .cut, startDay: cut.startDay)))
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(FuelLine.plan(eaten: 1_427, burn: 3_036, gap: 550, locale: us),
                       "For your cut's 550 a day under today's burn, eat about 2,486 kcal (1,059 more).")
        XCTAssertEqual(FuelLine.plan(eaten: 3_000, burn: 3_036, gap: -275, locale: us),
                       "For your bulk's 275 a day over today's burn, eat about 3,311 kcal (311 more).")
        XCTAssertEqual(FuelLine.plan(eaten: 2_600, burn: 3_036, gap: 550, locale: us),
                       "For your cut's 550 a day under today's burn, eat about 2,486 kcal (114 past it).")
        var food = FoodToday(eaten: Nutrients(energy: 1_427), entryCount: 2, goal: Nutrients(energy: 2_700), maintenance: 2_752, bank: nil)
        food.byMidnight = 3_036
        food.plannedGap = 550
        XCTAssertEqual(FuelLine.make(food, locale: us)?.plan, "For your cut's 550 a day under today's burn, eat about 2,486 kcal (1,059 more).")
        XCTAssertNil(FuelLine.make(food, isToday: false, locale: us)?.plan)
    }

    func testFuelLineIsEatenAgainstTheGoalWithTheBurnInWords() throws {
        let us = Locale(identifier: "en_US")
        let food = FoodToday(eaten: Nutrients(energy: 1_441), entryCount: 3, goal: Nutrients(energy: 2_300), maintenance: 2_482,
                             bank: nil, appleEnergy: 2_615)
        let line = try XCTUnwrap(FuelLine.make(food, locale: us))
        XCTAssertEqual(line.scale, 2_300)
        XCTAssertFalse(line.isOver)
        XCTAssertEqual(line.eatenText, "Eaten 1,441 of 2,300 kcal")
        XCTAssertEqual(line.burned, "Burned 2,482 so far")
        XCTAssertEqual(line.note, "Your goal is 182 kcal less than you've burned so far.")

        let over = try XCTUnwrap(FuelLine.make(FoodToday(eaten: Nutrients(energy: 2_600), entryCount: 4, goal: Nutrients(energy: 2_300),
                                                         maintenance: 2_482, bank: nil), locale: us))
        XCTAssertTrue(over.isOver)
        XCTAssertEqual(over.scale, 2_600)
        XCTAssertEqual(over.note, "You've eaten 118 kcal more than you've burned so far.")

        var tonight = food
        tonight.byMidnight = 2_950
        XCTAssertEqual(try XCTUnwrap(FuelLine.make(tonight, locale: us)).burned, "Burned 2,482 so far · about 2,950 by midnight")
        XCTAssertEqual(try XCTUnwrap(FuelLine.make(tonight, isToday: false, locale: us)).burned, "Burned 2,482 kcal")
        // Today's note sets the goal against the day's whole burn, so a morning's goal doesn't read
        // as far more than the body uses; a past day keeps what was burned.
        XCTAssertEqual(try XCTUnwrap(FuelLine.make(tonight, locale: us)).note, "Your goal is 650 kcal less than you'll burn by midnight.")
        var morning = food
        morning.byMidnight = 2_300
        XCTAssertEqual(try XCTUnwrap(FuelLine.make(morning, locale: us)).note, "Your goal is what you'll burn by midnight.")
        XCTAssertEqual(FuelLine.note(eaten: 2_600, goal: 2_300, estimate: 900, byMidnight: 2_500),
                       "You've eaten 100 kcal more than you'll burn by midnight.")
        XCTAssertEqual(FuelLine.note(eaten: 700, goal: nil, estimate: 500, isToday: false, byMidnight: nil), "You ate 200 kcal more than you burned.")
    }

    func testFuelLineWithPartsMissing() throws {
        XCTAssertNil(FuelLine.make(.empty))
        XCTAssertEqual(FuelLine.note(eaten: 400, goal: 500, estimate: nil), "")
        XCTAssertEqual(FuelLine.note(eaten: 400, goal: nil, estimate: 500), "You've eaten 100 kcal less than you've burned so far.")
        XCTAssertEqual(FuelLine.note(eaten: 0, goal: 500, estimate: 500), "Your goal is what you've burned so far.")
        XCTAssertEqual(FuelLine.note(eaten: 700, goal: nil, estimate: 500, isToday: false), "You ate 200 kcal more than you burned.")
        let goalOnly = try XCTUnwrap(FuelLine.make(FoodToday(eaten: Nutrients(), entryCount: 0, goal: Nutrients(energy: 500),
                                                             maintenance: nil, bank: nil)))
        XCTAssertEqual(goalOnly.eaten, 0)
        XCTAssertNil(goalOnly.burned)
    }

    func testProteinByMealCountsTheMealsThatReachTheTarget() throws {
        let entries = [
            entry("Eggs", .breakfast, hour: 8, Nutrients(protein: 20)),
            entry("Yogurt", .breakfast, hour: 8, Nutrients(protein: 14)),
            entry("Apple", .snack, hour: 11, Nutrients(energy: 95)),
            entry("Chicken", .lunch, hour: 13, Nutrients(protein: 28)),
            entry("Salmon", .dinner, hour: 19, Nutrients(protein: 41)),
        ]
        // 0.4 g/kg of 78 kg is 31.2 g, read as 31 g.
        let meals = try XCTUnwrap(ProteinMeals.make(entries, kilograms: 78))
        XCTAssertEqual(meals.target, 31)
        XCTAssertEqual(meals.meals.map(\.slot), [.breakfast, .lunch, .dinner])
        XCTAssertEqual(meals.meals.map(\.grams), [34, 28, 41])
        XCTAssertEqual(meals.headline(isToday: true), "2 meals reached 31 g today")
        XCTAssertEqual(ProteinMeals.make(Array(entries[2...3]), kilograms: 78)?.headline(isToday: false), "No meal reached 31 g")
        XCTAssertNil(ProteinMeals.make(entries, kilograms: nil))
        XCTAssertNil(ProteinMeals.make([entries[2]], kilograms: 78))
    }

    func testServingLinesSayTheWeightOnce() {
        func line(_ label: String, _ amount: Double) -> String {
            ServingText.line(Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 100), servingAmount: amount, servingLabel: label), amount: amount)
        }
        XCTAssertEqual(line("30g", 30), "30 g")
        XCTAssertEqual(line("150.0 g", 150), "150 g")
        XCTAssertEqual(line("1 pieces", 14.2), "1 piece · 14.2 g")
        XCTAssertEqual(line("1 scoop (30 g)", 30), "1 scoop (30 g)")
        XCTAssertEqual(line("1 scoop", 30), "1 scoop · 30 g")
        XCTAssertEqual(line("", 30), "Serving · 30 g")
        XCTAssertEqual(ServingText.tidy("1.05 g"), "1.05 g")
        XCTAssertEqual(ServingText.line(Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 100)), amount: 100), "Per 100 g")
    }

    @MainActor
    func testGroupPortionEditScalesAmountsAndRejectsStaleInputs() throws {
        let store = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: store, storeError: nil)
        let entries = [entry("Oats", .breakfast, hour: 8, Nutrients(energy: 300)),
                       entry("Yogurt", .breakfast, hour: 8, Nutrients(energy: 150))]
        let records = RecordStore<FoodEntry>(context: store.mainContext)
        try records.saveTogether(entries)
        XCTAssertTrue(data.scaleMeal(entries, by: 0.5))
        XCTAssertEqual(try records.value(entries[0].id)?.nutrients.energy, 150)
        XCTAssertFalse(data.scaleMeal(entries, by: 2))
        XCTAssertEqual(try records.value(entries[1].id)?.amount, 0.5)
    }

    func testAnEmptyDayHasEatenNoneOfAMacro() {
        XCTAssertEqual(FoodModel.make(diary([]), today: sunday, calendar: calendar).macros[1].amount, "0")
    }

    func testTheUnitIsSingularForOne() {
        XCTAssertEqual(FoodModel.unitName(.portion, count: 1), "portion")
        XCTAssertEqual(FoodModel.unitName(.portion, count: 2), "portions")
        XCTAssertEqual(FoodModel.unitName(.piece, count: nil), "pieces")
        XCTAssertEqual(FoodModel.unitName(.gram, count: 1), "g")
    }
}
