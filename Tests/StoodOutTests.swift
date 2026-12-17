import XCTest
@testable import FlowState

final class StoodOutTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let start = Day(year: 2026, month: 12, day: 1)

    /// Each vital's range is 10...20; a value of 25 is above it, 5 below.
    private func night(_ offset: Int, _ values: [Vitals.Kind: Double] = [:], alerts: [HeartAlert.Kind] = []) -> StoodOut.Night {
        let day = start.adding(days: offset, calendar: calendar)
        let readings = Vitals.Kind.allCases.map { kind in
            Vitals.Reading(kind: kind, value: values[kind] ?? 15, low: 10, high: 20, center: 15)
        }
        return StoodOut.Night(day: day, readings: readings,
                              alerts: alerts.map { HeartAlert(kind: $0, time: day.start(calendar: calendar), threshold: nil) })
    }

    func testThreeNightsRunningOnOneSide() {
        let nights = (0..<6).map { offset in
            night(offset, [.sleepingHeartRate: (1...3).contains(offset) ? 25 : 15, .hrv: offset == 4 ? 5 : 15])
        }
        let found = StoodOut.findings(nights)
        XCTAssertEqual(found.map(\.title), ["Sleeping heart rate above your range, 3 nights running"])
        XCTAssertEqual(found.first?.first, start.adding(days: 1, calendar: calendar))
        XCTAssertEqual(found.first?.last, start.adding(days: 3, calendar: calendar))
    }

    func testASideChangeStartsANewRun() {
        let values: [Double] = [25, 25, 5, 5, 5]
        let found = StoodOut.findings(values.indices.map { night($0, [.hrv: values[$0]]) })
        XCTAssertEqual(found.map(\.title), ["HRV below your range, 3 nights running"])
    }

    func testTwoOutOnOneNightAndOxygenNeverCounts() {
        let found = StoodOut.findings([
            night(0, [.hrv: 5, .breathing: 25, .temperature: 25]),
            night(1, [.oxygen: 5, .hrv: 5]),
        ])
        XCTAssertEqual(found.map(\.title), ["3 vitals outside your range: HRV, breathing rate and wrist temperature"])
    }

    func testHeartAlertsNewestFirst() {
        let found = StoodOut.findings([night(0, alerts: [.high]), night(2, alerts: [.irregular, .irregular])])
        XCTAssertEqual(found.map(\.title), ["Apple Watch sent 2 irregular rhythm alerts", "Apple Watch sent a high heart rate alert"])
        XCTAssertEqual(found.map(\.kind), [.alert, .alert])
    }

    func testNothingWithoutRanges() {
        let day = start
        let readings = [Vitals.Reading(kind: .hrv, value: 5, low: nil, high: nil, center: nil)]
        XCTAssertEqual(StoodOut.findings([StoodOut.Night(day: day, readings: readings, alerts: [])]), [])
    }

    func testWhen() {
        let one = StoodOut.Finding(kind: .alert, title: "", first: start, last: start)
        let run = StoodOut.Finding(kind: .run, title: "", first: start, last: start.adding(days: 2, calendar: calendar))
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(StoodOut.when(one, today: start, calendar: calendar, locale: locale), "Today")
        XCTAssertEqual(StoodOut.when(run, today: start, calendar: calendar, locale: locale), "Dec 1 to Dec 3")
    }
}
