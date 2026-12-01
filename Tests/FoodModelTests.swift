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
        FoodDiary(day: day ?? sunday, entries: entries, goal: goal, maintenance: nil, kilograms: nil, profile: Profile(),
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

    func testTitlesNameTodayAndYesterday() {
        let date = Format.shortDate(sunday, calendar: calendar)
        XCTAssertEqual(FoodModel.title(sunday, today: sunday, calendar: calendar), "Today, \(date)")
        let saturday = sunday.adding(days: -1, calendar: calendar)
        XCTAssertEqual(FoodModel.title(saturday, today: sunday, calendar: calendar),
                       "Yesterday, \(Format.shortDate(saturday, calendar: calendar))")
        let friday = sunday.adding(days: -2, calendar: calendar)
        XCTAssertEqual(FoodModel.title(friday, today: sunday, calendar: calendar),
                       "\(Format.weekday(friday, calendar: calendar)), \(Format.shortDate(friday, calendar: calendar))")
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
        XCTAssertEqual(model.macros.map(\.name), ["Protein", "Carbs", "Fat", "Fibre"])
        XCTAssertEqual(model.macros[0].eaten, 56)
        XCTAssertEqual(model.macros[0].goal, 150)
        XCTAssertTrue(model.summary.hasSuffix(" 1 item has no calories, so this is a little low."))
        XCTAssertTrue(model.maintenance.isEmpty)
        XCTAssertNil(model.maintenanceNote)
    }

    func testSummaryWithoutAGoal() {
        let totals = NutrientTotals([Nutrients(energy: 500)])
        XCTAssertEqual(FoodModel.summary(totals, goal: nil), "You've eaten \(Format.number(500)) kcal. Tap Goal at the top to set a daily goal.")
        XCTAssertEqual(FoodModel.summary(totals, goal: 2_300), "You've eaten \(Format.number(500)) of your \(Format.number(2_300)) kcal goal.")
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

    func testBankTextSaysSavedOrOver() {
        XCTAssertEqual(FoodModel.bankText(750), "\(Format.signed(750)) saved")
        XCTAssertEqual(FoodModel.bankText(-310), "\(Format.number(310)) over")
    }

    func testBankRowsForTheMockupWeek() throws {
        let model = FoodModel.make(diary([], bank: try mockupBank()), today: sunday, calendar: calendar)
        let bank = try XCTUnwrap(model.bank)
        XCTAssertEqual(bank.weekLeft, 1_609)
        XCTAssertEqual(bank.goal, 2_300)
        XCTAssertEqual(bank.allowance, 3_050)
        XCTAssertEqual(bank.bars.count, 7)
        XCTAssertEqual(bank.bars.last, FoodModel.Bar(label: "Today", eaten: 1_441, isToday: true))
        XCTAssertEqual(bank.rows.map(\.label), [
            "Goal for the week", "Eaten so far",
            "Saved, \(Format.weekday(monday, calendar: calendar))–\(Format.weekday(sunday.adding(days: -1, calendar: calendar), calendar: calendar))",
            "You can eat today", "Less than you burned",
        ])
        XCTAssertEqual(bank.rows[0].sub, "7 days × your \(Format.number(2_300)) goal")
        XCTAssertEqual(bank.rows[0].value, Format.number(16_100))
        let thursday = monday.adding(days: 3, calendar: calendar)
        XCTAssertEqual(bank.rows[2].sub, "Under goal on 5 days, \(Format.number(310)) over on \(Format.weekday(thursday, calendar: calendar))")
        XCTAssertEqual(bank.rows[2].value, Format.signed(750))
        XCTAssertEqual(bank.rows[3].sub, "Goal \(Format.number(2_300)) + what's saved")
        XCTAssertEqual(bank.rows[3].value, Format.number(3_050))
        XCTAssertTrue(bank.rows[3].emphasised)
        XCTAssertEqual(bank.rows[4].value, Format.number(1_590))

        let earlier = FoodModel.make(diary([], day: monday, bank: try mockupBank()), today: sunday, calendar: calendar)
        XCTAssertNil(earlier.bank)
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
        XCTAssertEqual(line.text, "This week: \(Format.signed(750)) saved · \(Format.number(1_609)) left for today")
        XCTAssertEqual(line.sub, "\(Format.number(14_491)) of \(Format.number(16_100))")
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
        XCTAssertEqual(bank.rows[2].value, Format.signed(3_138))

        let food = FoodToday(eaten: Nutrients(energy: 1_441), entryCount: 3, goal: Nutrients(energy: 2_300), maintenance: 2_482,
                             bank: try mockupBank())
        let line = try XCTUnwrap(FoodToday.bankLine(food, units: units))
        XCTAssertEqual(line.text, "This week: \(Format.signed(3_138)) saved · \(Format.number(6_732)) left for today")
        XCTAssertEqual(line.sub, "\(Format.number(60_630)) of \(Format.number(67_362))")

        let fuel = try XCTUnwrap(FuelLine.make(food, units: units))
        XCTAssertEqual(fuel.unit, "kJ")
        XCTAssertEqual(fuel.eaten, 1_441)
        XCTAssertEqual(fuel.note, "You can eat \(Format.number(3_594)) kJ more and stay on goal. Your goal is 761 less than you've burned so far.")
    }

    func testMaintenanceReadsInTheChosenUnits() {
        let estimate = Maintenance(bmr: 1_800, walking: 100, running: 200, digestion: 150, walkingKilometres: 5, runKilometres: 8,
                                   appleEnergy: 2_500, otherWorkoutEnergy: 100)
        let loaded = FoodDiary(day: sunday, entries: [], goal: Nutrients(energy: 2_300), maintenance: .ready(estimate),
                               kilograms: 80, profile: Profile(), bank: nil, spread: .even, meals: [])
        let rows = FoodModel.maintenance(loaded, isToday: true, units: Units(distance: .mi, energy: .kJ), calendar: calendar)
        XCTAssertEqual(rows.map(\.value), ([7_531, 418, 837, 628, 9_414, 10_460] as [Double]).map { Format.number($0) })
        XCTAssertEqual(rows[1].sub, "\(Format.number(3.1, digits: 1)) mi outside runs")
        XCTAssertEqual(rows[2].sub, "\(Format.number(5.0, digits: 1)) mi run, with its climb")
    }

    func testFuelLineMarksAndNote() throws {
        let food = FoodToday(eaten: Nutrients(energy: 1_441), entryCount: 3, goal: Nutrients(energy: 2_300), maintenance: 2_482,
                             bank: nil, appleEnergy: 2_615)
        let line = try XCTUnwrap(FuelLine.make(food))
        XCTAssertEqual(line.above.map(\.kind), [.eaten, .goal])
        XCTAssertEqual(line.below.map(\.kind), [.estimate, .apple])
        XCTAssertEqual(line.scale, 2_615 * 1.03, accuracy: 0.001)
        XCTAssertEqual(line.note, "You can eat \(Format.number(859)) kcal more and stay on goal. Your goal is 182 less than you've burned so far.")

        let over = try XCTUnwrap(FuelLine.make(FoodToday(eaten: Nutrients(energy: 2_600), entryCount: 4, goal: Nutrients(energy: 2_300),
                                                         maintenance: 2_482, bank: nil)))
        XCTAssertEqual(over.above.map(\.kind), [.goal, .eaten])
        XCTAssertEqual(over.below.map(\.kind), [.estimate])
        XCTAssertEqual(over.note, "You're 300 kcal over your goal, 118 more than you've burned so far.")
    }

    func testFuelLineWithPartsMissing() throws {
        XCTAssertNil(FuelLine.make(.empty))
        XCTAssertEqual(FuelLine.note(eaten: 400, goal: 500, estimate: nil), "You can eat 100 kcal more and stay on goal.")
        XCTAssertEqual(FuelLine.note(eaten: 400, goal: nil, estimate: 500), "You've eaten 400 kcal, 100 less than you've burned so far.")
        XCTAssertEqual(FuelLine.note(eaten: 0, goal: 500, estimate: 500),
                       "You can eat 500 kcal more and stay on goal. Your goal is what you've burned so far.")
        let goalOnly = try XCTUnwrap(FuelLine.make(FoodToday(eaten: Nutrients(), entryCount: 0, goal: Nutrients(energy: 500),
                                                             maintenance: nil, bank: nil)))
        XCTAssertEqual(goalOnly.eaten, 0)
        XCTAssertTrue(goalOnly.below.isEmpty)
    }

    func testFuelLineLabelsStayInsideAndApart() {
        XCTAssertEqual(FuelLine.positions([50], widths: [20], total: 100), [40])
        XCTAssertEqual(FuelLine.positions([0], widths: [20], total: 100), [0])
        XCTAssertEqual(FuelLine.positions([100], widths: [20], total: 100), [80])
        XCTAssertEqual(FuelLine.positions([20, 70], widths: [20, 20], total: 100), [10, 60])
        // Overlapping: the left one moves first, the right one takes what's left.
        XCTAssertEqual(FuelLine.positions([88, 95], widths: [20, 20], total: 100), [52, 80])
        XCTAssertEqual(FuelLine.positions([2, 8], widths: [20, 20], total: 100), [0, 28])
    }
}
