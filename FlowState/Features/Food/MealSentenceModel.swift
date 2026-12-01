import Foundation

/// What a typed sentence's rows and button say. Pure.
enum MealSentenceModel {
    /// What was understood as the food's name: the saved meal's or the food's own.
    static func title(_ item: MealSentence.Item) -> String {
        switch item.found {
        case .food(let food, _, _): food.name
        case .meal(let meal, _): meal.meal.name
        case nil: "“\(item.name)”"
        }
    }

    /// "80 g · same as last time · you typed “toast”".
    static func sub(_ item: MealSentence.Item) -> String {
        switch item.found {
        case .food(let food, let amount, let note):
            var parts = [FoodModel.amount(amount, food.unit)]
            switch note {
            case .lastTime: parts.append("same as last time")
            case .serving: parts.append(food.servingAmount == nil ? "no amount given" : "one serving")
            case .counted: parts.append(food.unit == .portion ? "counted in portions" : "counted in pieces")
            case nil: break
            }
            if item.isRenamed { parts.append("you typed “\(item.name)”") }
            return parts.joined(separator: " · ")
        case .meal(_, let times):
            return times == 1 ? "Saved meal" : "Saved meal × \(Format.number(times, digits: times.rounded() == times ? 0 : 1))"
        case nil:
            return "Which food is this?"
        }
    }

    /// "Log 3 foods", "Log 1 food to breakfast".
    static func logTitle(_ reading: MealSentence.Reading) -> String {
        let count = reading.items.count
        let foods = "Log \(count) \(count == 1 ? "food" : "foods")"
        return reading.slot.map { "\(foods) to \($0.title.lowercased())" } ?? foods
    }

    /// "32 g protein · 837 kcal left after"; nil when neither is known.
    static func after(_ total: Nutrients, left: Double?, units: Units) -> String? {
        var parts: [String] = []
        if let protein = total.protein { parts.append("\(Format.number(protein)) g protein") }
        if let left {
            let after = left - (total.energy ?? 0)
            parts.append(after >= 0 ? "\(units.energyText(after)) \(units.energyName) left after"
                : "\(units.energyText(-after)) \(units.energyName) over after")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// A new food's name from the typed word.
    static func draftName(_ item: MealSentence.Item) -> String { item.name.capitalizedFirst }
}
