import SwiftData
import XCTest
@testable import FlowState

/// A meal typed as one sentence: where foods end, their amounts, which food a word means, what stays
/// a question, and logging it.
final class MealSentenceTests: XCTestCase {
    private let oats = Food(name: "Rolled oats", nutrientsPerBase: Nutrients(energy: 379, protein: 13))
    private let yogurt = Food(name: "Greek yogurt 2%", brand: "Fage", nutrientsPerBase: Nutrients(energy: 73, protein: 10))
    private let banana = Food(name: "Banana", unit: .piece, nutrientsPerBase: Nutrients(energy: 105, protein: 1.3))
    private let eggs = Food(name: "Eggs", unit: .piece, nutrientsPerBase: Nutrients(energy: 72, protein: 6.3))
    private let bread = Food(name: "Wholemeal bread", nutrientsPerBase: Nutrients(energy: 247, protein: 13), servingAmount: 40, servingLabel: "1 slice")
    private let milk = Food(name: "Milk", unit: .milliliter, nutrientsPerBase: Nutrients(energy: 50, protein: 3.4))
    private let tomatoes = Food(name: "Chopped tomatoes", nutrientsPerBase: Nutrients(energy: 24))
    private let rice = Food(name: "Rice", nutrientsPerBase: Nutrients(energy: 130))

    private var foods: [Food] { [oats, yogurt, banana, eggs, bread, milk, tomatoes, rice] }

    private var meal: SavedMeal {
        SavedMeal(id: UUID(), name: "Salmon and rice", slot: .dinner, items: [.init(foodID: rice.id, amount: 200)], createdAt: .now)
    }

    private func choices(last: [UUID: Double] = [:], words: [FoodWord] = []) -> FoodPicker.Choices {
        FoodPicker.Choices(recent: [], foods: foods, meals: FoodPicker.meals([meal], foods: foods), lastAmounts: last, words: words)
    }

    private func read(_ text: String, last: [UUID: Double] = [:], words: [FoodWord] = [], always: Bool = false) -> MealSentence.Reading? {
        MealSentence.read(text, choices(last: last, words: words), always: always)
    }

    /// "80 Rolled oats", or "? toast".
    private func lines(_ text: String, last: [UUID: Double] = [:], words: [FoodWord] = [], always: Bool = false) -> [String] {
        (read(text, last: last, words: words, always: always)?.items ?? []).map { item in
            switch item.found {
            case .food(let food, let amount, _): "\(FoodForm.text(amount, locale: Locale(identifier: "en_US"))) \(food.name)"
            case .meal(let meal, let times): "\(FoodForm.text(times, locale: Locale(identifier: "en_US"))) × \(meal.meal.name)"
            case nil: "? \(item.name)"
            }
        }
    }

    // MARK: Search or meal

    func testOneNameIsASearch() {
        XCTAssertNil(read("oats"))
        XCTAssertNil(read("greek yogurt"))
        XCTAssertNil(read("yogurt 2%"))
        XCTAssertNil(read(""))
        XCTAssertNil(read("80"))
        XCTAssertNil(read("i had"))
    }

    func testACommaOrAnAmountMakesAMeal() {
        XCTAssertEqual(lines("oats, banana", last: [oats.id: 80]), ["80 Rolled oats", "1 Banana"])
        XCTAssertEqual(lines("80 g oats"), ["80 Rolled oats"])
        XCTAssertEqual(lines("oats,", last: [oats.id: 80]), ["80 Rolled oats"])
    }

    func testAndMakesAMealOnlyWhenEveryFoodIsKnown() {
        XCTAssertEqual(lines("eggs and milk").count, 2)
        XCTAssertNil(read("mac and cheese"))
        XCTAssertEqual(lines("mac and cheese", always: true), ["? mac", "? cheese"])
    }

    func testASavedMealNamedWithAndStaysWhole() {
        XCTAssertNil(read("salmon and rice"))
        XCTAssertEqual(lines("salmon and rice, 2 eggs"), ["1 × Salmon and rice", "2 Eggs"])
        XCTAssertEqual(read("salmon and rice, 2 eggs")?.items.first?.nutrients?.energy ?? 0, 260, accuracy: 0.001)
    }

    // MARK: Amounts

    func testAmountsBeforeAfterAndAttached() {
        XCTAssertEqual(lines("80g oats, milk 250 ml, 0.2 kg rice"), ["80 Rolled oats", "250 Milk", "200 Rice"])
        XCTAssertEqual(lines("1,5 bananas"), ["1.5 Banana"])
        XCTAssertEqual(lines("200 grams of rice"), ["200 Rice"])
        XCTAssertEqual(lines("rice 150 g oats 60 g"), ["150 Rice", "60 Rolled oats"])
        XCTAssertEqual(lines("2 eggs 80 g oats"), ["2 Eggs", "80 Rolled oats"])
        XCTAssertEqual(lines("rice 2 eggs", last: [rice.id: 180]), ["180 Rice", "2 Eggs"])
    }

