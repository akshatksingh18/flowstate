import XCTest
@testable import FlowState

final class HowItWorksTests: XCTestCase {
    private let us = Locale(identifier: "en_US")

    private func text(_ how: HowItWorks) -> String {
        how.parts.map { (part: HowItWorks.Part) -> String in
            part.text + part.rows.map { " \($0.label) \($0.value)" }.joined()
        }.joined(separator: "\n")
    }

    func testRecoveryTextFollowsTheRules() {
        let how = HowItWorks.recovery(locale: us)
        let rows = how.parts.flatMap(\.rows)
        XCTAssertEqual(rows.map(\.label), Recovery.Input.allCases.map { RecoveryModel.name($0) })
        XCTAssertEqual(rows.first?.value, "35%")
        XCTAssertTrue(text(how).contains("Above 62 is High and below 38 is Low"))
        XCTAssertTrue(text(how).contains("after 14 nights"))
    }

    func testSleepPartsAddToAHundredAndNameTheRange() {
        let how = HowItWorks.sleep(range: 7...9, locale: us)
        XCTAssertEqual(how.parts.flatMap(\.rows).compactMap { Int($0.value) }.reduce(0, +), 100)
        XCTAssertTrue(text(how).contains("7–9 hours"))
    }

    func testTheWatchPartsAreExplained() throws {
        XCTAssertTrue(text(HowItWorks.recovery(locale: us)).contains("when 2 or more are outside"))
        XCTAssertTrue(text(HowItWorks.sleep(range: 7...9, locale: us)).contains("over 14 nights"))
        XCTAssertTrue(text(HowItWorks.workouts(units: Units())).contains("against WHO's 150 a week"))
        XCTAssertTrue(text(HowItWorks.workouts(units: Units())).contains("over 4 weeks, split at the top of zone 2"))
        XCTAssertTrue(text(HowItWorks.food(spread: .even, locale: us)).contains("against 0.4 g per kg"))
        XCTAssertTrue(text(HowItWorks.sleep(range: 7...9, locale: us)).contains("once 14 are in"))
        XCTAssertTrue(text(HowItWorks.fitness(locale: us)).contains("Under 1 bpm either way"))
        XCTAssertTrue(text(.strain).contains("the middle of the 60 days before"))
        XCTAssertTrue(text(HowItWorks.sleep(range: 7...9, locale: us)).contains("From 18:00, Today gives a time to be in bed"))
        XCTAssertTrue(text(HowItWorks.fitness(locale: us)).contains("7,783 US tests"))
        XCTAssertTrue(text(HowItWorks.sleep(range: 7...9, locale: us)).contains("a long night doesn't pay them back"))
        XCTAssertTrue(text(HowItWorks.sleep(range: 7...9, locale: us)).contains("when 2 or more vitals sat outside your range"))
        let workout = HowItWorks.workout(zones: ["1", "2", "3", "4", "5"], anchors: Strain.Anchors(restingHeartRate: 50, maximumHeartRate: 190, sex: .male), locale: us)
        XCTAssertTrue(text(try XCTUnwrap(workout)).contains("over each 60 seconds"))
    }

    func testFoodTextFollowsTheBankSpread() {
        XCTAssertTrue(text(HowItWorks.food(spread: .even)).contains("shared over the days left"))
        XCTAssertTrue(text(HowItWorks.food(spread: .whole)).contains("ready to use today"))
        XCTAssertTrue(text(HowItWorks.food(spread: .even)).contains("Your goal changes only when you tap Use."))
        XCTAssertTrue(text(HowItWorks.food(spread: .even)).contains("There is no daily target"))
    }

    func testEveryPageSaysSomething() {
        let pages = [HowItWorks.recovery(locale: us), .strain, .sleep(range: 7...9, locale: us), .food(spread: .even), .body(units: Units()),
                     .workouts(units: Units()), .trends, .cutCheck,
                     .waistToHeight(BodyModel.Ratio(value: "0.48", sub: "", trend: [], inputs: "Waist", say: "Under."))]
        XCTAssertEqual(Set(pages.map(\.title)).count, pages.count)
        for page in pages {
            XCTAssertFalse(page.parts.isEmpty, page.title)
            XCTAssertTrue(page.parts.allSatisfy { !$0.title.isEmpty && !$0.text.isEmpty }, page.title)
        }
    }
}
