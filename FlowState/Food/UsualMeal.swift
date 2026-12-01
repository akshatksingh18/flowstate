import Foundation

/// The foods you keep eating together at one meal, to log with one tap. Pure.
struct UsualMeal: Equatable {
    struct Item: Equatable {
        let food: Food
        let amount: Double
    }

    let slot: MealSlot
    /// The food eaten most often first.
    let items: [Item]

    /// The days, of the `FoodPicker.recentDays` before today, the foods need to have been eaten together.
    static let days = 3

    var nutrients: Nutrients { NutrientTotals(items.map { $0.food.nutrients(amount: $0.amount) }).total }
    /// "Usual breakfast".
    var title: String { "Usual \(slot.title.lowercased())" }
    /// "Rolled oats, Greek yogurt".
    var names: String { items.map(\.food.name).joined(separator: ", ") }

    /// The meal for the time of day; nil once that meal has food, outside breakfast, lunch and dinner,
    /// and without a habit.
    static func current(_ entries: [FoodEntry], foods: [Food], now: Date, calendar: Calendar = .current) -> UsualMeal? {
        let slot = FoodPicker.slot(at: now, calendar: calendar)
        return slot == .snack ? nil : unlogged(slot, entries, foods: foods, now: now, calendar: calendar)
    }

    /// The usual meal coming up within a day: this one, or the next that isn't logged yet.
    static func next(_ entries: [FoodEntry], foods: [Food], now: Date, calendar: Calendar = .current) -> UsualMeal? {
        for hours in 0..<24 {
            let later = now.addingTimeInterval(Double(hours) * 3_600)
            if let meal = current(entries, foods: foods, now: later, calendar: calendar) { return meal }
        }
        return nil
    }

    /// The usual meal of `slot`, while today's isn't logged yet.
    static func unlogged(_ slot: MealSlot, _ entries: [FoodEntry], foods: [Food], now: Date, calendar: Calendar = .current) -> UsualMeal? {
        let today = Day(now, calendar: calendar)
        guard !entries.contains(where: { $0.day == today && $0.slot == slot }) else { return nil }
        return make(entries, foods: foods, slot: slot, today: today, calendar: calendar)
    }

    /// The food eaten at `slot` on most days, with every other food eaten beside it on `days` days or
    /// more, each at its middle amount. Foods no longer in My foods, or measured another way now, are left out.
    static func make(_ entries: [FoodEntry], foods: [Food], slot: MealSlot, today: Day, calendar: Calendar = .current) -> UsualMeal? {
        let first = today.adding(days: -FoodPicker.recentDays, calendar: calendar)
        let byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var amounts: [UUID: [Day: Double]] = [:]
        for entry in entries where entry.slot == slot && entry.day >= first && entry.day < today {
            guard let id = entry.foodID, byID[id]?.unit == entry.unit else { continue }
            amounts[id, default: [:]][entry.day, default: 0] += entry.amount
        }
        var ranked: [(food: Food, days: [Day: Double])] = []
        for (id, days) in amounts {
            if let food = byID[id] { ranked.append((food: food, days: days)) }
        }
        ranked.sort { a, b in
            a.days.count == b.days.count ? a.food.name < b.food.name : a.days.count > b.days.count
        }
        guard var together = ranked.first.map({ Set($0.days.keys) }), together.count >= days else { return nil }
        var items: [Item] = []
        for (food, own) in ranked {
            let shared = together.intersection(own.keys)
            guard shared.count >= days else { continue }
            together = shared
            items.append(Item(food: food, amount: middle(Array(own.values))))
        }
        return UsualMeal(slot: slot, items: items)
    }

    /// The middle amount, so one big plate doesn't move it; the lower of the two for an even count.
    private static func middle(_ amounts: [Double]) -> Double {
        amounts.sorted()[(amounts.count - 1) / 2]
    }
}
