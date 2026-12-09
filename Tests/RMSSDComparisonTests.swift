import XCTest
@testable import FlowState

final class RMSSDComparisonTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 28)

    private func pair(_ daysAgo: Int, own: Double?, apple: Double?) -> RMSSDComparison.Night {
        .init(day: today.adding(days: -daysAgo, calendar: calendar), own: own, apple: apple)
    }

    func testWaitsForFiveNightsWithBoth() {
        let nights = [
            pair(0, own: 50, apple: 55), pair(1, own: 40, apple: 42), pair(2, own: 60, apple: nil),
            pair(3, own: nil, apple: 48), pair(4, own: 45, apple: 44), pair(5, own: 52, apple: 60),
        ]
        let comparison = RMSSDComparison(nights)
        XCTAssertEqual(comparison.pairedCount, 4)
        XCTAssertNil(comparison.medianDifference)
        XCTAssertNil(comparison.medianPercent)
        XCTAssertEqual(comparison.summary, "Median difference after 5 nights with both; 4 so far")
        XCTAssertNil(comparison.nights[2].difference, "Apple's missing stays missing")
    }

    func testMedianDifferenceOverNightsWithBoth() throws {
        let nights = [
            pair(0, own: 50, apple: 55), pair(1, own: 40, apple: 42), pair(2, own: 60, apple: nil),
            pair(3, own: 50, apple: 40), pair(4, own: 45, apple: 44), pair(5, own: 50, apple: 60),
        ]
        let comparison = RMSSDComparison(nights)
        XCTAssertEqual(comparison.pairedCount, 5)
        // Differences +5, +2, −10, −1, +10; percents +10, +5, −20, −2.2, +20.
        XCTAssertEqual(comparison.medianDifference, 2)
        XCTAssertEqual(try XCTUnwrap(comparison.medianPercent), 5, accuracy: 1e-9)
        XCTAssertEqual(comparison.summary, "Apple's minus ours: median +2.0 ms, +5% over 5 nights")
    }

    func testListsTheLastFourteenNightsNewestFirst() {
        let nights = (0..<20).reversed().map { pair($0, own: 50, apple: 50 + Double($0)) }
        let comparison = RMSSDComparison(nights)
        XCTAssertEqual(comparison.nights.count, 14)
        XCTAssertEqual(comparison.nights.first?.day, today)
        XCTAssertEqual(comparison.nights.last?.day, today.adding(days: -13, calendar: calendar))
        XCTAssertEqual(comparison.medianDifference, 6.5, "nights older than 14 are left out")
    }

    func testTakesStoredDaysWithAMainSleep() {
        var slept = storedDay(today, sleep: night(start: TestCalendar.date(2026, 11, 27, 23), asleepHours: 7),
                              rmssd: 48, series: 3)
        slept.appleOvernightRMSSD = 51
        var awake = storedDay(today.adding(days: -1, calendar: calendar), rmssd: nil)
        awake.appleOvernightRMSSD = 30
        let comparison = RMSSDComparison(history: [awake, slept])
        XCTAssertEqual(comparison.nights, [.init(day: today, own: 48, apple: 51)])
    }
}
