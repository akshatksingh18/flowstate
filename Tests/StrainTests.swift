import XCTest
@testable import FlowState

final class StrainTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 28)
    private let man = Profile(birthday: Day(year: 2000, month: 1, day: 1), sex: .male, heightCentimeters: 178)

    private func minutes(_ range: Range<Int>, bpm: Double) -> [HeartRateMinute] {
        range.map { HeartRateMinute(minute: $0, bpm: bpm) }
    }

    /// Fourteen prior nights at 60 bpm asleep, with 120 quiet waking minutes at 92.5 bpm.
    private func prior(_ count: Int = 14, wakingBPM: Double = 92.5) -> [DailyInputs] {
        (1...count).map { storedDay(today.adding(days: -$0, calendar: calendar), sleepingHeartRate: 60, waking: minutes(600..<720, bpm: wakingBPM)) }
    }

    func testAnchorProfileMatchesTheScale() {
        let anchors = Strain.Anchors(restingHeartRate: 60, maximumHeartRate: 190, sex: .male)
        func strain(_ count: Int, _ bpm: Double) -> Double {
            Strain.scale(Strain.netLoad(minutes(0..<count, bpm: bpm), anchors: anchors, quiet: 0.25))
        }
        XCTAssertEqual(strain(60, 108.1), 3, accuracy: 0.1, "60 min walk")
        XCTAssertEqual(strain(45, 149.7), 9, accuracy: 0.1, "45 min moderate run")
        XCTAssertEqual(strain(90, 170.5), 17, accuracy: 0.1, "90 min hard session")
    }

    func testScaleEnds() {
        XCTAssertEqual(Strain.scale(0), 0)
        XCTAssertEqual(Strain.scale(400), 21, accuracy: 1e-12)
        XCTAssertEqual(Strain.scale(800), 21, accuracy: 1e-12)
    }

    func testLoadCurvesBySex() {
        let man = Strain.Anchors(restingHeartRate: 60, maximumHeartRate: 190, sex: .male)
        let woman = Strain.Anchors(restingHeartRate: 60, maximumHeartRate: 190, sex: .female)
        XCTAssertEqual(man.load(0.5), 0.5 * 0.64 * exp(0.96), accuracy: 1e-12)
        XCTAssertEqual(woman.load(0.5), 0.5 * 0.86 * exp(0.835), accuracy: 1e-12)
        XCTAssertEqual(man.intensity(30), 0)
        XCTAssertEqual(man.intensity(250), 1)
    }

    func testDayWithAWorkout() throws {
        let workout = WorkoutRecord(
            activity: WorkoutRecord.running, start: TestCalendar.date(2026, 11, 28, 10), end: TestCalendar.date(2026, 11, 28, 11),
            activeEnergy: 500, fromWatch: true, maxHeartRate: 195
        )
        let day = storedDay(today, waking: minutes(540..<600, bpm: 92.5) + minutes(600..<660, bpm: 140), workouts: [workout])
        let strain = try XCTUnwrap(Strain.compute(today, history: ScoreHistory(prior() + [day], calendar: calendar), profile: man).value)

        XCTAssertEqual(strain.anchors, Strain.Anchors(restingHeartRate: 60, maximumHeartRate: 195, sex: .male))
        XCTAssertEqual(strain.quietIntensity, 32.5 / 135, accuracy: 1e-12)
        let expected = 60 * (strain.anchors.load(80.0 / 135) - strain.anchors.load(32.5 / 135))
        XCTAssertEqual(strain.netLoad, expected, accuracy: 1e-9)
        XCTAssertEqual(strain.strain, 8.444, accuracy: 1e-3)
        XCTAssertEqual(strain.measuredMinutes, 120)
        XCTAssertEqual(strain.workoutMinutes, 60)
        XCTAssertEqual(strain.workouts.first?.netLoad ?? 0, expected, accuracy: 1e-9)
    }

    func testTanakaMaximumWithoutWorkouts() throws {
        let day = storedDay(today, waking: minutes(540..<660, bpm: 100))
        let strain = try XCTUnwrap(Strain.compute(today, history: ScoreHistory(prior() + [day], calendar: calendar), profile: man).value)
        XCTAssertEqual(strain.anchors.maximumHeartRate, 208 - 0.7 * 26, accuracy: 1e-12)
    }

    func testQuietLevelIsCapped() throws {
        let day = storedDay(today, waking: minutes(540..<660, bpm: 160))
        let history = ScoreHistory(prior(wakingBPM: 140) + [day], calendar: calendar)
        XCTAssertEqual(try XCTUnwrap(Strain.compute(today, history: history, profile: man).value).quietIntensity, 0.40)
    }

    func testGates() {
        let day = storedDay(today, waking: minutes(540..<599, bpm: 100))
        XCTAssertEqual(
            Strain.compute(today, history: ScoreHistory(prior() + [day], calendar: calendar), profile: Profile()),
            .waiting(.missing("biological sex in Apple Health"))
        )
        XCTAssertEqual(
            Strain.compute(today, history: ScoreHistory(prior(13) + [day], calendar: calendar), profile: man),
            .waiting(.calibrating("Nights with your Watch", have: 13, need: 14))
        )
        XCTAssertEqual(
            Strain.compute(today, history: ScoreHistory(prior() + [day], calendar: calendar), profile: man),
            .waiting(.calibrating("Minutes of heart rate today", have: 59, need: 60))
        )
        let quietless = (1...14).map { storedDay(today.adding(days: -$0, calendar: calendar), sleepingHeartRate: 60) }
        XCTAssertEqual(
            Strain.compute(today, history: ScoreHistory(quietless + [day], calendar: calendar), profile: man),
            .waiting(.calibrating("Days with your Watch", have: 0, need: 7))
        )
    }
}

