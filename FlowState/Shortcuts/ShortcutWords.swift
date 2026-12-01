import Foundation

/// What Siri, its cards and the Settings panel say. Pure.
enum ShortcutWords {
    struct Shortcut: Equatable {
        let title: String
        let phrase: String
    }

    static let all: [Shortcut] = [
        Shortcut(title: "Log my usual meal", phrase: "“Log my usual meal in FlowState”"),
        Shortcut(title: "Log my weight", phrase: "“Log my weight in FlowState”"),
        Shortcut(title: "How am I today", phrase: "“How am I today in FlowState”"),
        Shortcut(title: "Start my session", phrase: "“Start my session in FlowState”")
    ]

    static let noUsualMeal = "There's no usual meal to log right now. It shows up once you've eaten the same foods at a meal on \(UsualMeal.days) days."

    /// "1,569 kcal and 124 g protein left after it"; nil without a goal.
    static func leftAfter(_ meal: Nutrients, left: (kcal: Double?, protein: Double?), units: Units = Units()) -> String? {
        FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: meal, isToday: true, units: units)
            .map { $0.hasSuffix(" left today") ? "\($0.dropLast(" today".count)) after it" : $0 }
    }

    /// Today's sentence as one spoken line.
    static func today(_ sentence: TodaySentence) -> String {
        [sentence.title, sentence.detail].compactMap { $0 }
            .map { $0.hasSuffix(".") ? $0 : "\($0)." }
            .joined(separator: " ")
    }
}
