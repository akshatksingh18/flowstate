import XCTest
@testable import FlowState

final class TrendsTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 29)

    private func day(_ month: Int, _ day: Int) -> Day { Day(year: 2026, month: month, day: day) }

    private func reading(_ kilograms: Double, _ day: Int, unit: MassUnit = .kg) -> WeightReading {
        let date = TestCalendar.date(2026, 11, day, 7)
        return WeightReading(id: UUID(), day: self.day(11, day), kilograms: kilograms, enteredUnit: unit, measuredAt: date,
                             revision: 1, healthRevision: nil)
    }

    private func make(units: Units = Units()) -> TrendsModel {
        let history = [
            storedDay(day(10, 1), steps: 5000),
            storedDay(day(11, 26), steps: 8000),
            storedDay(day(11, 28), sleep: night(start: TestCalendar.date(2026, 11, 27, 23), asleepHours: 7.5), rmssd: 50, series: 2,
                      sleepingHeartRate: 52, steps: 9000),
            storedDay(day(11, 29), rmssd: 60, series: 2, steps: 4000),
        ]
        return TrendsModel.make(history: history, readings: [reading(80, 22, unit: .lb), reading(79, 28, unit: .lb)],
                                eaten: [day(11, 27): 2100, day(11, 29): 900], profile: Profile(), today: today, units: units, calendar: calendar)
    }

    func testMissingDaysAreLeftOutAndTotalsEndYesterday() {
        let model = make()
        XCTAssertEqual(model.series[.hrv]?.map(\.day), [day(11, 28), day(11, 29)])
        XCTAssertEqual(model.series[.hrv]?.last?.value ?? 0, 60, accuracy: 1e-9)
        XCTAssertEqual(model.series[.sleepingHeartRate]?.map(\.value), [52])
        XCTAssertEqual(model.series[.sleep]?.map(\.value), [7.5])
        XCTAssertEqual(model.series[.steps]?.map(\.day), [day(10, 1), day(11, 26), day(11, 28)])
        XCTAssertEqual(model.series[.calories]?.map(\.day), [day(11, 27)])
        XCTAssertEqual(model.series[.recovery], [])
    }

    func testSummaryCoversTheRange() {
        let model = make()
        let hrv = model.summary(.hrv, .week, calendar: calendar, locale: us)
        XCTAssertEqual([hrv.average, hrv.low, hrv.high, hrv.latest], ["55", "50", "60", "60"])
        XCTAssertNil(hrv.latestDay)

        let steps = model.summary(.steps, .week, calendar: calendar, locale: us)
        XCTAssertEqual(steps.latest, "9,000")
        XCTAssertEqual(steps.latestDay, "Nov 28")
        XCTAssertEqual(steps.average, "8,500")
        XCTAssertEqual(model.summary(.steps, .month, calendar: calendar, locale: us).values.count, 2)
        XCTAssertEqual(model.summary(.steps, .quarter, calendar: calendar, locale: us).values.count, 3)

        XCTAssertEqual(model.summary(.sleep, .week, calendar: calendar, locale: us).latest, "7h 30m")
        XCTAssertNil(model.summary(.recovery, .month, calendar: calendar, locale: us).average)
    }

    func testWeightReadsInTheLatestUnitAsTheSevenDayMean() throws {
        let model = make()
        XCTAssertEqual(model.units[.weight], "lb")
        let weight = try XCTUnwrap(model.series[.weight])
        XCTAssertEqual(weight.map(\.day), [day(11, 22), day(11, 28)])
        XCTAssertEqual(weight[1].value, 79.5 * MassUnit.poundsPerKilogram, accuracy: 1e-9)
        XCTAssertEqual(model.summary(.weight, .week, calendar: calendar, locale: us).latest, "175.3")
    }

    func testCaloriesReadInTheEnergyUnit() {
        XCTAssertEqual(make().units[.calories], "kcal")
        XCTAssertEqual(make().series[.calories]?.map(\.value), [2_100])
        let kilojoules = make(units: Units(energy: .kJ))
        XCTAssertEqual(kilojoules.units[.calories], "kJ")
        XCTAssertEqual(kilojoules.series[.calories]?.first?.value ?? 0, 8_786.4, accuracy: 1e-6)
    }

    func testWording() {
        let none = TrendsModel(today: day(11, 28), units: [:], series: [:])
        XCTAssertEqual(none.empty(.recovery, .week), "Wear your Watch to bed: your first Recovery score comes after 14 nights.")
        XCTAssertEqual(none.empty(.weight, .month), "Log your weight on Body and it shows up here.")
        XCTAssertEqual(make().empty(.weight, .week), "Nothing in the last 7 days. Try 3 months.")
        XCTAssertEqual(TrendsModel.text(.strain, 11.62, locale: us), "11.6")
        XCTAssertEqual(TrendsModel.text(.calories, 2140.4, locale: us), "2,140")
        XCTAssertEqual(TrendsModel.family(.sleepingHeartRate), .recovery)
        XCTAssertEqual(TrendsModel.family(.sleep), .sleep)
        XCTAssertEqual(TrendsModel.family(.calories), .accent)
        XCTAssertEqual(TrendsModel.Metric.allCases.filter(\.isDailyTotal), [.strain, .steps, .calories])
    }

    func testDomainPadsAndStaysAtOrAboveZero() {
        let cases: [(values: [Double], low: Double, high: Double)] = [([35, 57], 31.7, 60.3), ([0.2, 0.4], 0, 0.9), ([-1, 1], -1.5, 1.5), ([], 0, 1)]
        for (values, low, high) in cases {
            let domain = TrendsModel.domain(values)
            XCTAssertEqual(domain.lowerBound, low, accuracy: 1e-9)
            XCTAssertEqual(domain.upperBound, high, accuracy: 1e-9)
        }
    }
}
