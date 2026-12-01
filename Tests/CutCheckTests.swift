import XCTest
@testable import FlowState

/// The cut check, the calories learned from food and weight, and the days they count.
final class CutCheckTests: XCTestCase {
    private let us = Locale(identifier: "en_US")
    private let calendar = TestCalendar.utc
    private let today = Day(year: 2026, month: 11, day: 29)

    private func day(_ day: Int) -> Day { Day(year: 2026, month: 11, day: day) }

    private func weight(_ kilograms: Double, _ day: Int) -> WeightReading {
        let date = TestCalendar.date(2026, 11, day, 7)
        return WeightReading(id: UUID(), day: self.day(day), kilograms: kilograms, enteredUnit: .kg,
                             measuredAt: date, revision: 1, healthRevision: nil)
    }

    private func food(_ days: ClosedRange<Int>, protein: Double? = 130, fibre: Double? = 30) -> [Day: NutrientTotals] {
        var result: [Day: NutrientTotals] = [:]
        for number in days { result[day(number)] = NutrientTotals([Nutrients(energy: 2_000, protein: protein, fiber: fibre)]) }
        return result
    }

    // MARK: Shared

    func testLineIsLeastSquaresWithItsError() throws {
        let straight = try XCTUnwrap(Statistics.line([0, 1, 2, 3], [5, 7, 9, 11]))
        XCTAssertEqual(straight.slope, 2, accuracy: 1e-9)
        XCTAssertEqual(straight.error, 0, accuracy: 1e-9)
        let loose = try XCTUnwrap(Statistics.line([0, 1, 2], [0, 1, 1]))
        XCTAssertEqual(loose.slope, 0.5, accuracy: 1e-9)
        XCTAssertEqual(loose.error, (1.0 / 12).squareRoot(), accuracy: 1e-9)
        XCTAssertNil(Statistics.line([0, 1], [0, 1]))
        XCTAssertNil(Statistics.line([1, 1, 1], [0, 1, 2]))
    }

    func testHalfLoggedDaysArentWhole() {
        var days = food(1...3)
        days[day(4)] = NutrientTotals([Nutrients(energy: 900)])
        days[day(5)] = NutrientTotals([Nutrients()])
        XCTAssertEqual(FoodDays.whole(days).keys.sorted(), [day(1), day(2), day(3)])
        XCTAssertTrue(FoodDays.whole([:]).isEmpty)
    }

    // MARK: Cut check

    private func check(_ phase: GoalPhase? = nil, perWeek: Double = -0.4, food: [Day: NutrientTotals]) -> CutCheck? {
        CutCheck.find(phase: phase ?? GoalPhase(phase: .cut, startDay: day(1)), trend: BodyProgress.Trend(perWeek: perWeek, span: 27),
                      kilograms: 80, food: food, today: today, calendar: calendar)
    }

    func testSpeedComesFirstThenProteinThenFibre() {
        let poor = food(10...28, protein: 100, fibre: 15)
        XCTAssertEqual(check(perWeek: -0.64, food: poor), .tooFast(percent: 0.8))
        // 0.7% as shown isn't faster than 0.7%.
        XCTAssertEqual(check(perWeek: -0.58, food: poor), .lowProtein(grams: 100, wanted: 128))
        XCTAssertEqual(check(food: food(10...28, fibre: 15)), .lowFibre(grams: 15))
        XCTAssertNil(check(food: food(10...28)))
    }

    func testAveragesNeedTwoWeeksOfCompleteDays() {
        XCTAssertNil(check(food: food(16...28, protein: 100)))
        XCTAssertNil(check(food: food(10...28, protein: nil, fibre: nil)))
        XCTAssertEqual(CutCheck.average(.protein, food(1...14, protein: 90)), 90)
    }

