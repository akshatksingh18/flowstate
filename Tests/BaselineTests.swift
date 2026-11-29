import XCTest
@testable import FlowState

final class BaselineTests: XCTestCase {
    func testMedianAndScaledMADResistAnOutlier() throws {
        let baseline = try XCTUnwrap(Baseline.make([1, 2, 3, 4, 100], minimumCount: 3))
        XCTAssertEqual(baseline.center, 3)
        XCTAssertEqual(baseline.spread, 1.4826, accuracy: 1e-12)
        XCTAssertEqual(baseline.count, 5)
        XCTAssertEqual(try XCTUnwrap(baseline.zScore(6)), 3 / 1.4826, accuracy: 1e-12)
    }

    func testZeroMADFallsBackToMeanAndStandardDeviation() throws {
        let baseline = try XCTUnwrap(Baseline.make([5, 5, 5, 5, 9], minimumCount: 3))
        XCTAssertEqual(baseline.center, 5.8, accuracy: 1e-12)
        XCTAssertEqual(baseline.spread, 3.2.squareRoot(), accuracy: 1e-12)
    }

    func testAbstainsWithTooFewDays() {
        XCTAssertNil(Baseline.make([1, 2], minimumCount: 3))
        XCTAssertNil(Baseline.make([1], minimumCount: 0))
    }

    func testNoSpreadGivesNoZScore() throws {
        XCTAssertNil(try XCTUnwrap(Baseline.make([4, 4, 4], minimumCount: 3)).zScore(5))
    }

    func testStatistics() {
        XCTAssertEqual(Statistics.median([3, 1, 2]), 2)
        XCTAssertEqual(Statistics.median([4, 1, 2, 3]), 2.5)
        XCTAssertNil(Statistics.median([]))
        XCTAssertNil(Statistics.mean([]))
        XCTAssertNil(Statistics.standardDeviation([1]))
        XCTAssertEqual(try XCTUnwrap(Statistics.standardDeviation([1, 2, 3, 4, 5])), 2.5.squareRoot(), accuracy: 1e-12)
    }
}
