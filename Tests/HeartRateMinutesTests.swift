import XCTest
@testable import FlowState

final class HeartRateMinutesTests: XCTestCase {
    private let day = DateInterval(start: TestCalendar.date(2026, 11, 28), end: TestCalendar.date(2026, 11, 29))

    private func at(_ hour: Int, _ minute: Int, _ second: Double = 0) -> Date {
        TestCalendar.date(2026, 11, 28, hour, minute).addingTimeInterval(second)
    }

    private func sample(_ date: Date, _ bpm: Double) -> TimedValue { TimedValue(start: date, end: date, value: bpm) }

    func testEachSampleCoversAtMostTenMinutes() {
        let minutes = HeartRateMinutes.build([sample(at(8, 0), 70), sample(at(8, 30), 80)], day: day, excluding: [])
        XCTAssertEqual(minutes.map(\.minute), Array(480..<490) + Array(510..<520))
        XCTAssertEqual(Set(minutes.prefix(10).map(\.bpm)), [70])
        XCTAssertEqual(Set(minutes.suffix(10).map(\.bpm)), [80])
    }

    func testALongSampleCoversItsOwnLength() {
        let merged = TimedValue(start: at(8, 0), end: at(8, 25), value: 140)
        XCTAssertEqual(HeartRateMinutes.build([merged], day: day, excluding: []).map(\.minute), Array(480..<505))
        let next = sample(at(8, 20), 150)
        let minutes = HeartRateMinutes.build([merged, next], day: day, excluding: [])
        XCTAssertEqual(minutes.first { $0.minute == 499 }?.bpm, 140)
        XCTAssertEqual(minutes.first { $0.minute == 500 }?.bpm, 150)
    }

    func testCloseSamplesAreTimeWeighted() throws {
        let samples = [sample(at(8, 0), 60), sample(at(8, 0, 30), 90), sample(at(8, 1), 100)]
        let first = try XCTUnwrap(HeartRateMinutes.build(samples, day: day, excluding: []).first)
        XCTAssertEqual(first.minute, 480)
        XCTAssertEqual(first.bpm, 75, accuracy: 1e-9)
    }

    func testSleepIsCutOut() {
        let sleep = DateInterval(start: at(6, 0), end: at(7, 0))
        let minutes = HeartRateMinutes.build([sample(at(6, 55), 50)], day: day, excluding: [sleep])
        XCTAssertEqual(minutes.map(\.minute), Array(420..<425))
    }

    func testAMinuteNeedsHalfItsTimeCovered() {
        let minutes = HeartRateMinutes.build([sample(at(9, 0, 45), 70)], day: day, excluding: [])
        XCTAssertEqual(minutes.map(\.minute), Array(541...550))
    }

    func testSamplesOutsideTheDayAreIgnored() {
        let before = TestCalendar.date(2026, 11, 27, 23, 58)
        XCTAssertTrue(HeartRateMinutes.build([sample(before, 70)], day: day, excluding: []).isEmpty)
    }

    func testEncodesAsAPair() throws {
        let data = try JSONEncoder().encode(HeartRateMinute(minute: 5, bpm: 70.5))
        XCTAssertEqual(String(decoding: data, as: UTF8.self), "[5,70.5]")
        XCTAssertEqual(try JSONDecoder().decode(HeartRateMinute.self, from: data), HeartRateMinute(minute: 5, bpm: 70.5))
    }
}
