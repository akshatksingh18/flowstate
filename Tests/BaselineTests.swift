import XCTest
@testable import FlowState

final class BaselineTests: XCTestCase {
    func testSampleStatistics() throws {
        let baseline = try XCTUnwrap(Baseline.make([1, 2, 3, 4, 5], minimumCount: 3))
        XCTAssertEqual(baseline.mean, 3)
        XCTAssertEqual(baseline.standardDeviation, 2.5.squareRoot(), accuracy: 1e-12)
        XCTAssertEqual(baseline.count, 5)
        XCTAssertEqual(try XCTUnwrap(baseline.zScore(6)), 3 / 2.5.squareRoot(), accuracy: 1e-12)
    }

    func testAbstainsWithTooFewDays() {
        XCTAssertNil(Baseline.make([1, 2], minimumCount: 3))
        XCTAssertNil(Baseline.make([1], minimumCount: 0))
    }

    func testNoSpreadGivesNoZScore() throws {
        XCTAssertNil(try XCTUnwrap(Baseline.make([4, 4, 4], minimumCount: 3)).zScore(5))
    }
}
