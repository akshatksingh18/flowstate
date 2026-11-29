import XCTest
@testable import FlowState

final class HeartRateVariabilityTests: XCTestCase {
    func testSteadyRhythmHasZeroRMSSD() throws {
        let value = try XCTUnwrap(HeartRateVariability.rmssd(beats(Array(repeating: 1.0, count: 30))))
        XCTAssertEqual(value, 0, accuracy: 1e-9)
    }

    func testAlternatingIntervalsGiveTheirDifference() throws {
        let value = try XCTUnwrap(HeartRateVariability.rmssd(beats(alternating(1.0, 1.05, count: 40))))
        XCTAssertEqual(value, 50, accuracy: 1e-6)
    }

    func testArtifactIsDroppedNotCounted() throws {
        let intervals = Array(repeating: 1.0, count: 15) + [1.5] + Array(repeating: 1.0, count: 15)
        let value = try XCTUnwrap(HeartRateVariability.rmssd(beats(intervals)))
        XCTAssertEqual(value, 0, accuracy: 1e-9)
    }

    func testImplausibleIntervalAndGapAreSkipped() throws {
        var intervals = alternating(1.0, 1.05, count: 20)
        intervals.append(2.5)
        intervals += alternating(1.0, 1.05, count: 20)
        intervals.append(1.2)
        intervals += alternating(1.0, 1.05, count: 10)
        // The beat ending the 1.2 s interval follows a Watch gap. Counted, that interval would add
        // 150 and 200 ms differences; skipped, every difference stays 50 ms.
        let value = try XCTUnwrap(HeartRateVariability.rmssd(beats(intervals, gaps: [42])))
        XCTAssertEqual(value, 50, accuracy: 1e-6)
    }

    func testTooFewBeatsGiveNothing() {
        XCTAssertNil(HeartRateVariability.rmssd(beats(Array(repeating: 1.0, count: 15))))
        XCTAssertNil(HeartRateVariability.rmssd([]))
    }
}
