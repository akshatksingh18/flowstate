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

    func testRunningSplitsIntoEasyAndHarderMinutesByWeek() throws {
        let anchors = Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male)
        // Zone 2 ends at 70% of the 140 bpm reserve: 148 bpm.
        func runDay(_ day: Day, _ bpms: [Double], activity: UInt = WorkoutRecord.running) -> DailyInputs {
            let begin = day.start(calendar: calendar).addingTimeInterval(18 * 3_600)
            let record = WorkoutRecord(activity: activity, start: begin, end: begin.addingTimeInterval(Double(bpms.count) * 60),
                                       activeEnergy: nil, fromWatch: true, distance: 5_000)
            let waking = bpms.indices.map { HeartRateMinute(minute: 18 * 60 + $0, bpm: bpms[$0]) }
            return storedDay(day, waking: waking, workouts: [record])
        }
        let days = [
            runDay(Day(year: 2026, month: 10, day: 30), Array(repeating: 160, count: 30)),
            runDay(Day(year: 2026, month: 11, day: 10), Array(repeating: 130, count: 30)),
            runDay(Day(year: 2026, month: 11, day: 12), Array(repeating: 160, count: 30), activity: WorkoutRecord.walking),
            runDay(today, Array(repeating: 130, count: 30) + Array(repeating: 160, count: 10)),
        ]
        let split = try XCTUnwrap(RunIntensity.make(days, anchors: anchors, today: today, weekday: 2, calendar: calendar))
        XCTAssertEqual(split.weeks.map(\.start), [2, 9, 16, 23].map { Day(year: 2026, month: 11, day: $0) })
        XCTAssertEqual(split.weeks.map(\.easy), [0, 1_800, 0, 1_800])
        XCTAssertEqual(split.weeks.map(\.hard), [0, 0, 0, 600])
        XCTAssertEqual(split.runs, 2)
        XCTAssertEqual(split.headline, "86% easy, 14% harder")
        XCTAssertNil(RunIntensity.make([days[3]], anchors: anchors, today: today, weekday: 2, calendar: calendar))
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
        XCTAssertEqual(model.recent?.duration, 3_530)
        XCTAssertEqual(model.recent?.activeDays, 2)
        XCTAssertEqual(model.recent?.days.last?.seconds, 1_800)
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

/// The week against WHO's advice, and how far a run goes past your recent longest.
final class TrainingLoadTests: XCTestCase {
    private let calendar = TestCalendar.utc
    /// A Wednesday; the week starts Monday, Nov 30.
    private let today = Day(year: 2026, month: 12, day: 2)

    private func run(_ day: Day, km: Double) -> WorkoutRecord {
        let start = day.start(calendar: calendar).addingTimeInterval(8 * 3_600)
        return WorkoutRecord(activity: WorkoutRecord.running, start: start, end: start.addingTimeInterval(3_600), activeEnergy: nil,
                             fromWatch: true, distance: km * 1_000)
    }

    func testTheWeekCountsMinutesAndStrengthDaysUpToToday() throws {
        let monday = today.adding(days: -2, calendar: calendar), tuesday = today.adding(days: -1, calendar: calendar)
        let lift = WorkoutRecord(activity: 50, start: tuesday.start(calendar: calendar), end: tuesday.start(calendar: calendar).addingTimeInterval(3_600),
                                 activeEnergy: nil, fromWatch: true)
        let history = [
            storedDay(monday, exerciseMinutes: 30), storedDay(tuesday, workouts: [lift], exerciseMinutes: 20),
            storedDay(today), storedDay(today.adding(days: 1, calendar: calendar), exerciseMinutes: 90),
        ]
        let week = try XCTUnwrap(ActivityWeek.make(history: history, liftDays: [monday], today: today, weekday: 2, calendar: calendar))
        XCTAssertEqual(week.days.map(\.minutes), [30, 20, nil, nil, nil, nil, nil])
        XCTAssertEqual(week.total, 50)
        XCTAssertEqual(week.strengthDays, 2)
        XCTAssertFalse(week.isMet)
        XCTAssertNil(ActivityWeek.make(history: [storedDay(today)], liftDays: [], today: today, weekday: 2, calendar: calendar))
    }

