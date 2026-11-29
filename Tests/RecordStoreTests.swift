import SwiftData
import XCTest
@testable import FlowState

final class RecordStoreTests: XCTestCase {
    private func food(_ name: String, at date: Date) -> Food {
        Food(name: name, nutrientsPerBase: Nutrients(energy: 100), createdAt: date)
    }

    @MainActor
    func testSaveUpsertsAndQueriesByKindAndDate() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let foods = RecordStore<Food>(context: container.mainContext)
        var oats = food("Oats", at: TestCalendar.date(2026, 11, 27, 8))
        try foods.save(oats)
        try foods.save(food("Rice", at: TestCalendar.date(2026, 11, 28, 8)))
        try RecordStore<HealthTombstone>(context: container.mainContext).save(HealthTombstone(syncIdentifiers: []))

        oats.name = "Rolled oats"
        try foods.save(oats)
        XCTAssertEqual(try foods.all().map(\.name), ["Rolled oats", "Rice"])
        XCTAssertEqual(try foods.value(oats.id), oats)

        let day = DateInterval(start: TestCalendar.date(2026, 11, 28), end: TestCalendar.date(2026, 11, 29))
        XCTAssertEqual(try foods.values(in: day).map(\.name), ["Rice"])

        try foods.delete(oats.id)
        XCTAssertNil(try foods.value(oats.id))
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<StoredRecord>()), 2)
    }

    /// The rule for every `StoredValue`: an optional field added later must not break older rows.
    @MainActor
    func testRowWithoutOptionalFieldsStillDecodes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let id = UUID()
        let json = """
        {"id":"\(id.uuidString)","name":"Apple","brand":"","category":"","unit":"piece",
         "nutrientsPerBase":{"energy":95},"servingLabel":"","source":"label","createdAt":0}
        """
        container.mainContext.insert(StoredRecord(key: RecordStore<Food>.key(id), kind: Food.kind, date: .now, payload: Data(json.utf8), updatedAt: .now))
        let decoded = try RecordStore<Food>(context: container.mainContext).value(id)
        XCTAssertEqual(decoded?.name, "Apple")
        XCTAssertNil(decoded?.barcode)
        XCTAssertNil(decoded?.nutrientsPerBase.protein)
    }
}
