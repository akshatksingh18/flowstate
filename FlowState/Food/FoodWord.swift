import Foundation

/// What you call a food: the word you typed, and the food you said it was.
struct FoodWord: StoredValue {
    static let kind = "foodWord"

    let id: UUID
    /// As `MealSentence.key` writes it.
    var word: String
    var foodID: UUID
    var createdAt: Date

    var date: Date { createdAt }
}
