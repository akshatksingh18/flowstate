import XCTest
@testable import FlowState

final class SleepNightsTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let saturday = Day(year: 2026, month: 11, day: 28)

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date { TestCalendar.date(2026, 11, day, hour, minute) }

    private func segment(_ start: Date, _ end: Date, _ stage: SleepSegment.Stage, watch: Bool = true) -> SleepSegment {
        SleepSegment(start: start, end: end, stage: stage, fromWatch: watch)
    }

    /// 23:00 to 07:00 with one awake spell: 7 h 50 min asleep.
    private var watchNight: [SleepSegment] {
        [
            segment(at(27, 23), at(28, 3), .core),
            segment(at(28, 3), at(28, 5), .deep),
            segment(at(28, 5), at(28, 5, 10), .awake),
            segment(at(28, 5, 10), at(28, 7), .rem),
        ]
    }

    func testNightCrossingMidnightBelongsToTheDayItEnds() throws {
        let night = try XCTUnwrap(SleepNights.group(watchNight, calendar: calendar).main[saturday])
        XCTAssertEqual(night.start, at(27, 23))
        XCTAssertEqual(night.end, at(28, 7))
        XCTAssertEqual(night.asleepSeconds, 7 * 3600 + 50 * 60)
        XCTAssertEqual(night.awakeSeconds, 600)
        XCTAssertEqual(night.interruptions, 1)
        XCTAssertEqual(night.stageSeconds, ["core": 14_400, "deep": 7_200, "rem": 6_600])
        XCTAssertEqual(night.phases?.map(\.stage), [.core, .deep, .awake, .rem])
        XCTAssertEqual(night.phases?.first?.start, night.start)
        XCTAssertEqual(night.phases?.last?.end, night.end)
        XCTAssertTrue(night.fromWatch)
    }

    /// Days stored before phases were kept still decode.
    func testNightStoredWithoutPhasesDecodes() throws {
        let night = try XCTUnwrap(SleepNights.group(watchNight, calendar: calendar).main[saturday])
        XCTAssertEqual(try JSONDecoder().decode(SleepNight.self, from: JSONEncoder().encode(night)), night)
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(night)) as? [String: Any])
        XCTAssertNotNil(old.removeValue(forKey: "phases"))
        let decoded = try JSONDecoder().decode(SleepNight.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertNil(decoded.phases)
        XCTAssertEqual(decoded.stageSeconds, night.stageSeconds)
        XCTAssertNil(SleepTimeline.make(decoded, calendar: calendar))
    }

    func testTimelinePlacesStagesAndClockTimes() throws {
        let night = try XCTUnwrap(SleepNights.group(watchNight, calendar: calendar).main[saturday])
        let timeline = try XCTUnwrap(SleepTimeline.make(night, calendar: calendar))
        XCTAssertEqual(timeline.spans.map(\.lane), [2, 3, 0, 1])
        XCTAssertEqual(timeline.spans.first, .init(lane: 2, from: 0, to: 0.5))
        XCTAssertEqual(try XCTUnwrap(timeline.spans.last).to, 1, accuracy: 1e-9)
        // 00:00 and 06:00 would touch the end labels.
        XCTAssertEqual(timeline.ticks.map(\.label), ["23:00", "02:00", "04:00", "07:00"])
        XCTAssertEqual(timeline.ticks[1].position, 0.375, accuracy: 1e-9)
    }

    func testTimelineNeedsStages() throws {
        XCTAssertNil(SleepTimeline.make(nil, calendar: calendar))
        let plain = [segment(at(27, 23), at(28, 3), .unspecified), segment(at(28, 3), at(28, 3, 10), .awake),
                     segment(at(28, 3, 10), at(28, 7), .unspecified)]
        XCTAssertNil(SleepTimeline.make(SleepNights.group(plain, calendar: calendar).main[saturday], calendar: calendar))
    }

    func testWatchSamplesWinOverOtherSources() throws {
        let phone = segment(at(27, 22, 30), at(28, 7, 30), .unspecified, watch: false)
        let night = try XCTUnwrap(SleepNights.group(watchNight + [phone], calendar: calendar).main[saturday])
        XCTAssertEqual(night.asleepSeconds, 7 * 3600 + 50 * 60)
        XCTAssertEqual(night.start, at(27, 23))
    }

    func testOverlappingSamplesCountOnce() throws {
        let segments = [
            segment(at(28, 0), at(28, 4), .unspecified, watch: false),
            segment(at(28, 2), at(28, 6), .unspecified, watch: false),
        ]
        let night = try XCTUnwrap(SleepNights.group(segments, calendar: calendar).main[saturday])
        XCTAssertEqual(night.asleepSeconds, 6 * 3600)
        XCTAssertFalse(night.fromWatch)
    }

    func testAfternoonSleepIsANap() {
        let nap = segment(at(28, 14), at(28, 14, 40), .core)
        let result = SleepNights.group(watchNight + [nap], calendar: calendar)
        XCTAssertEqual(result.main[saturday]?.end, at(28, 7))
        XCTAssertEqual(result.naps[saturday]?.map(\.asleepSeconds), [2_400])
    }

    func testLongGapSplitsSessionsAndTheLongestIsMain() {
        let segments = [
            segment(at(28, 1), at(28, 3), .core),
            segment(at(28, 5, 30), at(28, 6), .core),
        ]
        let result = SleepNights.group(segments, calendar: calendar)
        XCTAssertEqual(result.main[saturday]?.asleepSeconds, 7_200)
        XCTAssertEqual(result.naps[saturday]?.count, 1)
    }

    func testShortGapStaysOneSession() {
        let segments = [
            segment(at(28, 1), at(28, 2), .core),
            segment(at(28, 3, 30), at(28, 4), .core),
        ]
        let result = SleepNights.group(segments, calendar: calendar)
        XCTAssertEqual(result.main[saturday]?.asleepSeconds, 5_400)
        XCTAssertNil(result.naps[saturday])
    }

    func testInBedAloneIsNotSleep() {
        XCTAssertTrue(SleepNights.group([segment(at(27, 23), at(28, 7), .inBed)], calendar: calendar).main.isEmpty)
    }

    func testUnionSeconds() {
        let intervals = [
            DateInterval(start: at(28, 0), duration: 100),
            DateInterval(start: at(28, 0).addingTimeInterval(50), duration: 100),
            DateInterval(start: at(28, 1), duration: 10),
        ]
        XCTAssertEqual(SleepNights.unionSeconds(intervals), 160)
        XCTAssertEqual(SleepNights.unionSeconds([]), 0)
    }

    /// 23:00 to 07:00 in `zone` on the night before the 28th, marked with that zone when `marked`.
    private func night(in zone: String, marked: Bool) throws -> [SleepSegment] {
        var local = calendar
        local.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
        let start = try XCTUnwrap(local.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 23)))
        return [SleepSegment(start: start, end: start.addingTimeInterval(8 * 3600), stage: .core, fromWatch: true,
                             timeZone: marked ? local.timeZone : nil)]
    }

    private func zoned(_ zone: String) throws -> Calendar {
        var zoned = calendar
        zoned.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
        return zoned
    }

    /// A night slept in Tokyo ends at 22:00 the evening before in London; Health's zone keeps it
    /// on the morning it ended, and the day's summary keeps its sleep.
    func testANightKeepsItsMorningAfterFlyingWest() throws {
        let london = try zoned("Europe/London")
        XCTAssertNotNil(SleepNights.group(try night(in: "Asia/Tokyo", marked: false), calendar: london).main[saturday.adding(days: -1)],
                        "without Health's zone it lands on the evening before")
        let result = SleepNights.group(try night(in: "Asia/Tokyo", marked: true), calendar: london)
        XCTAssertNotNil(result.main[saturday])
        XCTAssertNil(result.main[saturday.adding(days: -1)])
        let summary = DailyInputs(RawDay(day: saturday, sleep: try night(in: "Asia/Tokyo", marked: true)), calendar: london)
        XCTAssertEqual(summary.sleep?.asleepSeconds, 8 * 3600)
    }

    /// A night slept in Los Angeles ends after midnight in Tokyo; it stays on the same morning.
    func testANightKeepsItsMorningAfterFlyingEast() throws {
        let tokyo = try zoned("Asia/Tokyo")
        XCTAssertNotNil(SleepNights.group(try night(in: "America/Los_Angeles", marked: false), calendar: tokyo).main[saturday.adding(days: 1)])
        XCTAssertNotNil(SleepNights.group(try night(in: "America/Los_Angeles", marked: true), calendar: tokyo).main[saturday])
    }
}
