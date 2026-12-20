import Foundation

/// What Siri, its cards and the Settings panel say. Pure.
enum ShortcutWords {
    struct Shortcut: Equatable {
        let title: String
        let phrase: String
        var routineLog = false
    }

    static let all: [Shortcut] = [
        Shortcut(title: "Take a moment", phrase: "“Take a moment in FlowState”"),
        Shortcut(title: "Log my usual meal", phrase: "“Log my usual meal in FlowState”", routineLog: true),
        Shortcut(title: "Log food", phrase: "“Log food in FlowState”", routineLog: true),
        Shortcut(title: "Log my weight", phrase: "“Log my weight in FlowState”", routineLog: true),
        Shortcut(title: "How am I today", phrase: "“How am I today in FlowState”"),
        Shortcut(title: "Start my session", phrase: "“Start my session in FlowState”"),
        Shortcut(title: "Tag last night", phrase: "“Tag last night Alcohol in FlowState”")
    ]

    static let noUsualMeal = "There's no usual meal to log right now. It shows up once you've eaten the same foods at a meal on \(UsualMeal.days) days."

    /// "Log breakfast?", "Log a snack?".
    static func logTitle(_ slot: MealSlot) -> String {
        slot == .snack ? "Log a snack?" : "Log \(slot.title.lowercased())?"
    }

    static func unknownFood(_ name: String) -> String {
        "I don't know “\(name)” yet."
    }

    /// A sentence's foods for its card: name, amount, calories.
    static func lines(_ reading: MealSentence.Reading, units: Units = Units()) -> [MealCard.Line] {
        reading.items.map { item in
            MealCard.Line(name: MealSentenceModel.title(item), amount: MealSentenceModel.sub(item),
                          energy: item.nutrients?.energy.map { "\(units.energyText($0)) \(units.energyName)" } ?? "—")
        }
    }

    /// "1,569 kcal and 124 g protein left after it"; nil without a goal.
    static func leftAfter(_ meal: Nutrients, left: (kcal: Double?, protein: Double?), units: Units = Units()) -> String? {
        FoodModel.leftLine(kcal: left.kcal, protein: left.protein, added: meal, isToday: true, units: units)
            .map { $0.hasSuffix(" left today") ? "\($0.dropLast(" today".count)) after it" : $0 }
    }

    /// "Alcohol, 2 drinks, tagged for last night."; "Alcohol is now 3 drinks for last night.";
    /// "Travel was already tagged for last night."
    static func tagged(_ name: String, drinks: Int?, _ change: NightTags.Change) -> String {
        let count = drinks.map { $0 == 1 ? "1 drink" : "\($0) drinks" }
        switch change {
        case .tagged: return count.map { "\(name), \($0), tagged for last night." } ?? "\(name) tagged for last night."
        case .drinks: return "\(name) is now \(count ?? "changed") for last night."
        case .already: return "\(name) was already tagged for last night."
        }
    }

    /// Today's sentence as one spoken line.
    static func today(_ sentence: TodaySentence) -> String {
        [sentence.title, sentence.detail].compactMap { $0 }
            .map { $0.hasSuffix(".") ? $0 : "\($0)." }
            .joined(separator: " ")
    }
}
