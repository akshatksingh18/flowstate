import XCTest
@testable import FlowState

final class DailyInputsTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let saturday = Day(year: 2026, month: 11, day: 28)

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date { TestCalendar.date(2026, 11, day, hour, minute) }
    private func value(_ date: Date, _ number: Double) -> TimedValue { TimedValue(start: date, end: date, value: number) }

    private func workout(_ start: Date) -> WorkoutRecord {
        WorkoutRecord(activity: 37, start: start, end: start.addingTimeInterval(1_800), activeEnergy: 300, fromWatch: true)
    }

    private var fullDay: RawDay {
        RawDay(
            day: saturday,
            sleep: [SleepSegment(start: at(27, 23), end: at(28, 7), stage: .core, fromWatch: true)],
            heartRate: [value(at(27, 20), 70), value(at(28, 2), 50), value(at(28, 4), 54), value(at(28, 12), 90)],
            sdnn: [value(at(28, 3), 40), value(at(28, 15), 80)],
            beatSeries: [
                BeatSeries(start: at(28, 1), beats: beats(Array(repeating: 1.0, count: 30))),
                BeatSeries(start: at(28, 5), beats: beats(alternating(1.0, 1.05, count: 40))),
                BeatSeries(start: at(28, 12), beats: beats(alternating(1.0, 1.1, count: 40))),
            ],
            restingHeartRate: [value(at(27, 8), 60), value(at(28, 8), 48)],
            respiratoryRate: [value(at(28, 3), 14), value(at(28, 13), 20)],
            wristTemperature: [TimedValue(start: at(27, 23, 30), end: at(28, 6, 30), value: -0.2)],
            oxygenSaturation: [value(at(28, 4), 97)],
            steps: 8_000,
            walkingRunningDistance: 6_000,
            activeEnergy: 450,
            basalEnergy: 1_700,
            exerciseMinutes: 35,
            workouts: [workout(at(27, 17)), workout(at(28, 17))]
        )
    }

    func testOvernightValuesComeFromInsideTheMainSleep() throws {
        let inputs = DailyInputs(fullDay, calendar: calendar)
        XCTAssertEqual(inputs.sleep?.asleepSeconds, 8 * 3600)
        XCTAssertEqual(inputs.sleepingHeartRate, 52)
        XCTAssertEqual(inputs.rmssdSeriesCount, 2)
        XCTAssertEqual(try XCTUnwrap(inputs.overnightRMSSD), 25, accuracy: 1e-6)
        XCTAssertEqual(inputs.overnightSDNN, 40)
        XCTAssertEqual(inputs.respiratoryRate, 14)
        XCTAssertEqual(inputs.wristTemperature, -0.2)
        XCTAssertEqual(inputs.oxygenSaturation, 97)
        XCTAssertNil(inputs.breathingDisturbances, "none read")
    }

    func testAppleRMSSDComesFromInsideTheMainSleep() throws {
        var raw = fullDay
        raw.appleRMSSD = [value(at(27, 22), 99), value(at(28, 2), 40), value(at(28, 5), 50), value(at(28, 12), 90)]
        let inputs = DailyInputs(raw, calendar: calendar)
        XCTAssertEqual(inputs.appleOvernightRMSSD, 45)
        XCTAssertEqual(try XCTUnwrap(inputs.overnightRMSSD), 25, accuracy: 1e-6, "ours stays from the beat-to-beat series")
        let decoded = try JSONDecoder().decode(DailyInputs.self, from: JSONEncoder().encode(inputs))
        XCTAssertEqual(decoded.appleOvernightRMSSD, 45)
    }

    func testAppleRMSSDIsMissingWithoutSamplesOrSleep() {
        XCTAssertNil(DailyInputs(fullDay, calendar: calendar).appleOvernightRMSSD, "none read, as on iOS 26")
        var raw = fullDay
        raw.appleRMSSD = [value(at(28, 2), 40)]
        raw.sleep = []
        XCTAssertNil(DailyInputs(raw, calendar: calendar).appleOvernightRMSSD)
    }

    func testBreathingDisturbancesComeFromTheNightItself() {
        var raw = fullDay
        raw.breathingDisturbances = [
            TimedValue(start: at(26, 23), end: at(27, 7), value: 9),
            TimedValue(start: at(27, 23), end: at(28, 7), value: 4.2),
        ]
        XCTAssertEqual(DailyInputs(raw, calendar: calendar).breathingDisturbances, 4.2)
        raw.sleep = []
        XCTAssertNil(DailyInputs(raw, calendar: calendar).breathingDisturbances)
    }

    func testDayValuesComeFromTheCalendarDay() throws {
        let inputs = DailyInputs(fullDay, calendar: calendar)
        XCTAssertEqual(inputs.restingHeartRate, 48)
        XCTAssertEqual(inputs.heartRateSampleCount, 3)
        XCTAssertEqual(try XCTUnwrap(inputs.meanHeartRate), 194.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(inputs.maxHeartRate, 90)
        XCTAssertEqual(inputs.workouts.map(\.start), [at(28, 17)])
        XCTAssertEqual(inputs.steps, 8_000)
        XCTAssertEqual(inputs.walkingRunningDistance, 6_000)
        XCTAssertTrue(inputs.hasData)
    }

    func testNoSleepLeavesOvernightValuesMissing() {
        var raw = fullDay
        raw.sleep = []
        let inputs = DailyInputs(raw, calendar: calendar)
        XCTAssertNil(inputs.sleep)
        XCTAssertNil(inputs.overnightRMSSD)
        XCTAssertEqual(inputs.rmssdSeriesCount, 0)
        XCTAssertNil(inputs.overnightSDNN)
        XCTAssertNil(inputs.sleepingHeartRate)
        XCTAssertNil(inputs.respiratoryRate)
        XCTAssertNil(inputs.wristTemperature)
        XCTAssertNil(inputs.oxygenSaturation)
        XCTAssertEqual(inputs.restingHeartRate, 48)
    }

    func testEmptyDayHasNoData() {
        XCTAssertFalse(DailyInputs(RawDay(day: saturday), calendar: calendar).hasData)
    }

    /// A sample every five seconds for the whole read window, the most a Watch workout records.
    func testADenseDayIsQuickAndComplete() {
        let window = saturday.readWindow(calendar: calendar)
        var raw = RawDay(day: saturday, sleep: [SleepSegment(start: at(27, 23), end: at(28, 7), stage: .core, fromWatch: true)])
        raw.heartRate = stride(from: 0, to: window.duration, by: 5).map { value(window.start.addingTimeInterval($0), 60) }
        XCTAssertEqual(raw.heartRate.count, 25_920)
        let clock = ContinuousClock()
        var inputs: DailyInputs?
        let time = clock.measure { inputs = DailyInputs(raw, calendar: calendar) }
        XCTAssertLessThan(time, .seconds(5))
        XCTAssertEqual(inputs?.heartRateSampleCount, 17_280)
        XCTAssertEqual(inputs?.sleepingHeartRate, 60)
        XCTAssertEqual(inputs?.wakingHeartRate.count, 17 * 60)
    }

    func testMoodsComeFromTheCalendarDayInOrder() {
        var raw = fullDay
        let late = MoodLog(time: at(28, 21), kind: .daily, valence: -0.5, feeling: .unpleasant, labels: ["stressed"])
        let early = MoodLog(time: at(28, 8), kind: .momentary, valence: 0.5, feeling: .pleasant, labels: ["calm"])
        let before = MoodLog(time: at(27, 22), kind: .daily, valence: 0.2, feeling: .slightlyPleasant, labels: [])
        raw.moods = [late, before, early]
        XCTAssertEqual(DailyInputs(raw, calendar: calendar).moods, [early, late])
        XCTAssertEqual(DailyInputs(RawDay(day: saturday), calendar: calendar).moods, [], "read, none logged")
    }

    func testMindfulMinutesCountOverlapsOnceInsideTheDay() {
        var raw = fullDay
        raw.mindful = [
            DateInterval(start: at(28, 7), end: at(28, 7, 10)),
            // Two apps logging one sit: 07:05 to 07:15 adds only 5 minutes.
            DateInterval(start: at(28, 7, 5), end: at(28, 7, 15)),
            DateInterval(start: at(28, 21), end: at(28, 21, 1)),
            // From 23:58 the evening before: only the first 2 minutes of the day count.
            DateInterval(start: at(27, 23, 58), end: at(28, 0, 2)),
        ]
        XCTAssertEqual(DailyInputs(raw, calendar: calendar).mindfulMinutes ?? 0, 18, accuracy: 0.001)
        XCTAssertEqual(DailyInputs(RawDay(day: saturday), calendar: calendar).mindfulMinutes, 0, "read, none logged")
    }

    func testRoundTripsThroughJSON() throws {
        var raw = fullDay
        raw.moods = [MoodLog(time: at(28, 8), kind: .momentary, valence: 0.5, feeling: .pleasant, labels: ["calm"])]
        raw.mindful = [DateInterval(start: at(28, 7), end: at(28, 7, 12))]
        let inputs = DailyInputs(raw, calendar: calendar)
        let decoded = try JSONDecoder().decode(DailyInputs.self, from: JSONEncoder().encode(inputs))
        XCTAssertEqual(decoded, inputs)
    }

    func testWakingHeartRateLeavesOutSleepAndOtherDays() {
        let waking = DailyInputs(fullDay, calendar: calendar).wakingHeartRate
        XCTAssertEqual(waking.map(\.minute), Array(720..<730))
        XCTAssertEqual(Set(waking.map(\.bpm)), [90])
    }
}