    func testTheLimitIsTheLongestOfThirtyDaysPlusTen() throws {
        let runs = [(Day(year: 2026, month: 10, day: 20), 15.0), (Day(year: 2026, month: 11, day: 15), 10.0), (Day(year: 2026, month: 11, day: 20), 6.0)]
            .map { (day: $0.0, record: run($0.0, km: $0.1)) }
        let longest = try XCTUnwrap(RunJump.longest(runs, before: today.start(calendar: calendar)))
        XCTAssertEqual(longest.metres, 10_000)
        XCTAssertEqual(longest.day, Day(year: 2026, month: 11, day: 15))
        XCTAssertEqual(longest.limit, 11_000, accuracy: 0.001)

        let jump = try XCTUnwrap(RunJump.jump(run(today, km: 12.4), runs: runs))
        XCTAssertEqual(jump.share, 0.24, accuracy: 0.0001)
        XCTAssertNil(RunJump.jump(run(today, km: 10.5), runs: runs))
        XCTAssertNil(RunJump.jump(run(today, km: 12), runs: []))
    }

    func testARunsPageNotesAJump() {
        let earlier = Day(year: 2026, month: 11, day: 15)
        let runs = [(day: earlier, record: run(earlier, km: 10))]
        let model = WorkoutDetailModel.make(record: run(today, km: 12.4), day: today, today: today, detail: WorkoutDetail(), anchors: nil,
                                            runs: runs, calendar: calendar)
        XCTAssertEqual(model.jump?.title, "24% past your longest run in 30 days")
        let calm = WorkoutDetailModel.make(record: run(today, km: 10.4), day: today, today: today, detail: WorkoutDetail(), anchors: nil,
                                           runs: runs, calendar: calendar)
        XCTAssertNil(calm.jump)
    }

    func testSevenDayStrainSitsAgainstTheFourSpansBefore() throws {
        let us = Locale(identifier: "en_US")
        let today = Day(year: 2026, month: 11, day: 28)
        // Every day 8 until the last 7 days (Nov 21–27), which are 11; today itself is left out.
        let strain: (Day) -> Double? = { day in
            if day == today { return 20 }
            return day >= Day(year: 2026, month: 11, day: 21) ? 11 : day.day % 2 == 0 ? 8 : 9
        }
        let weeks = try XCTUnwrap(StrainWeeks.make(today: today, calendar: calendar, strain: strain))
        XCTAssertEqual(weeks.spans.count, StrainWeeks.count)
        XCTAssertEqual(weeks.latest, StrainWeeks.Span(end: Day(year: 2026, month: 11, day: 27), average: 11))
        let usual = try XCTUnwrap(weeks.usual)
        XCTAssertGreaterThanOrEqual(usual.lowerBound, 8)
        XCTAssertLessThanOrEqual(usual.upperBound, 9)
        XCTAssertTrue(weeks.headline(locale: us).hasPrefix("11.0 a day, above your usual "))
        // Fewer than 5 scored days in the last 7 shows nothing.
        let sparse: (Day) -> Double? = { day in day >= Day(year: 2026, month: 11, day: 21) && day.day % 3 != 0 ? nil : 8 }
        XCTAssertNil(StrainWeeks.make(today: today, calendar: calendar, strain: sparse))
        // Without earlier spans there is no usual band, and the headline says so.
        let recent: (Day) -> Double? = { day in day >= Day(year: 2026, month: 11, day: 21) ? 8 : nil }
        let alone = try XCTUnwrap(StrainWeeks.make(today: today, calendar: calendar, strain: recent))
        XCTAssertNil(alone.usual)
        XCTAssertEqual(alone.headline(locale: us), "8.0 a day over the last 7 days")
    }
    // MARK: Week plan