/// Strain's quiet level read from each day's middle heart rates equals the median of every minute's intensity.
final class StrainMiddleTests: XCTestCase {
    func testMiddleHeartRatesGiveTheSameQuietLevel() throws {
        let calendar = TestCalendar.utc
        let today = Day(year: 2026, month: 12, day: 6)
        var generator = SystemRandomNumberGenerator()
        let days = (1...30).map { back -> DailyInputs in
            // Some minutes fall below resting, so the clamp is crossed; the median stays under the cap.
            let minutes = (0..<(120 + back)).map { HeartRateMinute(minute: 420 + $0, bpm: Double.random(in: 40...150, using: &generator)) }
            return storedDay(today.adding(days: -back, calendar: calendar), waking: minutes)
        }
        let history = ScoreHistory(days, calendar: calendar)
        let anchors = Strain.Anchors(restingHeartRate: 55, maximumHeartRate: 190, sex: .male)
        let quiet = try XCTUnwrap(Strain.quietIntensity(today, history: history, anchors: anchors).value)
        let expected = try XCTUnwrap(Statistics.median(days.compactMap { inputs in
            Statistics.median(inputs.wakingHeartRate.map { anchors.intensity($0.bpm) })
        }))
        XCTAssertLessThan(expected, Strain.quietCap)
        XCTAssertEqual(quiet, expected, accuracy: 1e-12)
        XCTAssertNil(history.wakingMiddle(today))
    }
}

/// Strain's headline sets the day against your usual day.
final class StrainWordsTests: XCTestCase {
    private let usual = UsualRange(low: 5.1, high: 8.8)

    func testAPastDayAgainstYourUsual() {
        let words = StrainModel.words(9.6, measured: 805, inWorkouts: 40, usual: usual, isToday: false)
        XCTAssertEqual(words.headline, "Harder than your usual day")
        XCTAssertEqual(words.explanation, "Your usual 5.1–8.8. From 805 minutes of heart rate, 40 in workouts.")
        XCTAssertEqual(StrainModel.words(6, measured: 805, inWorkouts: 40, usual: usual, isToday: false).headline, "A usual day for you")
        XCTAssertEqual(StrainModel.words(3, measured: 805, inWorkouts: 40, usual: usual, isToday: false).headline, "Lighter than your usual day")
    }

    func testTodayIsStillAddingUp() {
        XCTAssertEqual(StrainModel.words(9.6, measured: 500, inWorkouts: 0, usual: usual, isToday: true).headline, "Already harder than your usual day")
        XCTAssertEqual(StrainModel.words(6, measured: 500, inWorkouts: 0, usual: usual, isToday: true).headline, "In your usual day so far")
        XCTAssertEqual(StrainModel.words(3, measured: 500, inWorkouts: 0, usual: usual, isToday: true).headline, "Lighter than your usual day so far")
    }

    func testWithoutAUsualDayItSaysWhereTheNumberComesFrom() {
        let words = StrainModel.words(4, measured: 300, inWorkouts: 0, usual: nil, isToday: true)
        XCTAssertEqual(words.headline, "From 300 measured minutes, 0 in workouts")
        XCTAssertEqual(words.explanation, "How hard your heart has worked today, from 0 to 21.")
    }

    func testStepsByHourNameTheBusiestHour() {
        let today = Day(year: 2026, month: 11, day: 28)
        let calendar = TestCalendar.utc
        var hours = Array(repeating: 0.0, count: 24)
        hours[9] = 640.4
        hours[17] = 1_920
        let shown = StrainModel.hours(hours, day: today, calendar: calendar)
        XCTAssertEqual(shown.count, 24)
        XCTAssertEqual(shown[17].label, "17:00")
        XCTAssertEqual(shown[9].steps, 640)
        XCTAssertEqual(StrainModel.stepsSentence(shown), "\(Format.number(2_560)) steps, the most (\(Format.number(1_920))) from 17:00.")
        XCTAssertTrue(StrainModel.hours(Array(repeating: 0, count: 24), day: today, calendar: calendar).isEmpty)
        XCTAssertTrue(StrainModel.hours(nil, day: today, calendar: calendar).isEmpty)
        XCTAssertNil(StrainModel.stepsSentence([]))
    }
}
