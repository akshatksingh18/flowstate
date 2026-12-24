import SwiftData
import XCTest
@testable import FlowState

final class FoodTests: XCTestCase {
    private let day = Day(year: 2026, month: 11, day: 28)
    private let eggs = Food(name: "Eggs", unit: .piece, nutrientsPerBase: Nutrients(energy: 72, protein: 6.3, carbs: 0.4, fat: 4.8))
    private let oats = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 389, protein: 16.9, carbs: 66.3, fat: 6.9, fiber: 10.6))

    func testTotalsKeepUnknownsVisible() {
        let totals = NutrientTotals([eggs.nutrients(amount: 2), oats.nutrients(amount: 50)])
        XCTAssertEqual(totals.total.energy ?? 0, 144 + 194.5, accuracy: 0.001)
        XCTAssertEqual(totals.total.fiber ?? 0, 5.3, accuracy: 0.001)
        XCTAssertEqual(totals.missing, [.fiber: 1])
        XCTAssertFalse(totals.isComplete(.fiber))
        XCTAssertTrue(totals.isComplete(.protein))
        // A food without caffeine adds none; a recipe with coffee keeps its caffeine.
        XCTAssertTrue(totals.isComplete(.caffeine))
        XCTAssertEqual(NutrientTotals([Nutrients(energy: 2, caffeine: 96), Nutrients(energy: 60)]).total.caffeine, 96)
    }

    @MainActor
    func testLogPlacesEntriesInsideTheirDay() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        let now = TestCalendar.date(2026, 11, 28, 9, 30)
        let breakfast = try log.log(eggs, amount: 3, slot: .breakfast, on: day, now: now)
        let late = try log.log(oats, amount: 40, slot: .snack, on: day.adding(days: -1, calendar: TestCalendar.utc), now: now)

        XCTAssertEqual(breakfast.eatenAt, now)
        XCTAssertEqual(late.eatenAt, TestCalendar.date(2026, 11, 27, 12))
        XCTAssertEqual(try log.entries(on: day).map(\.name), ["Eggs"])
        XCTAssertEqual(try log.totals(on: day).total.protein ?? 0, 18.9, accuracy: 0.001)
        XCTAssertThrowsError(try log.log(eggs, amount: 0, slot: .lunch, on: day)) { XCTAssertEqual($0 as? FoodLog.Failure, .invalidAmount) }
    }

    @MainActor
    func testEditsBumpRevisionAndDeletesLeaveTombstones() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let context = container.mainContext
        let log = FoodLog(context: context, calendar: TestCalendar.utc)
        let entry = try log.log(oats, amount: 50, slot: .breakfast, on: day, now: TestCalendar.date(2026, 11, 28, 8))
        XCTAssertTrue(entry.needsHealthWrite)

        try log.update(entry, amount: 100)
        let edited = try XCTUnwrap(log.entries(on: day).first)
        XCTAssertEqual(edited.revision, 2)
        XCTAssertEqual(edited.nutrients.energy ?? 0, 389, accuracy: 0.001)

        // Never written to Health: deleting leaves nothing to remove there.
        try log.delete(edited)
        XCTAssertEqual(try RecordStore<HealthTombstone>(context: context).all().count, 0)

        var written = try log.log(eggs, amount: 1, slot: .lunch, on: day)
        written.healthRevision = written.revision
        try RecordStore<FoodEntry>(context: context).save(written)
        XCTAssertFalse(written.needsHealthWrite)
        try log.delete(written)
        let tombstone = try XCTUnwrap(RecordStore<HealthTombstone>(context: context).all().first)
        XCTAssertEqual(tombstone.syncIdentifiers, FoodEntry.syncIdentifiers(written.id))
        XCTAssertEqual(tombstone.syncIdentifiers.count, Nutrient.allCases.count)
    }

    @MainActor
    func testSavedMealLogsEveryItemUnderItsName() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        try log.save(eggs)
        try log.save(oats)
        let meal = SavedMeal(id: UUID(), name: " Usual breakfast ", slot: .breakfast,
                             items: [.init(foodID: eggs.id, amount: 2), .init(foodID: oats.id, amount: 60)], createdAt: .now)
        try log.save(meal)
        let saved = try XCTUnwrap(log.meals().first)
        XCTAssertEqual(saved.name, "Usual breakfast")

        let entries = try log.log(saved, on: day, now: TestCalendar.date(2026, 11, 28, 7))
        XCTAssertEqual(entries.map(\.name), ["Eggs", "Oats"])
        XCTAssertEqual(Set(entries.map(\.group)), ["Usual breakfast"])

        try log.deleteFood(oats.id)
        XCTAssertThrowsError(try log.log(saved, on: day)) { XCTAssertEqual($0 as? FoodLog.Failure, .unknownFood(self.oats.id)) }
    }

    @MainActor
    func testQuickAddLogsCaloriesWithoutAFood() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        let now = TestCalendar.date(2026, 11, 28, 13)
        let lunch = try log.quickAdd(Nutrients(energy: 650, protein: 30), slot: .lunch, on: day, now: now)
        XCTAssertNil(lunch.foodID)
        XCTAssertEqual(lunch.name, "Quick add")
        XCTAssertEqual(lunch.amount, 1)
        XCTAssertEqual(lunch.unit, .portion)
        XCTAssertEqual(lunch.eatenAt, now)
        XCTAssertTrue(lunch.needsHealthWrite)
        XCTAssertNil(lunch.nutrients.carbs, "a blank macro stays unknown")
        XCTAssertEqual(try log.quickAdd(Nutrients(energy: 300), name: "  Burrito bowl ", slot: .dinner, on: day, now: now).name, "Burrito bowl")
        XCTAssertEqual(try log.totals(on: day).total.energy, 950)
        XCTAssertTrue(try log.foods().isEmpty, "no food is made")
        XCTAssertThrowsError(try log.quickAdd(Nutrients(protein: 20), slot: .lunch, on: day)) { XCTAssertEqual($0 as? FoodLog.Failure, .invalidAmount) }
        XCTAssertThrowsError(try log.quickAdd(Nutrients(energy: 0), slot: .lunch, on: day))
        // Add again today logs it once more as eaten, still without a food.
        let tomorrow = day.adding(days: 1, calendar: TestCalendar.utc)
        let again = try XCTUnwrap(log.copy([lunch], to: lunch.slot, on: tomorrow, now: TestCalendar.date(2026, 11, 29, 13)).first)
        XCTAssertNil(again.foodID)
        XCTAssertEqual(again.nutrients, lunch.nutrients)
        XCTAssertEqual(try log.entries(on: tomorrow).map(\.name), ["Quick add"])
    }

    @MainActor
    func testAStarIsSavedWithTheFood() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        try log.save(oats)
        XCTAssertEqual(try log.foods().first?.favorite, nil)
        var starred = oats
        starred.favorite = true
        try log.save(starred)
        XCTAssertEqual(try log.foods().map(\.isFavorite), [true])
    }

    func testQuickAddFormNeedsCaloriesAndReadsTheRest() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(QuickAddForm.fields.map(\.0), [.energy, .protein, .carbs, .fat])
        XCTAssertEqual(QuickAddForm.problems([:], locale: us), ["Type the calories."])
        XCTAssertEqual(QuickAddForm.problems([.energy: "0"], locale: us), ["Type the calories."])
        XCTAssertEqual(QuickAddForm.problems([.energy: "500", .fat: "lots"], locale: us), ["Fat isn't a number."])
        XCTAssertNil(QuickAddForm.nutrients([.protein: "30"], locale: us))
        XCTAssertEqual(QuickAddForm.nutrients([.energy: "650", .protein: "30", .carbs: ""], locale: us),
                       Nutrients(energy: 650, protein: 30))
        // Typed in kJ, stored as kcal.
        XCTAssertEqual(QuickAddForm.nutrients([.energy: "4184"], units: Units(energy: .kJ), locale: us)?.energy ?? 0, 1_000, accuracy: 0.001)
        XCTAssertNil(QuickAddForm.macroNote([.energy: "650"], locale: us))
        XCTAssertEqual(QuickAddForm.macroNote([.protein: "30", .carbs: "60", .fat: "20"], locale: us),
                       "Protein, carbs and fat make about 540 kcal.")
    }

    @MainActor
    func testCopiedMealIsNewEntriesWithTheLoggedNutrients() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        let yesterday = day.adding(days: -1, calendar: TestCalendar.utc)
        var old = try log.log(oats, amount: 50, slot: .breakfast, on: yesterday, group: "Bowl", now: TestCalendar.date(2026, 11, 27, 8))
        old.healthRevision = old.revision
        try RecordStore<FoodEntry>(context: container.mainContext).save(old)

        let now = TestCalendar.date(2026, 11, 28, 9)
        let copied = try XCTUnwrap(log.copy(log.entries(on: yesterday), to: .snack, on: day, now: now).first)
        XCTAssertNotEqual(copied.id, old.id)
        XCTAssertEqual(copied.slot, .snack)
        XCTAssertEqual(copied.group, "Bowl")
        XCTAssertEqual(copied.nutrients, old.nutrients)
        XCTAssertEqual(copied.eatenAt, now)
        XCTAssertTrue(copied.needsHealthWrite)
        XCTAssertEqual(try log.entries(on: yesterday).map(\.id), [old.id])
        XCTAssertEqual(try log.entries(on: day).map(\.id), [copied.id])
    }

    @MainActor
    func testGoalInForceIsTheLatestStartedOnOrBeforeTheDay() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        try log.setGoal(Nutrients(energy: 2_400), from: Day(year: 2026, month: 11, day: 1))
        try log.setGoal(Nutrients(energy: 2_200), from: day)
        try log.setGoal(Nutrients(energy: 2_100), from: day)

        XCTAssertNil(try log.goal(on: Day(year: 2026, month: 10, day: 31)))
        XCTAssertEqual(try log.goal(on: Day(year: 2026, month: 11, day: 27))?.targets.energy, 2_400)
        XCTAssertEqual(try log.goal(on: day)?.targets.energy, 2_100)
        XCTAssertEqual(try RecordStore<NutritionGoal>(context: container.mainContext).all().count, 2)

        try log.setGoal(Nutrients(), from: day)
        XCTAssertNil(try log.goal(on: day), "every target blank is no goal")
        XCTAssertEqual(try log.goal(on: Day(year: 2026, month: 11, day: 27))?.targets.energy, 2_400)
    }

    func testEntryWritesOnlyKnownNutrients() {
        let entry = FoodEntry(id: UUID(), day: day, slot: .lunch, group: "", foodID: nil, name: "Eggs", amount: 2, unit: .piece,
                              nutrients: eggs.nutrients(amount: 2), eatenAt: TestCalendar.date(2026, 11, 28, 13), loggedAt: .now,
                              revision: 3, healthRevision: 2)
        let samples = entry.healthSamples
        XCTAssertEqual(samples.map(\.field), [.energy, .protein, .carbs, .fat])
        XCTAssertEqual(Set(samples.map(\.version)), [3])
        XCTAssertEqual(Set(samples.map(\.foodName)), ["Eggs"])
        XCTAssertEqual(samples.first?.syncIdentifier, "flowstate.foodEntry.\(entry.id.uuidString).energy")
        XCTAssertEqual(HealthSample.field(of: samples[1].syncIdentifier), .protein)
        XCTAssertNil(HealthSample.field(of: "com.other.app.energy"))
    }

    /// A late snack logged in London stays on its day when the phone is in Tokyo or Los Angeles.
    @MainActor
    func testEntriesKeepTheirDayInAnotherTimeZone() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        var london = TestCalendar.utc
        london.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/London"))
        let evening = day.adding(days: -1, calendar: london)
        _ = try FoodLog(context: container.mainContext, calendar: london)
            .log(oats, amount: 40, slot: .snack, on: evening, now: TestCalendar.date(2026, 11, 27, 23, 30))
        for zone in ["Asia/Tokyo", "America/Los_Angeles"] {
            var away = london
            away.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            let log = FoodLog(context: container.mainContext, calendar: away)
            XCTAssertEqual(try log.entries(on: evening).map(\.name), ["Oats"], zone)
            XCTAssertTrue(try log.entries(on: day).isEmpty, zone)
        }
    }

    // MARK: Eating window

    private func meal(_ day: Day, _ hour: Int, _ minute: Int = 0, kcal: Double) -> FoodEntry {
        FoodEntry(id: UUID(), day: day, slot: .lunch, group: "", foodID: nil, name: "Food", amount: 1, unit: .piece,
                  nutrients: Nutrients(energy: kcal), eatenAt: TestCalendar.date(day.year, day.month, day.day, hour, minute),
                  loggedAt: .now, revision: 1, healthRevision: nil)
    }

    func testTheEatingWindowRunsFromTheFirstToTheLastMeal() throws {
        let window = try XCTUnwrap(EatingWindow.day([meal(day, 7, kcal: 5), meal(day, 8, kcal: 520), meal(day, 13, 5, kcal: 780),
                                                     meal(day, 22, 40, kcal: 1_110), meal(day, 23, kcal: 20)]))
        XCTAssertEqual(window.first, TestCalendar.date(2026, 11, 28, 8), "a black coffee before breakfast doesn't open it")
        XCTAssertEqual(window.last, TestCalendar.date(2026, 11, 28, 22, 40), "nor does a tea after dinner close it")
        XCTAssertEqual(window.seconds, 14 * 3_600 + 40 * 60)
        XCTAssertEqual(EatingWindow.mealMinimum, AutoTags.mealMinimum, "the same line as Late meal")
        XCTAssertNil(EatingWindow.day([meal(day, 8, kcal: 520)]), "one meal is no window")
        XCTAssertNil(EatingWindow.day([]))
    }

    func testTheWeekAveragesTheSevenDaysBefore() throws {
        let calendar = TestCalendar.utc
        let before = (1...4).flatMap { back -> [FoodEntry] in
            let other = day.adding(days: -back, calendar: calendar)
            return [meal(other, 8, kcal: 400), meal(other, 8 + 10 + back, kcal: 600)]
        }
        let today = [meal(day, 8, kcal: 520), meal(day, 13, 5, kcal: 780)]
        let week = try XCTUnwrap(EatingWindow.week(before + today, day: day, calendar: calendar))
        XCTAssertEqual(week.days, 4)
        XCTAssertEqual(try XCTUnwrap(week.average), 12.5 * 3_600, accuracy: 0.001, "11, 12, 13 and 14 hours")
        XCTAssertEqual(EatingWindowPanel.sub(week, isToday: true, calendar: calendar),
                       "08:00 to 13:05 so far · the 7 days before averaged 12h 30m")
        let few = try XCTUnwrap(EatingWindow.week(Array(before.prefix(4)) + today, day: day, calendar: calendar))
        XCTAssertNil(few.average, "2 days are too few to average")
        XCTAssertEqual(EatingWindowPanel.sub(few, isToday: false, calendar: calendar), "08:00 to 13:05")
        XCTAssertNil(EatingWindow.week(before, day: day, calendar: calendar), "no row on a day without a window")
    }

    // MARK: Water

    @MainActor
    func testWaterIsAddedOnItsDayAndLeavesHealthWhenDeleted() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let context = container.mainContext
        let log = WaterLog(context: context, calendar: TestCalendar.utc)
        let now = TestCalendar.date(2026, 11, 28, 14, 20)
        let glass = try log.add(250, on: day, now: now)
        XCTAssertEqual(glass.drankAt, now)
        let yesterday = try log.add(500, on: day.adding(days: -1, calendar: TestCalendar.utc), now: now)
        XCTAssertEqual(yesterday.drankAt, TestCalendar.date(2026, 11, 27, 12), "another day's water counts at its noon")
        XCTAssertEqual(try log.drinks(on: day).map(\.millilitres), [250])
        XCTAssertTrue(glass.needsHealthWrite)
        XCTAssertEqual(glass.healthSamples.map(\.field), [.water])
        XCTAssertEqual(glass.healthSamples.first?.value, 250)
        XCTAssertEqual(glass.healthSamples.first?.syncIdentifier, "flowstate.water.\(glass.id.uuidString).water")

        try log.delete(glass.id)
        XCTAssertTrue(try RecordStore<HealthTombstone>(context: context).all().isEmpty, "never written, nothing to remove")
        var written = yesterday
        written.healthRevision = written.revision
        try RecordStore<WaterDrink>(context: context).save(written)
        try log.delete(written.id)
        XCTAssertEqual(try RecordStore<HealthTombstone>(context: context).all().first?.syncIdentifiers, WaterDrink.syncIdentifiers(written.id))
    }

    @MainActor
    func testAddingWaterOffersUndo() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let now = TestCalendar.date(2026, 11, 28, 9)
        let undo = try XCTUnwrap(data.addWater(330, on: day, now: now, calendar: TestCalendar.utc))
        XCTAssertEqual(data.water(on: day, calendar: TestCalendar.utc).map(\.millilitres), [330])
        XCTAssertTrue(undo())
        XCTAssertTrue(data.water(on: day, calendar: TestCalendar.utc).isEmpty)
    }

    func testWaterReadsInTheDistanceUnit() {
        XCTAssertEqual(WaterAmounts.buttons(.km), [250, 500])
        XCTAssertEqual(WaterAmounts.buttons(.mi).map { ($0 * 10).rounded() / 10 }, [236.6, 473.2], "8 and 16 fl oz")
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(WaterWords.amount(250, .km, locale: locale), "250\u{00A0}ml")
        XCTAssertEqual(WaterWords.amount(1_250, .km, locale: locale), "1.25\u{00A0}L")
        XCTAssertEqual(WaterWords.amount(1_500, .km, locale: locale), "1.5\u{00A0}L")
        XCTAssertEqual(WaterWords.amount(1_250, .mi, locale: locale), "42\u{00A0}fl oz")
        XCTAssertEqual(WaterWords.amount(WaterAmounts.buttons(.mi)[0], .mi, locale: locale), "8\u{00A0}fl oz")

        let glasses = [WaterDrink(drankAt: TestCalendar.date(2026, 11, 28, 8), millilitres: 250),
                       WaterDrink(drankAt: TestCalendar.date(2026, 11, 28, 14, 20), millilitres: 500)]
        let water = WaterDay(drinks: glasses, others: 300)
        XCTAssertEqual(water.total, 1_050)
        XCTAssertEqual(WaterWords.detail(water, .km, calendar: TestCalendar.utc, locale: locale),
                       "2 added · last 14:20 · 300\u{00A0}ml from other apps")
        XCTAssertEqual(WaterWords.detail(WaterDay(drinks: []), .km, calendar: TestCalendar.utc, locale: locale), "None added yet")
        XCTAssertFalse(WaterWords.footer.contains("goal"), "no target")
    }

    func testOtherAppsWaterNeverOutlivesItsDayOrAFailedRead() async {
        struct Refused: Error {}
        let monday = Day(year: 2026, month: 11, day: 30), tuesday = Day(year: 2026, month: 12, day: 1)
        let read = await OtherWater.read(on: monday) { _ in 300 }
        XCTAssertEqual(read.millilitres(on: monday), 300)
        XCTAssertNil(read.problem(on: monday))
        XCTAssertNil(read.millilitres(on: tuesday), "Monday's amount isn't shown on Tuesday while Tuesday's is read")

        let failed = await OtherWater.read(on: tuesday) { _ in throw Refused() }
        XCTAssertNil(failed.millilitres(on: tuesday), "a failed read shows no amount, not the last one")
        XCTAssertEqual(failed.problem(on: tuesday)?.hasPrefix("Water from other apps couldn't be read from Health"), true)
        XCTAssertNil(failed.problem(on: monday))
    }
}