    func testWeekPlanSaysTodaysDayAndCarriesAMissedOne() {
        let calendar = TestCalendar.utc
        // Lifts Mon, Wed, Fri; runs Tue, Sat; the week starts Monday (2). Dec 7, 2026 is a Monday.
        let plan = WeekPlan(liftDays: [2, 4, 6, 9], runDays: [3, 7], runMinutes: 200, runIndoor: nil)
        XCTAssertEqual(plan.liftDays, [2, 4, 6], "weekdays out of range are dropped")
        XCTAssertEqual(plan.runMinutes, 120, "the length is clamped")
        let wednesday = Day(year: 2026, month: 12, day: 9)
        let lift = plan.status(.lift, done: 1, doneToday: false, today: wednesday, weekday: 2, calendar: calendar)
        XCTAssertEqual(lift, WeekPlan.Status(kind: .lift, done: 1, target: 3, doneToday: false, carried: false))
        XCTAssertEqual(lift.map { plan.line($0, liftName: "Pull A") }, "Lift day: Pull A · 1 of 3 done this week")
        // Thursday, no lift since Monday: Wednesday's carries over, since only Friday is left.
        let thursday = Day(year: 2026, month: 12, day: 10)
        let carried = plan.status(.lift, done: 1, doneToday: false, today: thursday, weekday: 2, calendar: calendar)
        XCTAssertEqual(carried?.carried, true)
        XCTAssertEqual(carried.map { plan.line($0) }, "Lift day, carried over · 1 of 3 done this week")
        XCTAssertNil(plan.status(.lift, done: 2, doneToday: false, today: thursday, weekday: 2, calendar: calendar),
                     "on track: Friday is enough")
        XCTAssertNil(plan.status(.lift, done: 3, doneToday: false, today: wednesday, weekday: 2, calendar: calendar))
        let done = plan.status(.lift, done: 2, doneToday: true, today: wednesday, weekday: 2, calendar: calendar)
        XCTAssertEqual(done.map { plan.line($0) }, "Lift done · 2 of 3 this week")
        let indoor = WeekPlan(runDays: [3], runMinutes: 30, runIndoor: true)
        let tuesday = Day(year: 2026, month: 12, day: 8)
        let run = indoor.status(.run, done: 0, doneToday: false, today: tuesday, weekday: 2, calendar: calendar)
        XCTAssertEqual(run.map { indoor.line($0) }, "Run day: 30 min on the treadmill · 0 of 1 done this week")
        XCTAssertNil(WeekPlan().status(.run, done: 0, doneToday: false, today: tuesday, weekday: 2, calendar: calendar))
        XCTAssertEqual(plan.summary(weekday: 2, calendar: calendar, locale: Locale(identifier: "en_US")),
                       "Lifts Mon, Wed, Fri · runs Tue, Sat, 120 min")
        XCTAssertEqual(WeekPlan.ordered([1, 2, 7], weekday: 2), [2, 7, 1])
        XCTAssertEqual(plan.runDates(from: wednesday, count: 14, limit: 3, calendar: calendar),
                       [Day(year: 2026, month: 12, day: 12), Day(year: 2026, month: 12, day: 15), Day(year: 2026, month: 12, day: 19)])
    }

    func testWeekPlanLinesCountLiftsHealthRunsAndTreadmillRuns() {
        let calendar = TestCalendar.utc
        let plan = WeekPlan(liftDays: [2, 4, 6], runDays: [3, 7])
        let now = TestCalendar.date(2026, 12, 12, 9) // Saturday
        let monday = TestCalendar.date(2026, 12, 7, 18)
        let lifts = [LiftWorkout(startedAt: monday, endedAt: monday.addingTimeInterval(3_600)),
                     LiftWorkout(startedAt: TestCalendar.date(2026, 12, 11, 18), endedAt: TestCalendar.date(2026, 12, 11, 19))]
        let run = WorkoutRecord(activity: WorkoutRecord.running, start: TestCalendar.date(2026, 12, 8, 7),
                                end: TestCalendar.date(2026, 12, 8, 7, 30), activeEnergy: nil, fromWatch: true)
        let history = [storedDay(Day(year: 2026, month: 12, day: 8), workouts: [run])]
        let lines = WeekPlanLine.lines(plan, finished: lifts, splits: [], history: history, treadmill: [], now: now, weekday: 2, calendar: calendar)
        XCTAssertEqual(lines, ["Lift day, carried over · 2 of 3 done this week", "Run day: 30 min · 1 of 2 done this week"])
        let start = TestCalendar.date(2026, 12, 12, 8)
        let treadmill = TreadmillSession(startedAt: start, endedAt: start.addingTimeInterval(1_800),
                                         segments: [TreadmillSession.Segment(start: start, mode: .run, speed: 3)])
        let after = WeekPlanLine.lines(plan, finished: lifts, splits: [], history: history, treadmill: [treadmill], now: now, weekday: 2, calendar: calendar)
        XCTAssertEqual(after.last, "Run done · 2 of 2 this week")
        XCTAssertEqual(WeekPlanLine.lines(WeekPlan(), finished: lifts, splits: [], history: history, treadmill: [], now: now, weekday: 2), [])
    }

    func testARunningTreadmillSessionIsNamedByTheMachineItIsOn() {
        var session = TreadmillSession.start(at: TestCalendar.date(2026, 12, 24, 8))
        XCTAssertEqual(session.liveTitle, Treadmill.title(.walk))
        session.set(at: TestCalendar.date(2026, 12, 24, 8, 20)) { $0.mode = .stairs }
        XCTAssertEqual(session.liveTitle, Treadmill.title(.stairs))
    }
}
