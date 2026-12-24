import SwiftData
import XCTest
@testable import FlowState

final class OwnUnitsTests: XCTestCase {
    private let scoop = FoodMeasure(name: "scoop", amount: 29)
    private var whey: Food {
        Food(name: "Whey", nutrientsPerBase: Nutrients(energy: 400, protein: 80), measures: [scoop, FoodMeasure(name: "", amount: 5)])
    }

    func testCountsReadAsTheyAreSaid() {
        XCTAssertEqual(scoop.count(1), "1 scoop")
        XCTAssertEqual(scoop.count(1.5), "1½ scoops")
        XCTAssertEqual(scoop.count(0.25), "¼ scoops")
        XCTAssertEqual(FoodMeasure(name: "glass", amount: 250).count(2), "2 glass", "a name ending in s stays as typed")
        XCTAssertEqual(scoop.count(1.3), "1.3 scoops")
        XCTAssertEqual(whey.ownUnits, [scoop], "a unit without a name is dropped")
    }

    func testStartsInTheFoodsOwnUnitWhenTheAmountIsQuartersOfIt() {
        XCTAssertEqual(OwnUnits.start(whey, last: nil).measure, scoop)
        XCTAssertEqual(OwnUnits.start(whey, last: nil).count, 1)
        XCTAssertEqual(OwnUnits.start(whey, last: 43.5).count, 1.5)
        let grams = OwnUnits.start(whey, last: 40)
        XCTAssertNil(grams.measure, "40 g isn't a whole number of quarter scoops")
        XCTAssertEqual(grams.count, 40)
        let plain = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 389), servingAmount: 40)
        XCTAssertNil(OwnUnits.start(plain, last: nil).measure)
        XCTAssertEqual(OwnUnits.start(plain, last: nil).count, 40)
    }

    func testSwitchingUnitsKeepsTheAmount() {
        XCTAssertEqual(OwnUnits.base(1.5, scoop), 43.5)
        XCTAssertEqual(OwnUnits.convert(1.5, from: scoop, to: nil, unit: .gram), 44, "grams to the gram")
        XCTAssertEqual(OwnUnits.convert(58, from: nil, to: scoop, unit: .gram), 2)
        XCTAssertEqual(OwnUnits.convert(40, from: nil, to: scoop, unit: .gram), 1.38)
    }

    func testWhatIsLeftFillsTheCaloriesLeft() {
        let rice = Food(name: "Rice", nutrientsPerBase: Nutrients(energy: 130))
        XCTAssertEqual(OwnUnits.fitting(rice, kcalLeft: 420, measure: nil), 323, "rounded down to the gram")
        XCTAssertEqual(OwnUnits.fitting(whey, kcalLeft: 300, measure: scoop), 2.5, "rounded down to a quarter scoop")
        let eggs = Food(name: "Eggs", unit: .piece, nutrientsPerBase: Nutrients(energy: 72))
        XCTAssertEqual(OwnUnits.fitting(eggs, kcalLeft: 200, measure: nil), 2.75)
        XCTAssertNil(OwnUnits.fitting(rice, kcalLeft: 0, measure: nil))
        XCTAssertNil(OwnUnits.fitting(rice, kcalLeft: nil, measure: nil))
        XCTAssertNil(OwnUnits.fitting(Food(name: "Tea", nutrientsPerBase: Nutrients(protein: 0)), kcalLeft: 300, measure: nil))
        XCTAssertNil(OwnUnits.fitting(eggs, kcalLeft: 10, measure: nil), "less than a quarter fits")
    }

    func testTheFormKeepsNamedRowsWithAnAmount() {
        XCTAssertEqual(OwnUnits.measures(names: [" scoop ", "slice"], amounts: ["29", ""]), [scoop])
        XCTAssertNil(OwnUnits.measures(names: ["", ""], amounts: ["", ""]))
        XCTAssertTrue(OwnUnits.hasHalfRow(names: ["scoop", ""], amounts: ["29", "30"]))
        XCTAssertTrue(OwnUnits.hasHalfRow(names: ["scoop", "slice"], amounts: ["29", " "]))
        XCTAssertFalse(OwnUnits.hasHalfRow(names: ["scoop", ""], amounts: ["29", " "]))
    }

    func testCountedLabelAndServingCanBeLoggedInEitherUnit() throws {
        let biscuit = try XCTUnwrap(OwnUnits.countedServing(name: "biscuit", count: 6, serving: 85))
        let food = Food(name: "Example biscuits", nutrientsPerBase: Nutrients(energy: 480),
                        servingAmount: 85, measures: [biscuit])
        XCTAssertEqual(OwnUnits.base(3, biscuit), 42.5, accuracy: 1e-9)
        XCTAssertEqual(food.nutrients(amount: OwnUnits.base(3, biscuit)).energy ?? 0, 204, accuracy: 1e-9)
        XCTAssertEqual(OwnUnits.loggingMeasures(food), [biscuit, FoodMeasure(name: "serving", amount: 85)])
        XCTAssertNil(OwnUnits.countedServing(name: "biscuit", count: 0, serving: 85))
        let unchanged = OwnUnits.measures(names: ["biscuit"], amounts: [FoodForm.amountText(biscuit.amount)],
                                           previous: [biscuit])
        XCTAssertEqual(unchanged, [biscuit])
    }

    @MainActor
    func testAnEntryRemembersItsUnit() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        let day = Day(year: 2026, month: 12, day: 14)
        let entry = try log.log(whey, amount: 43.5, measure: scoop, slot: .breakfast, on: day, now: TestCalendar.date(2026, 12, 14, 8))
        XCTAssertEqual(entry.nutrients.energy ?? 0, 174, accuracy: 0.001)
        XCTAssertEqual(FoodModel.amount(entry), "1½ scoops · 43.5 g")
        let copied = try log.copy([entry], to: .lunch, on: day)
        XCTAssertEqual(copied[0].measure, scoop)
        XCTAssertEqual(try log.entries(on: day).first { $0.slot == .breakfast }?.measure, scoop, "stored with the entry")
        var plain = entry
        plain.measure = nil
        XCTAssertEqual(FoodModel.amount(plain), "43.5 g")
    }
}
