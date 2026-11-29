import XCTest
@testable import FlowState

final class RecoveryTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 28)

    /// Prior nights alternate either side of each input's centre, so each spread is the
    /// deviation × 1.4826.
    private func prior(_ count: Int) -> [DailyInputs] {
        (1...count).map { offset in
            let sign: Double = offset.isMultiple(of: 2) ? 1 : -1
            let day = today.adding(days: -offset, calendar: calendar)
            return storedDay(
                day,
                sleep: night(start: TestCalendar.date(2026, 11, 1), asleepHours: (420 + 30 * sign) / 60),
                rmssd: 50 * exp(0.1 * sign), series: 3,
                sleepingHeartRate: 55 + 2 * sign, respiratoryRate: 14 + 0.5 * sign, wristTemperature: 0.1 * sign
            )
        }
    }

    /// HRV +1 z, sleeping HR usual, sleep +3 z (capped at +1), breathing −2 z (a drop: neutral),
    /// temperature +1 z (a rise: −1).
    private var tonight: DailyInputs {
        storedDay(
            today,
            sleep: night(start: TestCalendar.date(2026, 11, 27, 23), asleepHours: (420 + 3 * 30 * 1.4826) / 60),
            rmssd: 50 * exp(0.1 * 1.4826), series: 3,
            sleepingHeartRate: 55, respiratoryRate: 14 - 2 * 0.5 * 1.4826, wristTemperature: 0.1 * 1.4826
        )
    }

    func testWeightedCompositeWithCapsAndRiseOnlyInputs() throws {
        let recovery = try XCTUnwrap(Recovery.compute(today, history: ScoreHistory(prior(20) + [tonight], calendar: calendar)).value)
        XCTAssertEqual(recovery.z, 0.47, accuracy: 1e-9)
        XCTAssertEqual(recovery.score, 61.538, accuracy: 1e-3)
        XCTAssertEqual(recovery.band, .yellow)
        XCTAssertEqual(recovery.contributions.prefix(3).map(\.input), [.hrv, .sleep, .wristTemperature])
        let hrv = try XCTUnwrap(recovery.contributions.first)
        XCTAssertEqual(hrv.value, 50 * exp(0.14826), accuracy: 1e-9)
        XCTAssertEqual(hrv.usual, 50, accuracy: 1e-9)
        XCTAssertEqual(hrv.share, 0.35, accuracy: 1e-9)
        let breathing = try XCTUnwrap(recovery.contributions.first { $0.input == .respiratoryRate })
        XCTAssertEqual(breathing.z, 0)
        XCTAssertEqual(try XCTUnwrap(recovery.hrvSevenDayMean), 50 * exp(0.14826 / 7), accuracy: 1e-9)
    }

    func testHRVNeedsTwoSeries() {
        let one = storedDay(today, rmssd: 50, series: 1, sleepingHeartRate: 55)
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(prior(20) + [one], calendar: calendar)),
            .waiting(.missing("HRV from 2 heartbeat series in the main sleep"))
        )
    }

    func testCalibratesForFourteenNights() {
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(prior(13) + [tonight], calendar: calendar)),
            .waiting(.calibrating("HRV nights", have: 13, need: 14))
        )
    }

    func testNeedsHalfTheWeight() {
        let thin = storedDay(today, rmssd: 50, series: 3, wristTemperature: 0.1)
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(prior(20) + [thin], calendar: calendar)),
            .waiting(.missing("a second input with 14 nights of history"))
        )
    }

    func testMapAndBands() {
        XCTAssertEqual(Recovery.score(z: 0), 50)
        XCTAssertEqual(Recovery.score(z: 1), 73.106, accuracy: 1e-3)
        XCTAssertEqual(Recovery.band(z: 0.5), .green)
        XCTAssertEqual(Recovery.band(z: 0.49), .yellow)
        XCTAssertEqual(Recovery.band(z: -0.5), .red)
    }
}