    func testCountsInWordsAndFractions() {
        XCTAssertEqual(lines("two eggs and a banana"), ["2 Eggs", "1 Banana"])
        XCTAssertEqual(lines("half a banana"), ["0.5 Banana"])
        XCTAssertEqual(lines("½ banana"), ["0.5 Banana"])
        XCTAssertEqual(lines("1/2 banana"), ["0.5 Banana"])
        XCTAssertEqual(lines("1 ½ bananas, 1½ bananas, one and a half bananas"), ["1.5 Banana", "1.5 Banana", "1.5 Banana"])
        XCTAssertEqual(lines("a couple of eggs, 2 dozen eggs, 3x eggs, 3 x eggs"), ["2 Eggs", "24 Eggs", "3 Eggs", "3 Eggs"])
    }

    func testACountOfAWeighedFoodIsServings() {
        XCTAssertEqual(lines("2 slices of bread"), ["80 Wholemeal bread"])
        XCTAssertEqual(lines("2 wholemeal bread"), ["80 Wholemeal bread"])
        XCTAssertEqual(lines("2 bowls oats", last: [oats.id: 60]), ["120 Rolled oats"])
    }

    func testALargeBareNumberIsGrams() {
        XCTAssertEqual(lines("rice 150, 60 oats"), ["150 Rice", "60 Rolled oats"])
    }

    func testAWeightOfACountedFoodKeepsTheUsualCount() throws {
        let item = try XCTUnwrap(read("120 g banana")?.items.first)
        XCTAssertEqual(item.found, .food(banana, amount: 1, note: .counted))
    }

    func testNoAmountIsLastTimesElseAServing() throws {
        let items = try XCTUnwrap(read("oats, bread", last: [oats.id: 80])?.items)
        XCTAssertEqual(items.map(\.found), [.food(oats, amount: 80, note: .lastTime), .food(bread, amount: 40, note: .serving)])
    }

    // MARK: Words

    func testPluralsAccentsBrandsAndFillerWords() {
        XCTAssertEqual(lines("1 egg, 200 g tomato, fage"), ["1 Eggs", "200 Chopped tomatoes", "100 Greek yogurt 2%"])
        XCTAssertEqual(lines("I had my usual oats, some milk", last: [oats.id: 80, milk.id: 250]), ["80 Rolled oats", "250 Milk"])
        XCTAssertEqual(lines("I had a banana"), ["1 Banana"])
        XCTAssertEqual(lines("YOGÚRT, banana."), ["100 Greek yogurt 2%", "1 Banana"])
    }

    func testTheShortestNameWins() {
        let brown = Food(name: "Brown rice, cooked", nutrientsPerBase: Nutrients(energy: 120))
        let choices = FoodPicker.Choices(recent: [], foods: [brown, rice], meals: [], lastAmounts: [:])
        XCTAssertEqual(MealSentence.read("100 g rice", choices)?.items.first?.found, .food(rice, amount: 100, note: nil))
    }

    func testAnUnknownWordIsAQuestion() throws {
        let reading = try XCTUnwrap(read("2 eggs, toast, 3 slices"))
        XCTAssertFalse(reading.isReady)
        XCTAssertEqual(reading.question?.name, "toast")
        XCTAssertEqual(lines("2 eggs, toast, 3 slices"), ["2 Eggs", "? toast", "? slices"])
    }

    func testAFoodComesBeforeAMealWithMoreInIt() {
        XCTAssertEqual(lines("rice, 2 eggs", last: [rice.id: 180]), ["180 Rice", "2 Eggs"])
        let basmati = Food(name: "Basmati rice, cooked", nutrientsPerBase: Nutrients(energy: 130))
        let only = FoodPicker.Choices(recent: [], foods: [basmati], meals: FoodPicker.meals([meal], foods: [basmati, rice]), lastAmounts: [:])
        XCTAssertEqual(MealSentence.read("100 g rice", only)?.items.first?.found, .food(basmati, amount: 100, note: nil))
        // A meal is found by part of its name when no food is.
        XCTAssertEqual(lines("salmon, 2 eggs"), ["1 × Salmon and rice", "2 Eggs"])
    }

    func testAFoodLoggedLatelyComesBeforeAShorterName() {
        let cakes = Food(name: "Rice cakes", nutrientsPerBase: Nutrients(energy: 380))
        let basmati = Food(name: "Basmati rice, cooked", nutrientsPerBase: Nutrients(energy: 130))
        let choices = FoodPicker.Choices(recent: [], foods: [cakes, basmati], meals: [], lastAmounts: [basmati.id: 150])
        XCTAssertEqual(MealSentence.read("100 g rice", choices)?.items.first?.found, .food(basmati, amount: 100, note: nil))
        XCTAssertEqual(MealSentence.read("100 g rice cakes", choices)?.items.first?.found, .food(cakes, amount: 100, note: nil))
    }

    func testOptionsShareAWord() throws {
        let choices = FoodPicker.Choices(recent: [.init(food: eggs, amount: 2)], foods: foods, meals: [], lastAmounts: [:])
        let item = try XCTUnwrap(MealSentence.read("2 rice cakes", choices)?.items.first)
        XCTAssertNil(item.found)
        XCTAssertEqual(item.options.map(\.name), ["Rice"])
    }

