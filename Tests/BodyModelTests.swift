import SwiftData
import XCTest
@testable import FlowState

final class BodyModelTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let calendar = TestCalendar.utc

    private func day(_ month: Int, _ day: Int, year: Int = 2026) -> Day { Day(year: year, month: month, day: day) }

    private func reading(_ kilograms: Double, _ day: Int, _ hour: Int = 7, unit: MassUnit = .kg) -> WeightReading {
        let date = TestCalendar.date(2026, 11, day, hour)
        return WeightReading(id: UUID(), day: Day(date, calendar: calendar), kilograms: kilograms, enteredUnit: unit,
                             measuredAt: date, revision: 1, healthRevision: nil)
    }

    /// Losing exactly 0.5 kg a week from 80 kg on 1 November, weighed on Sundays and on the 28th.
    private var losing: [WeightReading] {
        [1, 8, 15, 22, 28].map { reading(80 - Double($0 - 1) * 0.5 / 7, $0) }
    }

    private func photo(_ pose: PhotoPose, _ day: Int, _ hour: Int = 8) -> ProgressPhoto {
        ProgressPhoto(id: UUID(), day: self.day(11, day), pose: pose, takenAt: TestCalendar.date(2026, 11, day, hour), jpeg: Data())
    }

    // MARK: Engine

    func testTrendIsTheSlopeOverFourWeeksAndNeedsEnoughDays() throws {
        let trend = try XCTUnwrap(BodyProgress.trend(losing, endingOn: day(11, 28), calendar: calendar))
        XCTAssertEqual(trend.perWeek, -0.5, accuracy: 1e-9)
        XCTAssertEqual(trend.span, 27)
        XCTAssertNil(BodyProgress.trend(Array(losing.prefix(3)), endingOn: day(11, 28), calendar: calendar))
        // Four days inside ten days isn't two weeks.
        XCTAssertNil(BodyProgress.trend([20, 22, 25, 28].map { reading(80, $0) }, endingOn: day(11, 28), calendar: calendar))
    }

    func testOnTargetFollowsThePhaseDirection() {
        let cut = GoalPhase(phase: .cut, startDay: day(11, 1), ratePerWeek: -0.5)
        XCTAssertTrue(BodyProgress.onTarget(-0.6, phase: cut))
        XCTAssertTrue(BodyProgress.onTarget(-0.5, phase: cut))
        XCTAssertFalse(BodyProgress.onTarget(-0.4, phase: cut))
        XCTAssertTrue(BodyProgress.onTarget(0.3, phase: GoalPhase(phase: .bulk, startDay: day(11, 1), ratePerWeek: 0.25)))
        let maintain = GoalPhase(phase: .maintain, startDay: day(11, 1))
        XCTAssertTrue(BodyProgress.onTarget(-0.2, phase: maintain))
        XCTAssertFalse(BodyProgress.onTarget(0.3, phase: maintain))
        XCTAssertFalse(BodyProgress.onTarget(-1, phase: GoalPhase(phase: .cut, startDay: day(11, 1))))
        XCTAssertFalse(BodyProgress.onTarget(-1, phase: nil))
    }

    func testTargetStartsAtThePhaseMeanAndStopsAtItsEnd() {
        let readings = [reading(80, 1), reading(79.5, 8)]
        let phase = GoalPhase(phase: .cut, startDay: day(11, 8), ratePerWeek: -0.5, endDay: day(11, 22))
        XCTAssertEqual(BodyProgress.target(on: day(11, 15), phase: phase, readings: readings, calendar: calendar) ?? 0, 79.0, accuracy: 1e-9)
        XCTAssertEqual(BodyProgress.target(on: day(11, 29), phase: phase, readings: readings, calendar: calendar) ?? 0, 78.5, accuracy: 1e-9)
        XCTAssertNil(BodyProgress.target(on: day(11, 7), phase: phase, readings: readings, calendar: calendar))
        XCTAssertEqual(BodyProgress.endsNear(80, ratePerWeek: -0.5, from: day(11, 1), to: day(11, 29), calendar: calendar), 78, accuracy: 1e-9)
    }

    func testScaleCheckNeedsAWeekOfLoggedAndEstimatedDays() throws {
        let days = (1...7).map { day(11, $0) }
        var eaten = Dictionary(uniqueKeysWithValues: days.map { ($0, 2000.0) })
        eaten[day(11, 8)] = 5000
        let maintenance = Dictionary(uniqueKeysWithValues: days.map { ($0, 2550.0) })
        let check = try XCTUnwrap(BodyProgress.scaleCheck(eaten: eaten, maintenance: maintenance))
        XCTAssertEqual(check.days, 7)
        XCTAssertEqual(check.eaten, 2000)
        XCTAssertEqual(check.predictedPerWeek, -0.5, accuracy: 1e-9)
        XCTAssertNil(BodyProgress.scaleCheck(eaten: eaten, maintenance: maintenance.filter { $0.key != day(11, 1) }))
    }

    func testWeighInsGroupByWeekAndMarkTheDaysFirst() {
        // Monday weeks: the 22nd is a Sunday, the 23rd a Monday.
        let readings = [reading(78.4, 28, 7), reading(79.3, 28, 19), reading(78.2, 29, 7), reading(78.6, 22, 7)]
        let weeks = BodyProgress.weighInWeeks(readings, weekday: 2, calendar: calendar)
        XCTAssertEqual(weeks.map(\.start), [day(11, 23), day(11, 16)])
        XCTAssertEqual(weeks[0].kilograms, 78.3, accuracy: 1e-9)
        XCTAssertEqual(weeks[0].items.map(\.reading.kilograms), [78.2, 79.3, 78.4])
        XCTAssertEqual(weeks[0].items.map(\.counts), [true, false, true])

        let sections = BodyModel.weighIns(readings, today: day(11, 29), weekday: 2, calendar: calendar, locale: us)
        XCTAssertEqual(sections.map(\.title), ["This week", "Last week"])
        XCTAssertEqual(sections[0].mean, "average 78.3")
        XCTAssertEqual(sections[0].rows.map(\.label), ["Sunday", "Saturday", "Saturday"])
        XCTAssertEqual(sections[0].rows.map(\.sub), ["07:00", "19:00 · after the first, not counted", "07:00 · the day's weight"])
        XCTAssertEqual(sections[0].rows.first?.value, "78.2")
    }

    func testSiteChangeIsOverFourWeeksOrSinceTheFirst() throws {
        let sessions: [BodyMeasurement] = [
            BodyMeasurement(day: day(11, 29), recordedAt: TestCalendar.date(2026, 11, 29, 8), inches: [.waistNavel: 32.4]),
            BodyMeasurement(day: day(11, 1), recordedAt: TestCalendar.date(2026, 11, 1, 8), inches: [.waistNavel: 32.8]),
            BodyMeasurement(day: day(10, 20), recordedAt: TestCalendar.date(2026, 10, 20, 8), inches: [.waistNavel: 33, .hips: 38]),
        ]
        let change = try XCTUnwrap(BodyProgress.change(at: .waistNavel, over: 28, history: sessions, calendar: calendar))
        XCTAssertEqual(change.inches, -0.4, accuracy: 1e-9)
        XCTAssertEqual(change.since, day(11, 1))
        let recent = try XCTUnwrap(BodyProgress.change(at: .waistNavel, over: 28, history: Array(sessions.prefix(2)), calendar: calendar))
        XCTAssertEqual(recent.since, day(11, 1))
        XCTAssertNil(BodyProgress.change(at: .hips, over: 28, history: sessions, calendar: calendar))
    }

    func testPhotoSetsKeepTheLatestOfEachPosePerDay() {
        let later = photo(.front, 29, 9)
        let photos = [photo(.front, 1), photo(.side, 1), photo(.front, 29, 8), later, photo(.back, 29)]
        let sets = BodyProgress.photoSets(photos)
        XCTAssertEqual(sets.map(\.day), [day(11, 29), day(11, 1)])
        XCTAssertEqual(sets[0].photos.map(\.pose), [.front, .back])
        XCTAssertEqual(sets[0].photos.first?.id, later.id)
        XCTAssertEqual(BodyProgress.photo(.side, onOrBefore: day(11, 29), in: photos)?.day, day(11, 1))
        XCTAssertNil(BodyProgress.photo(.back, onOrBefore: day(11, 28), in: photos))
    }

    func testRateTakesThePhasesSign() {
        XCTAssertEqual(GoalPhase.rate(0.5, for: .cut), -0.5)
        XCTAssertEqual(GoalPhase.rate(0.25, for: .bulk), 0.25)
        XCTAssertNil(GoalPhase.rate(0.5, for: .maintain))
        XCTAssertNil(GoalPhase.rate(0, for: .cut))
        XCTAssertNil(GoalPhase.rate(nil, for: .cut))
    }

    @MainActor
    func testPhaseKeepsItsRateAndEndAndRefusesBadOnes() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = BodyLog(context: container.mainContext, calendar: calendar)
        let start = day(11, 29)
        XCTAssertThrowsError(try log.setPhase(.cut, from: start, ratePerWeek: -2)) { XCTAssertEqual($0 as? BodyLog.Failure, .implausibleRate) }
        XCTAssertThrowsError(try log.setPhase(.cut, from: start, endDay: start)) { XCTAssertEqual($0 as? BodyLog.Failure, .endBeforeStart) }
        try log.setPhase(.cut, from: start, ratePerWeek: -0.5, endDay: day(2, 1, year: 2027))
        try log.setPhase(.bulk, from: start, ratePerWeek: 0.25)
        let phases = try log.phases()
        XCTAssertEqual(phases.count, 1)
        XCTAssertEqual(phases.first?.ratePerWeek, 0.25)
        XCTAssertNil(phases.first?.endDay)
    }

    @MainActor
    func testScreenDataSavesWeighInsAndTheGoal() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        XCTAssertFalse(data.logWeight(20, .kg, at: .now))
        XCTAssertEqual(data.error, "Saving the weigh-in failed: Weights between 30 and 300 kg are accepted.")
        XCTAssertTrue(data.logWeight(172.8, .lb, at: .now))
        let reading = try XCTUnwrap(data.weighIns().first)
        XCTAssertTrue(data.correctWeight(reading, to: 78.2, .kg))
        XCTAssertEqual(data.weighIns().first?.kilograms, 78.2)
        XCTAssertEqual(data.weighIns().first?.revision, 2)

        let today = Day(.now)
        XCTAssertTrue(data.setPhase(.cut, from: today, rate: 0.5, endDay: today.adding(days: 60)))
        XCTAssertTrue(data.setPhase(.maintain, from: today, rate: 0.5, endDay: today.adding(days: 60)))
        let records = data.body(on: today, profile: Profile(), history: [])
        XCTAssertEqual(records.phases.map(\.phase), [.maintain])
        XCTAssertNil(records.phases.first?.ratePerWeek)
        XCTAssertNil(records.phases.first?.endDay)
        XCTAssertEqual(records.readings.count, 1)
        XCTAssertNil(records.scale)
        XCTAssertNil(data.error)
    }

    // MARK: Page

    func testPageReadsTheMeanTrendGoalAndWeeks() throws {
        let phase = GoalPhase(phase: .cut, startDay: day(11, 1), ratePerWeek: -0.5, endDay: day(2, 1, year: 2027))
        let sessions = [BodyMeasurement(day: day(11, 28), recordedAt: TestCalendar.date(2026, 11, 28, 8), inches: [.waistNavel: 32.4]),
                        BodyMeasurement(day: day(11, 1), recordedAt: TestCalendar.date(2026, 11, 1, 8), inches: [.waistNavel: 33])]
        let records = ScreenData.BodyRecords(readings: losing, measurements: sessions, photos: [photo(.front, 28)], phases: [phase],
                                             scale: BodyProgress.ScaleCheck(eaten: 2000, maintenance: 2550, days: 7),
                                             foodGoal: 2000, maintenance: 2550)
        let model = BodyModel.make(records, today: day(11, 28), weekday: 2, calendar: calendar, locale: us)
        let hero = try XCTUnwrap(model.hero)
        XCTAssertEqual(hero.value, "78.3")
        XCTAssertEqual(hero.caption, "7-day average")
        XCTAssertEqual(hero.trend, "−0.5 kg per week over 4 weeks")
        XCTAssertEqual(hero.goal, "Cut · target −0.5 kg per week · until Feb 1")

        XCTAssertEqual(model.dots.count, 5)
        XCTAssertEqual(model.target.map(\.day), [day(11, 1), day(11, 28)])
        XCTAssertEqual(model.target.first?.value, 80)
        XCTAssertEqual(model.weeks.map(\.onTarget), [true, true, true, false])
        XCTAssertEqual(model.weeksFooter, "Each week's average against the week before. Coloured: on target (0.5 kg or more lost).")

        XCTAssertEqual(model.tapeDay, "Nov 28")
        XCTAssertEqual(model.sites.map(\.value), ["32.4"])
        XCTAssertEqual(model.sites.first?.sub, "−0.6 in since Nov 1")
        XCTAssertEqual(model.sites.first?.trend, [33, 32.4])
        XCTAssertEqual(model.photoSets.map(\.label), ["Nov 28"])
        XCTAssertEqual(model.scale.map(\.value), ["2,000 kcal", "2,550 kcal", "−0.5 kg/week", "−0.5 kg/week"])

        let kilojoules = BodyModel.make(records, today: day(11, 28), weekday: 2, units: Units(energy: .kJ), calendar: calendar, locale: us)
        XCTAssertEqual(kilojoules.scale.map(\.value), ["8,368 kJ", "10,669 kJ", "−0.5 kg/week", "−0.5 kg/week"])
        XCTAssertTrue(kilojoules.scaleNote.contains("roughly 32,200 kJ per kg"))
    }

    func testEmptyPageAndWording() {
        let model = BodyModel.make(.empty, today: day(11, 28), weekday: 2, calendar: calendar, locale: us)
        XCTAssertNil(model.hero)
        XCTAssertTrue(model.weeks.isEmpty)
        XCTAssertTrue(model.scale.isEmpty)
        XCTAssertEqual(model.unit, .kg)

        XCTAssertEqual(BodyProgress.displayUnit([reading(80, 1), reading(80, 2, unit: .lb)]), .lb)
        XCTAssertEqual(BodyModel.weight(80, .lb, locale: us), "176.4")
        XCTAssertEqual(BodyModel.rate(-0.5, .lb, locale: us), "−1.1 lb per week")
        XCTAssertEqual(BodyModel.goalLine(nil, .kg), "Tap Goal at the top to set a goal")
        XCTAssertEqual(BodyModel.goalLine(GoalPhase(phase: .maintain, startDay: day(11, 1)), .kg), "Maintain")
        XCTAssertEqual(BodyModel.weeksFooter(nil, .kg, locale: us), "Each week's average against the week before. Set a goal to see which weeks were on target.")
        XCTAssertEqual(BodyModel.weeksFooter(GoalPhase(phase: .maintain, startDay: day(11, 1)), .kg, locale: us),
                       "Each week's average against the week before. Coloured: on target (within 0.25 kg).")
    }
}
