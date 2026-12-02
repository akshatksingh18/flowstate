import XCTest
@testable import FlowState

final class GoalCheckInTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let calendar = TestCalendar.utc
    /// A Monday; the week starts on Monday (weekday 2).
    private let today = Day(year: 2026, month: 11, day: 30)
    private let learned = LearnedMaintenance(daily: 2_400, margin: 90, days: 28)

    private func cut(_ rate: Double? = -0.5, start: Int = 1, end: Day? = nil) -> GoalPhase {
        GoalPhase(phase: .cut, startDay: Day(year: 2026, month: 11, day: start), ratePerWeek: rate, endDay: end)
    }

    private func find(_ phase: GoalPhase?, goal: Double?, learned: LearnedMaintenance? = nil, on day: Day? = nil,
                      trend: BodyProgress.Trend? = nil, answered: Day? = nil) -> GoalCheckIn? {
        GoalCheckIn.find(today: day ?? today, weekday: 2, phase: phase, learned: learned ?? self.learned, goal: goal,
                         trend: trend, answered: answered, calendar: calendar)
    }

    // MARK: Rules

    func testCutSuggestsWhatTheRateAsks() throws {
        // 2,400 burned − 0.5 kg × 7,700 / 7 = 1,850.
        let checkIn = try XCTUnwrap(find(cut(), goal: 2_000))
        XCTAssertEqual(checkIn.week, today)
        XCTAssertEqual(checkIn.wanted, 1_850, accuracy: 1e-9)
        XCTAssertEqual(checkIn.suggested, 1_850)
        XCTAssertFalse(checkIn.isPartial)
        XCTAssertFalse(checkIn.isOnTrack)
    }

    func testBulkAndMaintainMoveUp() throws {
        let bulk = GoalPhase(phase: .bulk, startDay: Day(year: 2026, month: 11, day: 1), ratePerWeek: 0.25)
        // 2,400 + 0.25 × 1,100 = 2,675, rounded to 2,680.
        XCTAssertEqual(try XCTUnwrap(find(bulk, goal: 2_400)).suggested, 2_680)
        let maintain = GoalPhase(phase: .maintain, startDay: Day(year: 2026, month: 11, day: 1))
        let steady = try XCTUnwrap(find(maintain, goal: 2_000))
        XCTAssertEqual(steady.rate, 0)
        XCTAssertEqual(steady.suggested, 2_400)
    }

    func testOneStepIsAtMostFourHundred() throws {
        let checkIn = try XCTUnwrap(find(cut(), goal: 2_400))
        XCTAssertEqual(checkIn.suggested, 2_000)
        XCTAssertTrue(checkIn.isPartial)
    }

    func testNeverUnderFifteenHundredAndSilentWhenItCantMove() throws {
        let low = LearnedMaintenance(daily: 1_700, margin: 90, days: 28)
        // What the rate asks (1,150) is under the floor.
        XCTAssertEqual(try XCTUnwrap(find(cut(), goal: 1_600, learned: low)).suggested, 1_500)
        XCTAssertTrue(try XCTUnwrap(find(cut(), goal: 1_600, learned: low)).isPartial)
        XCTAssertNil(find(cut(), goal: 1_500, learned: low))
        XCTAssertNil(find(cut(), goal: 1_450, learned: low))
    }

    func testWithinAHundredIsOnTrack() throws {
        let checkIn = try XCTUnwrap(find(cut(), goal: 1_900, trend: BodyProgress.Trend(perWeek: -0.45, span: 27)))
        XCTAssertNil(checkIn.suggested)
        XCTAssertTrue(checkIn.isOnTrack)
        XCTAssertFalse(checkIn.isPartial)
        XCTAssertEqual(checkIn.actual, -0.45)
    }

    func testSilentUntilItCanSayMuch() {
        XCTAssertNil(find(cut(), goal: 2_000, answered: today))
        // The same week, later on, is still answered.
        XCTAssertNil(find(cut(), goal: 2_000, on: today.adding(days: 3, calendar: calendar), answered: today))
        XCTAssertNotNil(find(cut(), goal: 2_000, answered: today.adding(days: -7, calendar: calendar)))
        XCTAssertNil(find(cut(start: 20), goal: 2_000))
        XCTAssertNotNil(find(cut(start: 16), goal: 2_000))
        XCTAssertNil(find(cut(end: Day(year: 2026, month: 11, day: 29)), goal: 2_000))
        XCTAssertNil(find(cut(nil), goal: 2_000))
        XCTAssertNil(find(nil, goal: 2_000))
        XCTAssertNil(find(cut(), goal: nil))
        XCTAssertNil(find(cut(), goal: 0))
        XCTAssertNil(GoalCheckIn.find(today: today, weekday: 2, phase: cut(), learned: nil, goal: 2_000, trend: nil,
                                      answered: nil, calendar: calendar))
    }

    // MARK: Words

    func testWordsForASuggestion() throws {
        let checkIn = try XCTUnwrap(find(cut(), goal: 2_000, trend: BodyProgress.Trend(perWeek: -0.2, span: 27)))
        let words = CheckInWords.make(checkIn, mass: .kg, locale: us)
        XCTAssertEqual(words.value, "1,850")
        XCTAssertEqual(words.say, "To lose 0.5 kg a week, eat about 1,850 a day.")
        XCTAssertEqual(words.detail, "Your weight is going down 0.2 kg a week on a goal of 2,000.")
        XCTAssertEqual(words.use, "Use 1,850")

        let partial = CheckInWords.make(try XCTUnwrap(find(cut(), goal: 2_400)), mass: .kg, locale: us)
        XCTAssertEqual(partial.say, "A step toward losing 0.5 kg a week: eat about 2,000 a day.")
        XCTAssertEqual(partial.detail, "Your goal is 2,400 a day now.")
    }

    func testWordsOnTrackMaintainAndBulk() throws {
        let onTrack = CheckInWords.make(try XCTUnwrap(find(cut(), goal: 1_900)), mass: .kg, locale: us)
        XCTAssertEqual(onTrack.value, "1,900")
        XCTAssertEqual(onTrack.say, "On track for your goal.")
        XCTAssertEqual(onTrack.detail, "Eating about 1,900 a day fits losing 0.5 kg a week.")
        XCTAssertNil(onTrack.use)

        let maintain = GoalPhase(phase: .maintain, startDay: Day(year: 2026, month: 11, day: 1))
        let steady = CheckInWords.make(try XCTUnwrap(find(maintain, goal: 2_000, trend: BodyProgress.Trend(perWeek: 0.01, span: 27))),
                                       mass: .kg, locale: us)
        XCTAssertEqual(steady.say, "To keep your weight steady, eat about 2,400 a day.")
        XCTAssertEqual(steady.detail, "Your weight is holding steady on a goal of 2,000.")

        let bulk = GoalPhase(phase: .bulk, startDay: Day(year: 2026, month: 11, day: 1), ratePerWeek: 0.25)
        XCTAssertEqual(CheckInWords.make(try XCTUnwrap(find(bulk, goal: 2_400)), mass: .kg, locale: us).say,
                       "To gain 0.25 kg a week, eat about 2,680 a day.")
    }

    func testWeightKeepsAPlannedRateWhole() {
        XCTAssertEqual(CheckInWords.weight(0.5, .kg, locale: us), "0.5")
        XCTAssertEqual(CheckInWords.weight(0.25, .kg, locale: us), "0.25")
        XCTAssertEqual(CheckInWords.weight(MassUnit.lb.kilograms(1), .lb, locale: us), "1.0")
    }

    func testHowUsesItsOwnNumbers() throws {
        let how = CheckInWords.how(try XCTUnwrap(find(cut(), goal: 2_000)), mass: .kg, locale: us)
        XCTAssertEqual(how.title, "How the check-in works")
        let text = how.parts.map(\.text).joined(separator: "\n")
        XCTAssertTrue(text.contains("2,400 kcal a day now"))
        XCTAssertTrue(text.contains("losing 0.5 kg a week, about 550 kcal a day under that"))
        XCTAssertTrue(text.contains("at most 400 kcal and never under 1,500"))
        XCTAssertTrue(text.contains("once your body goal is 14 days old"))
    }

    // MARK: Saving

    @MainActor
    func testEnergyGoalSetsAndRestores() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = FoodLog(context: container.mainContext, calendar: calendar)
        XCTAssertThrowsError(try log.setEnergy(1_850, from: today)) { XCTAssertEqual($0 as? FoodLog.Failure, .noGoal) }

        let start = Day(year: 2026, month: 11, day: 1)
        try log.setGoal(Nutrients(energy: 2_000, protein: 160), from: start)
        let replaced = try log.setEnergy(1_850, from: today)
        XCTAssertNil(replaced)
        XCTAssertEqual(try log.goal(on: today)?.targets.energy, 1_850)
        XCTAssertEqual(try log.goal(on: today)?.targets.protein, 160)
        XCTAssertEqual(try log.goal(on: start)?.targets.energy, 2_000)
        try log.restoreGoal(replaced, on: today)
        XCTAssertEqual(try log.goal(on: today)?.effectiveFrom, start)

        try log.setGoal(Nutrients(energy: 2_100, protein: 160), from: today)
        let same = try log.setEnergy(1_900, from: today)
        XCTAssertEqual(same?.targets.energy, 2_100)
        try log.restoreGoal(same, on: today)
        XCTAssertEqual(try log.goal(on: today)?.targets.energy, 2_100)
    }

    @MainActor
    func testUseMarksTheWeekAndUndoPutsItBack() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        XCTAssertTrue(data.setGoal(Nutrients(energy: 2_000), from: Day(year: 2026, month: 11, day: 1)))
        let checkIn = try XCTUnwrap(find(cut(), goal: 2_000))
        let undo = try XCTUnwrap(data.use(checkIn, on: today))
        XCTAssertEqual(data.preferences.checkInWeek, today)
        XCTAssertTrue(undo())
        XCTAssertNil(data.preferences.checkInWeek)
        data.dismiss(checkIn)
        XCTAssertEqual(data.preferences.checkInWeek, today)
        XCTAssertNil(data.error)
    }
}
