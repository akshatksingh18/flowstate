import XCTest
@testable import FlowState

/// The icon's long press and what Siri says.
final class ShortcutTests: XCTestCase {
    private let oats = Food(name: "Oats", nutrientsPerBase: Nutrients(energy: 400, protein: 17))

    func testLaunchActionsRoundTrip() {
        let all: [LaunchAction] = [.usualMeal(.breakfast), .usualMeal(.dinner), .weight, .session, .scan]
        XCTAssertEqual(all.map { LaunchAction(type: $0.type) }, all)
        XCTAssertNil(LaunchAction(type: "other"))
        XCTAssertEqual(all.map(\.tab), [.today, .today, .body, .train, .food])
    }

    func testItemsNameTheMealAndTheSession() {
        let split = LiftSplit(name: "Push", exercises: [], createdAt: .now, position: 0)
        let usual = UsualMeal(slot: .breakfast, items: [.init(food: oats, amount: 100)])
        let items = QuickAction.items(usual: usual, lastWeight: "78.4 kg",
                                      lifts: ScreenData.Lifts(active: nil, finished: [], splits: [split]))
        XCTAssertEqual(items.map(\.title), ["Log usual breakfast", "Log weight", "Start Push", "Scan food"])
        XCTAssertEqual(items.map(\.sub), ["400 kcal", "Last 78.4 kg", "About \(LiftPlan.minutes(split)) min", nil])
    }

    func testItemsLeaveOutWhatThereIsNothingFor() {
        XCTAssertEqual(QuickAction.items(usual: nil, lastWeight: nil, lifts: .empty).map(\.title), ["Log weight", "Scan food"])
        let running = LiftWorkout(startedAt: .now, endedAt: nil, exercises: [], splitID: nil, splitName: "Pull")
        let items = QuickAction.items(usual: nil, lastWeight: nil, lifts: ScreenData.Lifts(active: running, finished: [], splits: []))
        XCTAssertEqual(items.map(\.title), ["Log weight", "Continue Pull", "Scan food"])
    }

    func testLeftAfterTheMeal() {
        XCTAssertEqual(ShortcutWords.leftAfter(Nutrients(energy: 731, protein: 26), left: (2_300, 150)),
                       "\(Units().energyText(1_569)) kcal and 124 g protein left after it")
        XCTAssertNil(ShortcutWords.leftAfter(Nutrients(energy: 731), left: (nil, nil)))
    }

    func testTodayIsOneSpokenLine() {
        XCTAssertEqual(ShortcutWords.today(TodaySentence(title: "You're recovered", detail: "Pull day is next.")),
                       "You're recovered. Pull day is next.")
        XCTAssertEqual(ShortcutWords.today(TodaySentence(title: "Good morning.", detail: nil)), "Good morning.")
    }
}
