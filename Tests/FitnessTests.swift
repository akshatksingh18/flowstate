import XCTest
@testable import FlowState

final class FitnessTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let locale = Locale(identifier: "en_US")
    private let now = TestCalendar.date(2026, 11, 29, 12)

    private func point(_ daysAgo: Double, _ value: Double) -> FitnessPoint {
        FitnessPoint(date: now.addingTimeInterval(-daysAgo * 86_400), value: value)
    }

    func testTheChangeIsTheLineThroughTheReadingsOverTheirSpan() throws {
        let rising = [point(80, 42), point(50, 42.6), point(20, 43.2), point(1, 43.58)]
        XCTAssertEqual(try XCTUnwrap(Fitness.change(rising, now: now)), 1.58, accuracy: 0.001)
        // Too few readings, or too short a span, says nothing.
        XCTAssertNil(Fitness.change([point(80, 42), point(1, 44)], now: now))
        XCTAssertNil(Fitness.change([point(20, 42), point(10, 43), point(1, 44)], now: now))
        // Readings older than the trend's span are left out.
        XCTAssertNil(Fitness.change([point(200, 30), point(150, 35), point(1, 44)], now: now))
        XCTAssertEqual(Fitness.usual([point(60, 20), point(30, 24), point(2, 11)], now: now), 20)
    }

    func testTheWeeklyLineIsEachWeeksMedian() {
        let weekly = Fitness.weekly([point(15, 20), point(13, 30), point(9, 22), point(8, 26), point(7.5, 40), point(1, 24)])
        XCTAssertEqual(weekly.map(\.value), [20, 26, 32])
        XCTAssertEqual(weekly.map(\.date), weekly.map(\.date).sorted())
        XCTAssertEqual(Fitness.weekly([]), [])
    }

    func testTheCardsSayTheTrendInWords() {
        let model = FitnessModel.make(
            FitnessReader.Readings(vo2Max: [point(80, 42), point(50, 42.6), point(20, 43.2), point(1, 43.58)],
                                   recovery: [point(60, 20), point(30, 24), point(2, 11)]),
            now: now, calendar: calendar, locale: locale
        )
        XCTAssertEqual(model.vo2Max.headline, "Cardio fitness up 1.6 over 3 months")
        XCTAssertEqual(model.recovery.headline, "Falls 11 bpm in the minute after a workout")
        XCTAssertTrue(model.recovery.detail.contains("usual 20 bpm over 3 months"), model.recovery.detail)
        XCTAssertTrue(model.recovery.detail.contains("12 or less is slow"), model.recovery.detail)
        XCTAssertEqual(model.summary, model.vo2Max.headline)

        let steady = FitnessModel.make(FitnessReader.Readings(vo2Max: [point(80, 42), point(40, 42.2), point(1, 42)]),
                                       now: now, calendar: calendar, locale: locale)
        XCTAssertEqual(steady.vo2Max.headline, "Cardio fitness steady over 3 months")
        XCTAssertEqual(steady.recovery.headline, "No heart-rate recovery yet")

        let none = FitnessModel.make(FitnessReader.Readings(), now: now, calendar: calendar, locale: locale)
        XCTAssertEqual(none.vo2Max.headline, "No cardio fitness yet")
        XCTAssertNil(none.summary)
        XCTAssertEqual(none.walking.headline, "No walking heart rate yet")
    }

    func testWalkingHeartRateReadsItsTrend() {
        let falling = FitnessModel.make(FitnessReader.Readings(walking: [point(80, 106), point(50, 104), point(20, 102), point(1, 100)]),
                                        now: now, calendar: calendar, locale: locale)
        XCTAssertTrue(falling.walking.headline.hasPrefix("Walking heart rate down "), falling.walking.headline)
        XCTAssertTrue(falling.walking.headline.hasSuffix(" bpm over 3 months"), falling.walking.headline)
        XCTAssertTrue(falling.walking.detail.contains("100 bpm on"), falling.walking.detail)
        XCTAssertEqual(falling.walking.points.count, 4)

        let steady = FitnessModel.make(FitnessReader.Readings(walking: [point(80, 101), point(40, 101.3), point(1, 101)]),
                                       now: now, calendar: calendar, locale: locale)
        XCTAssertEqual(steady.walking.headline, "Walking heart rate steady over 3 months")

        let one = FitnessModel.make(FitnessReader.Readings(walking: [point(1, 98)]), now: now, calendar: calendar, locale: locale)
        XCTAssertEqual(one.walking.headline, "Walking heart rate 98 bpm")
    }

    @MainActor
    func testTheDemoYearRises() throws {
        let readings = DemoData.fitness(now: now)
        XCTAssertGreaterThan(readings.vo2Max.count, 40)
        XCTAssertGreaterThan(readings.recovery.count, 100)
        XCTAssertEqual(readings.vo2Max.map(\.date), readings.vo2Max.map(\.date).sorted())
        XCTAssertGreaterThan(try XCTUnwrap(Fitness.change(readings.vo2Max, now: now)), Fitness.steadyVO2)
        XCTAssertGreaterThan(readings.walking.count, 300)
        XCTAssertEqual(readings.walking.map(\.date), readings.walking.map(\.date).sorted())
    }

    func testCardioFitnessHasTheFriendBandForYourAge() throws {
        let men = try XCTUnwrap(Fitness.reference(age: 32, sex: .male))
        XCTAssertEqual([men.low, men.middle, men.high], [35.9, 42.4, 49.2])
        XCTAssertEqual(men.group, "men 30–39")
        XCTAssertEqual(Fitness.reference(age: 45, sex: .female)?.group, "women 40–49")
        XCTAssertEqual(Fitness.reference(age: 45, sex: .female)?.middle, 26.7)
        XCTAssertNil(Fitness.reference(age: 19, sex: .male))
        XCTAssertNil(Fitness.reference(age: 40, sex: nil))
        let profile = Profile(birthday: Day(year: 1994, month: 6, day: 12), sex: .male)
        let model = FitnessModel.make(FitnessReader.Readings(vo2Max: [point(80, 42), point(1, 44)]), now: now, profile: profile,
                                      calendar: calendar, locale: locale)
        XCTAssertEqual(model.vo2Max.reference, men)
        XCTAssertTrue(model.vo2Max.detail.contains("FRIEND"), model.vo2Max.detail)
        XCTAssertNil(model.recovery.reference)
    }
}
