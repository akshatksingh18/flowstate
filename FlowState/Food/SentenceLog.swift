import Foundation
import SwiftData

/// Logging a meal read from a sentence, and remembering what you call a food.
extension FoodLog {
    func words() throws -> [FoodWord] {
        try RecordStore<FoodWord>(context: context).all()
    }

    /// From now on `word` means `foodID`, replacing what it meant before.
    func remember(_ word: String, as foodID: UUID, now: Date = .now) throws {
        guard !word.isEmpty else { throw Failure.emptyName }
        let store = RecordStore<FoodWord>(context: context)
        let known = try store.all().first { $0.word == word }
        try store.save(FoodWord(id: known?.id ?? UUID(), word: word, foodID: foodID, createdAt: now))
    }

    /// Logs every food of the sentence at once, so one Undo takes them all back. A saved meal in it
    /// keeps its name over its foods.
    @discardableResult
    func log(_ reading: MealSentence.Reading, slot: MealSlot, on day: Day, now: Date = .now, draft: MealDraft? = nil) throws -> [FoodEntry] {
        guard reading.isReady else { throw Failure.emptyName }
        let known = Dictionary(uniqueKeysWithValues: try foods().map { ($0.id, $0) })
        var planned: [(food: Food, amount: Double, group: String)] = []
        for item in reading.items {
            switch item.found {
            case .food(let food, let amount, _):
                planned.append((food: food, amount: amount, group: ""))
            case .meal(let choice, let times):
                for part in choice.meal.items {
                    guard let food = known[part.foodID] else { throw Failure.unknownFood(part.foodID) }
                    planned.append((food: food, amount: part.amount * times, group: choice.meal.name))
                }
            case nil:
                break
            }
        }
        let entries = try planned.map { try makeEntry($0.food, amount: $0.amount, slot: slot, on: day, group: $0.group, now: now) }
        let store = RecordStore<FoodEntry>(context: context)
        if let draft {
            guard day == draft.day else { throw Failure.incorrectDraftDay }
            try store.saveTogether(entries, consuming: draft, now: now)
        } else {
            try store.saveTogether(entries, now: now)
        }
        return entries
    }
}
