import XCTest
@testable import FlowState

final class PreferencesTests: XCTestCase {
    func testDefaults() {
        let preferences = Preferences()
        XCTAssertEqual(preferences.weekday, 2)
        XCTAssertEqual(preferences.spread, .even)
        XCTAssertEqual(preferences.sleepTarget, 8 * 3_600)
    }

    func testOutOfRangeValuesFallBack() {
        let preferences = Preferences(weekStart: 9, sleepTargetMinutes: 0)
        XCTAssertEqual(preferences.weekday, 2)
        XCTAssertEqual(preferences.sleepTarget, 8 * 3_600)
    }

    @MainActor
    func testSaveAndLoadKeepOneRow() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let context = container.mainContext
        XCTAssertEqual(try Preferences.load(context), Preferences())

        try Preferences(weekStart: 1, sleepTargetMinutes: 450).save(context)
        try Preferences(weekStart: 1, bankSpread: .whole, sleepTargetMinutes: 450).save(context)
        let loaded = try Preferences.load(context)
        XCTAssertEqual(loaded.weekday, 1)
        XCTAssertEqual(loaded.spread, .whole)
        XCTAssertEqual(loaded.sleepTarget, 450 * 60)
        XCTAssertEqual(try RecordStore<Preferences>(context: context).all().count, 1)
    }

    func testCheckInWeekIsOptionalInOlderSaves() throws {
        let older = try JSONDecoder().decode(Preferences.self, from: try JSONEncoder().encode(Preferences()))
        XCTAssertNil(older.checkInWeek)
        var answered = Preferences()
        answered.checkInWeek = Day(year: 2026, month: 11, day: 30)
        let decoded = try JSONDecoder().decode(Preferences.self, from: try JSONEncoder().encode(answered))
        XCTAssertEqual(decoded.checkInWeek, Day(year: 2026, month: 11, day: 30))
    }
}