    func testOnlyASettledCutIsChecked() {
        let poor = food(10...28, protein: 100)
        XCTAssertNil(check(GoalPhase(phase: .bulk, startDay: day(1)), food: poor))
        XCTAssertNil(check(GoalPhase(phase: .cut, startDay: day(20)), food: poor))
        XCTAssertNil(check(GoalPhase(phase: .cut, startDay: day(1), endDay: day(25)), food: poor))
        XCTAssertNil(CutCheck.find(phase: nil, trend: nil, kilograms: 80, food: poor, today: today, calendar: calendar))
    }

    func testCutWording() {
        let fast = BodyModel.cutNote(.tooFast(percent: 0.9), locale: us)
        XCTAssertEqual(fast.title, "Losing faster than 0.7% a week")
        XCTAssertTrue(fast.sub.hasPrefix("0.9% a week."))
        let protein = BodyModel.cutNote(.lowProtein(grams: 101.4, wanted: 128), locale: us)
        XCTAssertEqual(protein.title, "Protein averages 101 g a day")
        XCTAssertTrue(protein.sub.hasPrefix("About 128 g suits your weight."))
        XCTAssertEqual(BodyModel.cutNote(.lowFibre(grams: 15), locale: us).title, "Fibre averages 15 g a day")
    }

    // MARK: Learned calories

    private func weights(_ days: ClosedRange<Int>) -> [WeightReading] {
        days.map { weight(80 - Double($0 - 1) * 0.05, $0) }
    }

    private func learn(_ weights: [WeightReading], _ food: [Day: NutrientTotals]) -> LearnedMaintenance? {
        LearnedMaintenance.learn(before: today, food: food, readings: weights, calendar: calendar)
    }

    func testLearnsFromFoodAndTheWeightTrend() throws {
        let learned = try XCTUnwrap(learn(weights(1...28), food(1...28)))
        // Losing 50 g a day is 385 kcal a day beyond the food.
        XCTAssertEqual(learned.daily, 2_385, accuracy: 0.01)
        XCTAssertEqual(learned.margin, LearnedMaintenance.minimumMargin, accuracy: 0.01)
        XCTAssertEqual(learned.days, 28)
        XCTAssertEqual(learned.perWeek(eating: 2_000), -0.35, accuracy: 0.001)
    }

    func testAnUnsteadyWeightWidensTheRange() throws {
        let unsteady = (1...28).map { (number: Int) -> WeightReading in
            weight(80 - Double(number - 1) * 0.05 + (number.isMultiple(of: 2) ? 0.6 : -0.6), number)
        }
        let learned = try XCTUnwrap(learn(unsteady, food(1...28)))
        XCTAssertGreaterThan(learned.margin, LearnedMaintenance.minimumMargin)
    }

    func testLearningNeedsEnoughDaysWeighInsAndFood() {
        XCTAssertNil(learn([1, 5, 9, 13, 17, 21, 28].map { weight(80, $0) }, food(1...28)))
        XCTAssertNil(learn(weights(1...21), food(1...28)))
        XCTAssertNil(learn(weights(10...28), food(1...28)))
        XCTAssertNil(learn(weights(1...28), food(1...20)))
        XCTAssertNotNil(learn(weights(1...28), food(1...21)))
        // A day's own food and weight are still coming.
        XCTAssertNil(LearnedMaintenance.learn(before: day(1), food: food(1...28), readings: weights(1...28), calendar: calendar))
    }

    func testLearnedWording() {
        let learned = LearnedMaintenance(daily: 2_387, margin: 96, days: 28)
        let words = FoodModel.learned(learned, goal: 2_000, mass: .kg, locale: us)
        XCTAssertEqual(words.value, "2,390")
        XCTAssertEqual(words.source, "Learned from your food log and weight, last 28 days")
        XCTAssertEqual(words.range, "Likely between 2,290 and 2,480.")
        XCTAssertEqual(words.goal, "At your goal of \(Units().energyText(2_000, locale: us)) expect about \(Format.minus)0.4 kg a week.")
        XCTAssertEqual(FoodModel.learned(learned, goal: 2_387, mass: .kg, locale: us).goal?.hasSuffix("expect your weight to hold steady."), true)
        XCTAssertNil(FoodModel.learned(learned, goal: nil, mass: .lb, locale: us).goal)
    }
}
