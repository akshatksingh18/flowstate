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

    func testIgnoresApplesRMSSD() {
        let history = prior(20) + [tonight]
        let withApple = history.map { day -> DailyInputs in
            var day = day
            day.appleOvernightRMSSD = 120
            return day
        }
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(withApple, calendar: calendar)),
            Recovery.compute(today, history: ScoreHistory(history, calendar: calendar))
        )
    }

    func testHRVNeedsTwoSeries() {
        let one = storedDay(today, rmssd: 50, series: 1, sleepingHeartRate: 55)
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(prior(20) + [one], calendar: calendar)),
            .waiting(.missing("a night with your Watch on"))
        )
    }

    func testCalibratesForFourteenNights() {
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(prior(13) + [tonight], calendar: calendar)),
            .waiting(.calibrating("Nights with your Watch", have: 13, need: 14))
        )
    }

    func testNeedsHalfTheWeight() {
        let thin = storedDay(today, rmssd: 50, series: 3, wristTemperature: 0.1)
        XCTAssertEqual(
            Recovery.compute(today, history: ScoreHistory(prior(20) + [thin], calendar: calendar)),
            .waiting(.missing("one more measurement with 14 nights"))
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

/// Last night's vitals against your own range.
final class VitalsTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 12, day: 6)

    /// 20 steady nights, then tonight's values.
    private func history(heart: Double, temperature: Double, breathing: Double = 14.6, oxygen: Double = 96) -> ScoreHistory {
        var days = (1...20).map { back in
            storedDay(today.adding(days: -back, calendar: calendar), sleepingHeartRate: back.isMultiple(of: 2) ? 50 : 52,
                      respiratoryRate: back.isMultiple(of: 2) ? 14.4 : 14.8, wristTemperature: back.isMultiple(of: 2) ? 35.4 : 35.5,
                      oxygen: back.isMultiple(of: 2) ? 96 : 97)
        }
        days.append(storedDay(today, sleepingHeartRate: heart, respiratoryRate: breathing, wristTemperature: temperature, oxygen: oxygen))
        return ScoreHistory(days, calendar: calendar)
    }

    func testCountsTwoOutsideTheirRange() throws {
        let readings = Vitals.read(today, history: history(heart: 58, temperature: 36.05))
        XCTAssertEqual(readings.map(\.kind), [.sleepingHeartRate, .breathing, .temperature, .oxygen])
        XCTAssertEqual(Vitals.outside(readings).map(\.kind), [.sleepingHeartRate, .temperature])
        let heart = try XCTUnwrap(readings.first)
        XCTAssertEqual(try XCTUnwrap(heart.high), 51 + 2 * 1.4826, accuracy: 0.001)
        XCTAssertEqual(TodayModel.vitalsNote(today, history: history(heart: 58, temperature: 36.05)).count, 2)
        XCTAssertEqual(TodayModel.vitalsWords(Vitals.outside(readings)),
                       "Sleeping heart rate and wrist temperature sat outside your range. Unusual for you, not a diagnosis; an easier day may help.")
    }

    func testOneOutsideStaysOffToday() {
        XCTAssertTrue(TodayModel.vitalsNote(today, history: history(heart: 58, temperature: 35.45)).isEmpty)
    }

    func testTheFloorKeepsASteadyStretchFromFlagging() throws {
        // The temperature's spread is 0.07 °C; the floor keeps the range at ±0.3.
        let temperature = try XCTUnwrap(Vitals.read(today, history: history(heart: 51, temperature: 35.7)).first { $0.kind == .temperature })
        XCTAssertEqual(temperature.side, .inside)
    }

    func testBloodOxygenNeverCounts() throws {
        let oxygen = try XCTUnwrap(Vitals.read(today, history: history(heart: 51, temperature: 35.45, oxygen: 90)).last)
        XCTAssertEqual(oxygen.side, .below)
        XCTAssertFalse(oxygen.isOut)
    }

    func testNoRangeBeforeFourteenNights() {
        let days = (0...10).map { storedDay(today.adding(days: -$0, calendar: calendar), sleepingHeartRate: 70) }
        let readings = Vitals.read(today, history: ScoreHistory(days, calendar: calendar))
        XCTAssertNil(readings.first?.low)
        XCTAssertTrue(Vitals.outside(readings).isEmpty)
    }

    func testRecoveryRowsReadTemperatureAsAChange() {
        let reading = Vitals.Reading(kind: .temperature, value: 36.05, low: 35.15, high: 35.75, center: 35.45)
        let row = RecoveryModel.row(reading)
        XCTAssertEqual(row.value, "+0.6")
        XCTAssertEqual(row.sub, "Your range \u{2212}0.3 to +0.3")
        XCTAssertEqual(row.range?.isOut, true)
    }

    /// One decimal, as the Watch reads it, so "What moved it" fits a line.
    func testWristTemperatureReadsToOneDecimal() {
        XCTAssertEqual(RecoveryModel.text(.wristTemperature, 35.41), "35.4 °C")
        let early = RecoveryModel.row(Vitals.Reading(kind: .temperature, value: 35.9, low: nil, high: nil, center: nil))
        XCTAssertEqual(early.value, "35.9")
    }
}
