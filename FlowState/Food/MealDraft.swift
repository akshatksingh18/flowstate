import Foundation

/// A work in progress. Only confirmed FoodEntry records participate in totals and Health writes.
struct MealDraft: StoredValue {
    static let kind = "mealDraft"
    let id: UUID
    let date: Date
    let day: Day
    let slot: MealSlot
    let text: String
    var answers: [String: MealSentence.Answer]

    init(id: UUID = UUID(), day: Day, slot: MealSlot, text: String, reading: MealSentence.Reading,
         answers: [String: MealSentence.Answer], now: Date = .now) {
        self.id = id
        date = now
        self.day = day
        self.slot = reading.slot ?? slot
        self.text = text
        self.answers = answers
        for item in reading.items {
            switch item.found {
            case .food(let food, let amount, _):
                self.answers[item.id] = .init(foodID: food.id, amount: amount)
            case .meal(let meal, let times):
                self.answers[item.id] = .init(mealID: meal.meal.id, amount: times)
            case nil: break
            }
        }
    }
}
