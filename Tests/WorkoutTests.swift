import XCTest
@testable import FlowState

final class WorkoutTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let start = TestCalendar.date(2026, 11, 28, 18, 10)
    /// A Saturday.
    private let today = Day(year: 2026, month: 11, day: 28)

    /// Distance every 100 m, one pace (s per km) for each full km, then `tail` metres at the last pace.
    private func series(_ paces: [Double], tail: Double = 0) -> [DistancePoint] {
        var points = [DistancePoint(time: start, metres: 0)]
        var time = 0.0, metres = 0.0
        func run(_ distance: Double, pace: Double) {
            var left = distance
            while left > 0 {
                let step = min(100, left)
                left -= step
                metres += step
                time += step / 1_000 * pace
                points.append(DistancePoint(time: start.addingTimeInterval(time), metres: metres))
            }
        }
        for pace in paces { run(1_000, pace: pace) }
        if tail > 0, let last = paces.last { run(tail, pace: last) }
        return points
    }

    private func runRecord(_ offset: Double = 0, seconds: Double, metres: Double) -> WorkoutRecord {
        WorkoutRecord(activity: WorkoutRecord.running, start: start.addingTimeInterval(offset),
                      end: start.addingTimeInterval(offset + seconds), activeEnergy: nil, fromWatch: true, distance: metres)
    }

    func testSplitsAndTheShortLastSplit() {
        let splits = WorkoutProgress.splits(series([344, 335, 329], tail: 200))
        XCTAssertEqual(splits.count, 4)
        XCTAssertEqual(splits[0].seconds, 344, accuracy: 1e-6)
        XCTAssertEqual(splits[2].pace, 329, accuracy: 1e-6)
        XCTAssertEqual(splits[3].metres, 200, accuracy: 1e-6)
        XCTAssertEqual(splits[3].pace, 329, accuracy: 1e-6)
        XCTAssertEqual(WorkoutDetailModel.fastestNote(splits), "Longer bar: faster. Fastest km: 3rd.")
    }

    func testMileSplitsAndLabels() {
        let record = WorkoutRecord(activity: WorkoutRecord.running, start: start, end: start.addingTimeInterval(1_700),
                                   activeEnergy: 380, fromWatch: true, distance: 5_000)
        let detail = WorkoutDetail(distance: series([360, 360, 340, 320, 320]))
        let units = Units(distance: .mi, energy: .kJ)
        let model = WorkoutDetailModel.make(record: record, day: today, today: today, detail: detail, anchors: nil, units: units,
                                            calendar: calendar)
        XCTAssertEqual(model.stats.map(\.label), ["Distance", "Time", "Pace /mi", "kJ (Apple)"])
        XCTAssertEqual(model.stats.map(\.value), ["\(Format.number(3.11, digits: 2)) mi", "28:20", "9:07", Format.number(1_590)])
        XCTAssertEqual(model.splits.count, 4)
        XCTAssertEqual(model.splits[0].metres, 1_609.344)
        XCTAssertEqual(model.splits[0].pace, 360, accuracy: 1e-6)
        XCTAssertEqual(WorkoutDetailModel.fastestNote(model.splits, units: units), "Longer bar: faster. Fastest mi: 3rd.")

        let line = WorkoutLine.lines([record], strain: nil, units: units, calendar: calendar).first
        XCTAssertEqual(line?.sub, "\(Format.number(3.11, digits: 2)) mi · 28:20 · 9:07 /mi")
    }

    func testTinyRemainderIsDropped() {
        XCTAssertEqual(WorkoutProgress.splits(series([300, 300], tail: 30)).count, 2)
        XCTAssertTrue(WorkoutProgress.splits([]).isEmpty)
        XCTAssertNil(WorkoutDetailModel.fastestNote(WorkoutProgress.splits(series([300], tail: 400))))
    }

    func testBestEffortFindsTheFastestStretch() throws {
        let points = series([360, 360, 300, 300, 360])
        XCTAssertEqual(try XCTUnwrap(WorkoutProgress.bestEffort(points, metres: 2_000)), 600, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(WorkoutProgress.bestEffort(points, metres: 5_000)), 1_680, accuracy: 1e-6)
        XCTAssertNil(WorkoutProgress.bestEffort(points, metres: 5_001))
    }

    func testZonesUseHeartRateReserve() throws {
        let anchors = Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male)
        // Reserve shares 50%, 65% and 95%; the last sample stands for 30 s, not the 70 s to the end.
        let samples = [120.0, 141, 183].enumerated().map {
            HeartRateSample(time: start.addingTimeInterval(Double($0.offset) * 10), bpm: $0.element)
        }
        let end = start.addingTimeInterval(90)
        XCTAssertEqual(WorkoutProgress.zones(samples, end: end, anchors: anchors), [10, 10, 0, 0, 30])
        let average = try XCTUnwrap(WorkoutProgress.averageHeartRate(samples, end: end))
        XCTAssertEqual(average, (1_200 + 1_410 + 183 * 30) / 50, accuracy: 1e-9)
        XCTAssertNil(WorkoutProgress.averageHeartRate([], end: end))
    }

    func testAMergedHeartRateSampleCountsItsWholeStretch() {
        let anchors = Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male)
        let samples = [
            HeartRateSample(time: start, bpm: 141, end: start.addingTimeInterval(300)),
            HeartRateSample(time: start.addingTimeInterval(400), bpm: 183),
        ]
        let zones = WorkoutProgress.zones(samples, end: start.addingTimeInterval(500), anchors: anchors)
        XCTAssertEqual(zones, [0, 300, 0, 0, 30])
    }

    func testPaceScalesWithHeartRateAboveRest() throws {
        let effort = WorkoutProgress.RunEffort(day: today, pace: 330, heartRate: 160)
        // 110 bpm above rest at 330 s/km; at 150 bpm (100 above rest) the speed is 100/110 as high.
        XCTAssertEqual(try XCTUnwrap(WorkoutProgress.pace(effort, at: 150, resting: 50)), 363, accuracy: 1e-9)
        XCTAssertNil(WorkoutProgress.pace(.init(day: today, pace: 330, heartRate: 60), at: 150, resting: 50))
        XCTAssertEqual(WorkoutProgress.referenceHeartRate([effort, .init(day: today, pace: 300, heartRate: 147)]), 155)
    }

    func testRunEffortsNeedHeartRateCover() {
        let run = runRecord(seconds: 20 * 60, metres: 4_000)
        let full = (18 * 60 + 10..<18 * 60 + 30).map { HeartRateMinute(minute: $0, bpm: 150) }
        let efforts = WorkoutProgress.runEfforts([storedDay(today, waking: full, workouts: [run])], calendar: calendar)
        XCTAssertEqual(efforts, [WorkoutProgress.RunEffort(day: today, pace: 300, heartRate: 150)])
        let sparse = Array(full.prefix(10))
        XCTAssertTrue(WorkoutProgress.runEfforts([storedDay(today, waking: sparse, workouts: [run])], calendar: calendar).isEmpty)
        let short = runRecord(seconds: 10 * 60, metres: 2_000)
        XCTAssertTrue(WorkoutProgress.runEfforts([storedDay(today, waking: full, workouts: [short])], calendar: calendar).isEmpty)
    }

    func testWeeklyPaceGroupsByTheChosenWeek() {
        let monday = Day(year: 2026, month: 11, day: 23), sunday = Day(year: 2026, month: 11, day: 22)
        let efforts = [
            WorkoutProgress.RunEffort(day: sunday, pace: 300, heartRate: 150),
            WorkoutProgress.RunEffort(day: monday, pace: 320, heartRate: 150),
            WorkoutProgress.RunEffort(day: today, pace: 340, heartRate: 150),
        ]
        let byMonday = WorkoutProgress.weeklyPace(efforts, reference: 150, resting: 50, weekday: 2, calendar: calendar)
        XCTAssertEqual(byMonday.map(\.runs), [1, 2])
        XCTAssertEqual(byMonday.last?.pace ?? 0, 330, accuracy: 1e-9)
        let bySunday = WorkoutProgress.weeklyPace(efforts, reference: 150, resting: 50, weekday: 1, calendar: calendar)
        XCTAssertEqual(bySunday.map(\.runs), [3])
    }

    func testWorkoutsListSplitsThisWeekFromEarlier() {
        let profile = Profile(birthday: Day(year: 1996, month: 6, day: 1), sex: .male)
        func run(_ day: Day, km: Double) -> DailyInputs {
            let begin = day.start(calendar: calendar).addingTimeInterval(18 * 3_600)
            let record = WorkoutRecord(activity: WorkoutRecord.running, start: begin, end: begin.addingTimeInterval(1_800),
                                       activeEnergy: nil, fromWatch: true, distance: km * 1_000)
            return storedDay(day, workouts: [record])
        }
        let tuesday = Day(year: 2026, month: 11, day: 24), lastFriday = Day(year: 2026, month: 11, day: 20)
        let inputs = [run(today, km: 5.2), run(tuesday, km: 8), run(lastFriday, km: 12.4)]
        let us = Locale(identifier: "en_US")
        let model = WorkoutsModel.make(history: inputs, profile: profile, today: today, weekday: 2, calendar: calendar, locale: us)
        XCTAssertEqual(model.weeks.map(\.title), ["This week", "Last week"])
        XCTAssertEqual(model.weeks.first?.items.map(\.ref.day), [today, tuesday])
        XCTAssertEqual(model.weeks.first?.total, "2 workouts · 1h 00m · 13.2 km")
        XCTAssertEqual(model.weeks.last?.items.map(\.ref.day), [lastFriday])
        XCTAssertEqual(model.bests.longestRun, WorkoutsModel.Bests.Run(metres: 12_400, day: lastFriday))
        XCTAssertEqual(model.bests.runsThisMonth, 3)
        XCTAssertEqual(model.bests.bestMonthRuns, 3)
        XCTAssertEqual(model.effortRuns.count, 3)
        XCTAssertNil(model.paceTrend)
    }

    func testATreadmillSessionIsARowUnlessAWorkoutCoversIt() {
        let profile = Profile(birthday: Day(year: 1996, month: 6, day: 1), sex: .male)
        let begin = today.start(calendar: calendar).addingTimeInterval(7 * 3_600)
        var walk = TreadmillSession.start(at: begin)
        walk.endedAt = begin.addingTimeInterval(1_800)
        let tuesday = Day(year: 2026, month: 11, day: 24)
        let covered = tuesday.start(calendar: calendar).addingTimeInterval(7 * 3_600)
        var watched = TreadmillSession.start(at: covered)
        watched.endedAt = covered.addingTimeInterval(1_800)
        let indoor = WorkoutRecord(activity: WorkoutRecord.walking, start: covered.addingTimeInterval(60),
                                   end: covered.addingTimeInterval(1_790), activeEnergy: nil, fromWatch: true)
        let running = TreadmillSession.start(at: .now)
        let inputs = [storedDay(tuesday, workouts: [indoor])]
        let model = WorkoutsModel.make(history: inputs, profile: profile, today: today, weekday: 2,
                                       treadmill: [walk, watched, running], calendar: calendar, locale: Locale(identifier: "en_US"))
        let rows = model.weeks.first?.items ?? []
        XCTAssertEqual(rows.map(\.name), ["Treadmill walk", "Walk"])
        XCTAssertEqual(rows.first?.treadmill, walk.id)
        XCTAssertNil(rows.last?.treadmill)
        XCTAssertEqual(model.weeks.first?.total.hasPrefix("2 workouts"), true)
        XCTAssertEqual(model.recent?.headline, "2 workouts in the last 7 days")
    }

    func testEffortRanksTheNewestRun() throws {
        let fast = series([300, 300, 300, 300, 300]), slow = series([330, 330, 330, 330, 330])
        let newest = runRecord(seconds: 1_650, metres: 5_000), older = runRecord(-86_400, seconds: 1_500, metres: 5_000)
        let effort = try XCTUnwrap(WorkoutsModel.effort([(newest, slow), (older, fast)]))
        XCTAssertEqual(effort.best, 1_500, accuracy: 1e-6)
        XCTAssertEqual(effort.bestStart, older.start)
        XCTAssertEqual(effort.latestRank, 2)
        XCTAssertEqual(try XCTUnwrap(effort.latest), 1_650, accuracy: 1e-6)
        XCTAssertNil(WorkoutsModel.effort([(newest, series([300, 300]))]))
    }

    func testDetailStatsFromTheRecordAndSamples() {
        let record = WorkoutRecord(activity: WorkoutRecord.running, start: start, end: start.addingTimeInterval(1_500),
                                   activeEnergy: 380, fromWatch: true, distance: 5_000, elevationGain: 42, maxHeartRate: 181)
        let detail = WorkoutDetail(distance: series([300, 300, 300, 300, 300]))
        let model = WorkoutDetailModel.make(record: record, day: today, today: today, detail: detail, anchors: nil, calendar: calendar)
        XCTAssertEqual(model.stats.map(\.label), ["Distance", "Time", "Pace /km", "Max bpm", "Climb", "kcal (Apple)"])
        XCTAssertEqual(model.splits.count, 5)
        XCTAssertEqual(model.bestFiveKm ?? 0, 1_500, accuracy: 1e-6)
        XCTAssertTrue(model.zones.isEmpty)
        XCTAssertNil(model.how)
        XCTAssertTrue(model.title.hasPrefix("Run · today"))
    }

    func testZonesReadInWordsAndHeartRates() throws {
        let zones = WorkoutDetailModel.zones([1_800, 40, 0, 600, 0])
        XCTAssertEqual(zones.map(\.time), ["30 min", "40 s", "0 min", "10 min", "0 min"])
        XCTAssertEqual(zones.map(\.name), WorkoutDetailModel.zoneNames)
        XCTAssertEqual(zones[3].share, 1.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(WorkoutDetailModel.mostTime(zones), "most time: easy")
        XCTAssertTrue(WorkoutDetailModel.zones([0, 0, 0, 0, 0]).isEmpty)

        let anchors = Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male)
        let ranges = WorkoutDetailModel.zoneRanges(anchors)
        XCTAssertEqual(ranges, ["up to 134", "134 to 148", "148 to 162", "162 to 176", "176 and up"])
        let how = try XCTUnwrap(HowItWorks.workout(zones: ranges, anchors: anchors))
        XCTAssertEqual(how.parts.first?.rows.map(\.value), ranges)
        XCTAssertNil(HowItWorks.workout(zones: ranges, anchors: nil))
    }
}
