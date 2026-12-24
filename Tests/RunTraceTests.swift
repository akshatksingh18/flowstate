import XCTest
@testable import FlowState

/// The run page's trace, coloured route, cadence and effort.
final class RunTraceTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let start = TestCalendar.date(2026, 12, 6, 17, 30)
    private let today = Day(year: 2026, month: 12, day: 6)

    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    /// 3 m/s, a little over 5:33 /km, for `seconds`, standing still over `stop`.
    private func distance(_ seconds: Double, stop: ClosedRange<Double>? = nil) -> [DistancePoint] {
        stride(from: 0.0, through: seconds, by: 5).map { time in
            guard let stop else { return DistancePoint(time: at(time), metres: time * 3) }
            let moving = min(time, stop.lowerBound) + max(0, time - stop.upperBound)
            return DistancePoint(time: at(time), metres: moving * 3)
        }
    }

    func testThePointsReadPaceHeartRateAndHeight() throws {
        let detail = WorkoutDetail(
            distance: distance(600),
            heartRate: stride(from: 0.0, through: 600, by: 5).map { HeartRateSample(time: at($0), bpm: 140) },
            route: stride(from: 0.0, through: 600, by: 1).map { RoutePoint(latitude: 0, longitude: $0 * 3 / 111_195, time: at($0), altitude: 20) }
        )
        let points = RunTrace.points(detail, start: start, end: at(600))
        XCTAssertEqual(points.count, 41)
        let middle = points[20]
        XCTAssertEqual(middle.metres, 900, accuracy: 0.01)
        XCTAssertEqual(try XCTUnwrap(middle.pace), 1_000 / 3, accuracy: 0.01)
        XCTAssertEqual(middle.heartRate, 140)
        XCTAssertEqual(middle.altitude, 20)
        XCTAssertTrue(RunTrace.points(WorkoutDetail(), start: start, end: at(600)).isEmpty)
    }

    func testAStopHasNoPace() {
        let points = RunTrace.points(WorkoutDetail(distance: distance(600, stop: 300...420)), start: start, end: at(600))
        XCTAssertNil(points[24].pace, "minute 6, standing still")
        XCTAssertNotNil(points[10].pace)
        XCTAssertNil(points[24].heartRate, "no heart rate was read")
    }

    func testTheRouteShadesFromFastToSlow() {
        // The first five minutes at 4 m/s, the next five at 2 m/s.
        var route: [RoutePoint] = []
        var longitude = 0.0
        for second in 0...600 {
            route.append(RoutePoint(latitude: 0, longitude: longitude, time: at(Double(second))))
            longitude += (second < 300 ? 4 : 2) / 111_195
        }
        let shares = RunTrace.shares(route)
        XCTAssertEqual(shares.count, 600)
        XCTAssertEqual(shares[100], 0, accuracy: 0.01)
        XCTAssertEqual(shares[500], 1, accuracy: 0.01)
        XCTAssertTrue(RunTrace.shares([]).isEmpty)
    }

    func testMetresBetweenPositions() {
        let a = RoutePoint(latitude: 0, longitude: 0, time: start)
        let b = RoutePoint(latitude: 0, longitude: 0.001, time: start)
        XCTAssertEqual(RunTrace.metres(a, b), 111.19, accuracy: 0.05)
    }

    func testCadenceIsStepsAMinute() throws {
        XCTAssertEqual(try XCTUnwrap(RunTrace.cadence(steps: 6_720, seconds: 2_400)), 168, accuracy: 0.001)
        XCTAssertNil(RunTrace.cadence(steps: nil, seconds: 2_400))
        XCTAssertNil(RunTrace.cadence(steps: 50, seconds: 30))
    }

    func testEffortTakesApplesWords() {
        XCTAssertEqual(WorkoutEffort(value: 3, isEstimate: false).word, "Easy")
        XCTAssertEqual(WorkoutEffort(value: 5, isEstimate: false).word, "Moderate")
        XCTAssertEqual(WorkoutEffort(value: 7, isEstimate: false).word, "Hard")
        XCTAssertEqual(WorkoutEffort(value: 9.5, isEstimate: false).word, "All out")
        let rated = WorkoutDetailModel.effort(WorkoutEffort(value: 7, isEstimate: false), strain: 8)
        XCTAssertEqual(rated.sub, "You rated it on the Watch · Hard")
        XCTAssertTrue(rated.footer.contains("how it felt"))
        let estimated = WorkoutDetailModel.effort(WorkoutEffort(value: 2, isEstimate: true), strain: nil)
        XCTAssertEqual(estimated.sub, "The Watch's estimate · Easy")
        XCTAssertTrue(estimated.footer.contains("Rate it on the Watch"))
    }

    func testTheRunPageGetsItsTraceCadenceAndEffort() {
        let record = WorkoutRecord(activity: WorkoutRecord.running, start: start, end: at(600), activeEnergy: nil, fromWatch: true, distance: 1_800)
        let detail = WorkoutDetail(distance: distance(600), steps: 1_680, effort: WorkoutEffort(value: 6, isEstimate: false))
        let model = WorkoutDetailModel.make(record: record, day: today, today: today, detail: detail, anchors: nil, strain: 4.2, calendar: calendar)
        XCTAssertEqual(model.trace.count, 41)
        XCTAssertTrue(model.stats.contains(WorkoutDetailModel.Stat(value: "168", label: "Cadence /min")))
        XCTAssertEqual(model.effort?.strain, 4.2)
        XCTAssertEqual(model.effort?.word, "Moderate")
    }

    func testAWorkoutWithoutHeartRateSaysSo() {
        func model(_ samples: [HeartRateSample]) -> WorkoutDetailModel {
            let record = WorkoutRecord(activity: 50, start: start, end: at(600), activeEnergy: nil, fromWatch: false)
            return .make(record: record, day: today, today: today, detail: WorkoutDetail(heartRate: samples),
                         anchors: nil, strain: nil, calendar: calendar)
        }
        XCTAssertTrue(model([]).hasNoHeartRate)
        XCTAssertFalse(model([HeartRateSample(time: at(10), bpm: 120), HeartRateSample(time: at(500), bpm: 130)]).hasNoHeartRate)
    }

    func testTheHeartLineSplitsByZoneAndStaysJoined() {
        let anchors = Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male)
        let samples = [100.0, 160, 160, 100].enumerated().map { HeartRateSample(time: at(Double($0.offset) * 60), bpm: $0.element) }
        let runs = WorkoutDetailModel.heartRuns(samples, anchors: anchors)
        XCTAssertEqual(runs.map(\.zone), [0, 2, 0])
        XCTAssertEqual(runs.map(\.points.count), [2, 3, 1])
        XCTAssertEqual(runs[0].points.last, runs[1].points.first)
        XCTAssertTrue(WorkoutDetailModel.recoveryWords(10).contains("slow band"))
        XCTAssertEqual(WorkoutDetailModel.recoveryWords(26), "Fell in the first minute, the Watch's reading")
    }

    func testALiftSessionsHeartWithoutAnchorsStillReadsItsRate() throws {
        let interval = DateInterval(start: start, duration: 600)
        let samples = stride(from: 0.0, to: 600, by: 30).map { HeartRateSample(time: at($0), bpm: $0 == 300 ? 150 : 120) }
        let heart = try XCTUnwrap(SessionHeart.make(samples, interval: interval, history: ScoreHistory([], calendar: calendar), profile: Profile()))
        XCTAssertNil(heart.strain, "no anchors in an empty history")
        XCTAssertEqual(heart.highest, 150)
        XCTAssertEqual(heart.average, 121.5, accuracy: 0.01)
        XCTAssertTrue(heart.zoneSeconds.isEmpty)
        XCTAssertNil(SessionHeart.make(Array(samples.prefix(4)), interval: interval, history: ScoreHistory([], calendar: calendar), profile: Profile()))
    }
}