    func testARememberedWordIsItsFood() throws {
        let words = [FoodWord(id: UUID(), word: "toast", foodID: bread.id, createdAt: .now)]
        let reading = try XCTUnwrap(read("2 slices of toast, eggs", words: words))
        XCTAssertEqual(reading.items.first?.found, .food(bread, amount: 80, note: nil))
        XCTAssertEqual(reading.items.map(\.isRenamed), [true, false])
        XCTAssertEqual(lines("toast", words: words, always: true), ["40 Wholemeal bread"])
        let deleted = [FoodWord(id: UUID(), word: "toast", foodID: UUID(), createdAt: .now)]
        XCTAssertEqual(lines("toast, eggs", words: deleted), ["? toast", "1 Eggs"])
    }

    func testAnswersChangeAnAmountAndLeaveOut() throws {
        let first = try XCTUnwrap(read("oats, toast, eggs"))
        let answers = [first.items[0].id: MealSentence.Answer(amount: 55), first.items[1].id: MealSentence.Answer(leftOut: true)]
        let reading = try XCTUnwrap(MealSentence.read("oats, toast, eggs", choices(), answers: answers))
        XCTAssertEqual(reading.items.map(\.found), [.food(oats, amount: 55, note: nil), .food(eggs, amount: 1, note: .serving)])
        XCTAssertTrue(reading.isReady)
    }

    func testTheMealNamedAtTheEnd() {
        XCTAssertEqual(read("two eggs for breakfast")?.slot, .breakfast)
        XCTAssertEqual(lines("two eggs for breakfast."), ["2 Eggs"])
        XCTAssertEqual(read("a banana for a snack")?.slot, .snack)
        XCTAssertNil(read("2 eggs")?.slot)
    }

    func testTotal() throws {
        XCTAssertEqual(try XCTUnwrap(read("2 eggs, 1 banana")).total.energy ?? 0, 249, accuracy: 0.001)
    }

    // MARK: Logging

    @MainActor
    func testLoggingAndRemembering() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let log = FoodLog(context: container.mainContext)
        for food in foods { try log.save(food) }
        try log.save(meal)
        let day = Day(.now)
        XCTAssertTrue(data.remember("toast", as: oats))
        XCTAssertTrue(data.remember("toast", as: bread))
        XCTAssertEqual(try log.words().map(\.foodID), [bread.id])

        let choices = data.foodChoices(on: day, slot: .dinner)
        let reading = try XCTUnwrap(MealSentence.read("2 slices of toast, 2 salmon and rice", choices))
        let made = try XCTUnwrap(data.log(reading, slot: .dinner, on: day))
        XCTAssertEqual(made.map(\.name), ["Wholemeal bread", "Rice"])
        XCTAssertEqual(made.map(\.amount), [80, 400])
        XCTAssertEqual(made.map(\.group), ["", "Salmon and rice"])
        XCTAssertEqual(Set(made.map(\.loggedAt)).count, 1)
        XCTAssertEqual(made.map(\.slot), [.dinner, .dinner])

        let named = try XCTUnwrap(MealSentence.read("2 eggs for breakfast", choices))
        XCTAssertEqual(data.log(named, slot: .dinner, on: day)?.first?.slot, .breakfast)
        let open = try XCTUnwrap(MealSentence.read("2 eggs, mystery", choices))
        XCTAssertNil(data.log(open, slot: .dinner, on: day))
        XCTAssertNotNil(data.error)
    }

    // MARK: Words

    func testTheRowsSayHowAnAmountWasSettled() throws {
        let known = FoodWord(id: UUID(), word: "toast", foodID: bread.id, createdAt: .now)
        let reading = try XCTUnwrap(read("2 eggs, oats, toast, salmon and rice, kefir", last: [oats.id: 80], words: [known]))
        XCTAssertEqual(reading.items.map { MealSentenceModel.title($0) }, ["Eggs", "Rolled oats", "Wholemeal bread", "Salmon and rice", "“kefir”"])
        XCTAssertEqual(reading.items.map { MealSentenceModel.sub($0) },
                       ["2 pieces", "80 g · same as last time", "40 g · one serving · you typed “toast”", "Saved meal", "Which food is this?"])
        XCTAssertEqual(MealSentenceModel.draftName(reading.items[4]), "Kefir")
        XCTAssertEqual(MealSentenceModel.logTitle(reading), "Log 5 foods")
        let one = try XCTUnwrap(read("2 eggs for breakfast"))
        XCTAssertEqual(MealSentenceModel.logTitle(one), "Log 1 food to breakfast")
    }

    func testWhatIsLeftAfterTheMeal() {
        XCTAssertEqual(MealSentenceModel.after(Nutrients(energy: 400, protein: 32), left: 900, units: Units()), "32 g protein · 500 kcal left after")
        XCTAssertEqual(MealSentenceModel.after(Nutrients(energy: 400), left: 300, units: Units()), "100 kcal over after")
        XCTAssertNil(MealSentenceModel.after(Nutrients(), left: nil, units: Units()))
    }
}
