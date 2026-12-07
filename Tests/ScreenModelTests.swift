import XCTest
@testable import FlowState

final class ScreenModelTests: XCTestCase {
    private let calendar = TestCalendar.utc
    /// A Saturday.
    private let today = Day(year: 2026, month: 11, day: 28)
    private let thirty = Profile(birthday: Day(year: 1996, month: 6, day: 1), sex: .male)

    func testWaitingSummaryShowsHistoryFilling() {
        let summary = ScoreSummary.waiting(.recovery, .calibrating("Nights with your Watch", have: 3, need: 14))
        XCTAssertFalse(summary.isReady)
        XCTAssertEqual(summary.text, "3/14")
        XCTAssertEqual(summary.unit, "nights")
        XCTAssertEqual(summary.fraction, 3.0 / 14, accuracy: 1e-9)
        XCTAssertEqual(summary.tone, .muted)
        XCTAssertEqual(ScoreSummary.unit("Minutes of heart rate today"), "min")
        XCTAssertEqual(ScoreSummary.unit("Days with your Watch"), "days")
        XCTAssertEqual(Waiting.inSentence("Nights with your Watch"), "nights with your Watch")
        XCTAssertEqual(summary.sub, "Nights with your Watch")
        // Before the first night the card says what it needs, not just what it counts.
        XCTAssertEqual(ScoreSummary.waiting(.strain, .calibrating("Nights with your Watch", have: 0, need: 14)).sub,
                       "Needs 14 nights with your Watch")
    }

    func testStrainCaptionSaysWhatTheNumberIsMadeOf() {
        let anchors = Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        func workout(_ activity: UInt, _ strain: Double) -> Strain.Workout {
            Strain.Workout(record: WorkoutRecord(activity: activity, start: start, end: start.addingTimeInterval(1_800), activeEnergy: 300, fromWatch: true),
                           minutes: 30, netLoad: 0, strain: strain)
        }
        func day(_ workouts: [Strain.Workout]) -> Strain {
            Strain(strain: 9.7, netLoad: 0, anchors: anchors, quietIntensity: 0.1, measuredMinutes: 60, workoutMinutes: 30, workouts: workouts)
        }
        XCTAssertEqual(ScoreSummary.strain(.ready(day([]))).sub, "from 60 min of heart rate")
        XCTAssertEqual(ScoreSummary.strain(.ready(day([workout(WorkoutRecord.running, 8)]))).sub, "Run 8.0 of it")
        XCTAssertEqual(ScoreSummary.strain(.ready(day([workout(WorkoutRecord.running, 8), workout(WorkoutRecord.walking, 1.1)]))).sub,
                       "Run 8.0 and \(Format.activity(WorkoutRecord.walking)) 1.1 of it")
    }

    func testRecoveryWithoutHistoryIsNotAScore() {
        let model = RecoveryModel.make(history: [], day: today, calendar: calendar)
        XCTAssertFalse(model.summary.isReady)
        XCTAssertTrue(model.drivers.isEmpty)
    }

    func testWeekLoadSaysHowHardTheWeekIs() {
        XCTAssertEqual(StrainModel.WeekLoad(thisWeek: 112, usual: 100, weeks: 4).sentence, "12% harder than usual so far.")
        XCTAssertEqual(StrainModel.WeekLoad(thisWeek: 80, usual: 100, weeks: 4).sentence, "20% easier than usual so far.")
        XCTAssertEqual(StrainModel.WeekLoad(thisWeek: 104, usual: 100, weeks: 4).sentence, "About as hard as usual so far.")
    }

    func testStrainWeekFollowsTheChosenFirstDay() {
        let history = ScoreHistory([], calendar: calendar)
        let monday = StrainModel.week(history: history, profile: thirty, today: today, weekday: 2, calendar: calendar)
        XCTAssertEqual(monday.map(\.day).first, Day(year: 2026, month: 11, day: 23))
        XCTAssertEqual(monday.firstIndex { $0.isToday }, 5)
        XCTAssertEqual(monday[5].label, "Today")

        let sunday = StrainModel.week(history: history, profile: thirty, today: today, weekday: 1, calendar: calendar)
        XCTAssertEqual(sunday.map(\.day).first, Day(year: 2026, month: 11, day: 22))
        XCTAssertEqual(sunday.firstIndex { $0.isToday }, 6)
    }

    func testSleepNeedIsForTonightAndCountsTodaysNap() {
        let start = TestCalendar.date(2026, 11, 27, 23, 30)
        let inputs = [storedDay(today, sleep: night(start: start, asleepHours: 7), napSeconds: 1_800)]
        let model = SleepModel.make(history: inputs, profile: thirty, day: today, target: 8 * 3_600, calendar: calendar)
        XCTAssertEqual(model.need.naps, 1_800)
        XCTAssertEqual(model.need.target, 8 * 3_600)
        XCTAssertEqual(model.bedtimes.map(\.isLast), [true])
    }
}
