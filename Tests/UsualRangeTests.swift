import XCTest
@testable import FlowState

final class UsualRangeTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 29)

    /// The days before today, the last value yesterday's.
    private func values(_ numbers: [Double]) -> [DayValue] {
        numbers.enumerated().map { index, number in
            DayValue(day: today.adding(days: index - numbers.count, calendar: calendar), value: number)
        }
    }

    private func make(_ values: [DayValue], logarithmic: Bool = false) -> UsualRange? {
        UsualRange.make(values, before: today, logarithmic: logarithmic, calendar: calendar)
    }

    func testNeedsTwoWeeksThatVary() {
        XCTAssertNil(make(values((1...13).map(Double.init))))
        XCTAssertNotNil(make(values((1...14).map(Double.init))))
        XCTAssertNil(make(values(Array(repeating: 50, count: 30))))
    }

    func testSpansTheMiddleAndIgnoresTodayAndOldDays() throws {
        let varied = values((0..<30).map { 50 + Double($0 % 5) })
        let range = try XCTUnwrap(make(varied))
        XCTAssertLessThan(range.low, 52)
        XCTAssertGreaterThan(range.high, 52)
        XCTAssertEqual((range.low + range.high) / 2, 52, accuracy: 1e-9)

        let old = DayValue(day: today.adding(days: -61, calendar: calendar), value: 900)
        let now = DayValue(day: today, value: 900)
        XCTAssertEqual(make([old] + varied + [now]), range)
    }

    func testNeverBelowZeroForValuesThatNeverAre() throws {
        let range = try XCTUnwrap(make(values((0..<20).map { $0 % 2 == 0 ? 0 : 10_000 })))
        XCTAssertGreaterThanOrEqual(range.low, 0)
    }

    func testHRVSpansItsLogScale() throws {
        let range = try XCTUnwrap(make(values((0..<30).map { 40 + Double($0 % 5) * 5 }), logarithmic: true))
        XCTAssertEqual(range.low * range.high, 50 * 50, accuracy: 1e-6)
    }

    func testPlaces() {
        let range = UsualRange(low: 42, high: 55)
        XCTAssertEqual([41.9, 42, 55, 55.1].map(range.place), [.below, .inside, .inside, .above])
        XCTAssertEqual(UsualRange.words(.above), "above your usual")
    }

    func testRunsBreakWhereADayIsMissing() {
        let days = [1, 2, 4, 5, 6].map { DayValue(day: Day(year: 2026, month: 11, day: $0), value: 1) }
        XCTAssertEqual(UsualRange.runs(days, calendar: calendar).map(\.count), [2, 3])
        XCTAssertEqual(UsualRange.runs([], calendar: calendar).count, 0)
    }

    func testSentenceLeadsARange() {
        XCTAssertEqual(UsualRange.sentence(.inside), "In your usual")
        XCTAssertEqual(UsualRange.sentence(.above), "Above your usual")
    }
}
