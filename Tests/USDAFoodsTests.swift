import SwiftData
import XCTest
@testable import FlowState

/// USDA's Foundation Foods: the bundled file, the search and the copy into My foods.
final class USDAFoodsTests: XCTestCase {
    private let sample = Data("""
    {"source":"test","per":"100 g","fields":[],"foods":[
     [1,"Oats, whole grain, rolled, old fashioned","Cereal Grains and Pasta",379,13.5,68.7,5.9,10.4],
     [2,"Chicken, breast, raw","Poultry Products",120,22.5,0,2.6,null],
     [3,"Salt, table","Spices and Herbs",null,0,0,0,0],
     [4,"Beef, ground, 90% lean, raw","Beef Products",176,20,0,10,null],
     [5,"Bad row"]
    ]}
    """.utf8)

    func testTheFileReadsEachRowAndSkipsOnesWithoutEnergy() throws {
        let foods = try USDAFoods.decode(sample)
        XCTAssertEqual(foods.map(\.id), [1, 2, 4])
        let chicken = foods[1]
        XCTAssertEqual(chicken.name, "Chicken, breast, raw")
        XCTAssertEqual(chicken.category, "Poultry Products")
        XCTAssertEqual(chicken.nutrients, Nutrients(energy: 120, protein: 22.5, carbs: 0, fat: 2.6, fiber: nil))
        XCTAssertThrowsError(try USDAFoods.decode(Data("[]".utf8)))
    }

    func testTheBundledFoodsLoadWithEnergy() throws {
        let foods = USDAFoods.all
        XCTAssertGreaterThan(foods.count, 300)
        XCTAssertTrue(foods.allSatisfy { $0.nutrients.energy != nil })
        XCTAssertEqual(Set(foods.map(\.id)).count, foods.count)
        let oats = try XCTUnwrap(foods.first { $0.name == "Oats, whole grain, rolled, old fashioned" })
        XCTAssertEqual(oats.nutrients.energy ?? 0, 379, accuracy: 1)
    }

    func testAMissingOrBrokenFileIsSaidNotHidden() {
        XCTAssertNil(USDAFoods.problem)
        let missing = USDAFoods.load(from: Bundle(for: NSString.self))
        XCTAssertEqual(USDAFoods.problem(missing),
                       "The offline USDA foods are missing from this install, so only your own foods are searched.")
        let broken = Result<[USDAFood], Error> { try USDAFoods.decode(Data("[]".utf8)) }
        XCTAssertTrue(USDAFoods.problem(broken)?.hasPrefix("The offline USDA foods couldn't be read") ?? false)
    }

    func testSearchNeedsEveryWordAndLeavesOutMyFoods() throws {
        let foods = try USDAFoods.decode(sample)
        XCTAssertEqual(USDAFoods.search("chicken raw", in: foods).map(\.id), [2])
        XCTAssertEqual(USDAFoods.search("RAW", in: foods).map(\.id), [2, 4])
        XCTAssertTrue(USDAFoods.search("  ", in: foods).isEmpty)
        XCTAssertTrue(USDAFoods.search("chicken", in: foods, excluding: ["chicken, BREAST, raw"]).isEmpty)
        // A name starting with the first word comes first.
        XCTAssertEqual(USDAFoods.search("beef", in: foods).first?.id, 4)
    }

    @MainActor
    func testOnlyLoggingAFoodCopiesItIntoMyFoods() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: TestCalendar.utc)
        let day = Day(year: 2026, month: 7, day: 1)
        let oats = try XCTUnwrap(try USDAFoods.decode(sample).first).food
        XCTAssertThrowsError(try log.log(oats, amount: 0, slot: .breakfast, on: day))
        XCTAssertTrue(try log.foods().isEmpty)
        try log.log(oats, amount: 40, slot: .breakfast, on: day)
        try log.log(oats, amount: 40, slot: .lunch, on: day)
        XCTAssertEqual(try log.foods().map(\.id), [oats.id])
    }

    func testACopiedFoodIsInGramsAndMarkedUSDA() throws {
        let oats = try XCTUnwrap(try USDAFoods.decode(sample).first)
        let food = oats.food
        XCTAssertEqual(food.unit, .gram)
        XCTAssertEqual(food.source, .usda)
        XCTAssertEqual(food.category, "Cereal Grains and Pasta")
        XCTAssertEqual(food.nutrients(amount: 50).energy ?? 0, 189.5, accuracy: 0.001)
    }
}
