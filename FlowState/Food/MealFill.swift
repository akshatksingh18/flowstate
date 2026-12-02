import Foundation

/// Your changes to a meal's fill-in list: foods added by hand and foods taken off it.
struct MealList: StoredValue {
    static let kind = "mealList"

    let id: UUID
    var slot: MealSlot
    var added: [UUID]
    var removed: [UUID]
    var createdAt: Date

    var date: Date { createdAt }

    init(id: UUID = UUID(), slot: MealSlot, added: [UUID] = [], removed: [UUID] = [], createdAt: Date = .now) {
        self.id = id
        self.slot = slot
        self.added = added
        self.removed = removed
        self.createdAt = createdAt
    }

    /// Puts `food` on the list, or back on it.
    mutating func add(_ food: UUID) {
        removed.removeAll { $0 == food }
        if !added.contains(food) { added.append(food) }
    }

    /// Takes `food` off the list.
    mutating func remove(_ food: UUID) {
        added.removeAll { $0 == food }
        if !removed.contains(food) { removed.append(food) }
    }
}

/// A meal to fill in: the foods you have at it lately, each with an amount box. Type what you had,
/// leave the rest empty, and log them all at once. Pure.
struct MealFill: Equatable {
    struct Row: Equatable, Identifiable {
        let food: Food
        /// The amount the last time this meal was logged; nil when it wasn't in it.
        let last: Double?
        var id: UUID { food.id }
    }

    let slot: MealSlot
    /// The food eaten at the meal on most days first, then foods added by hand.
    let rows: [Row]

    /// Days, of the recent ones, a food needs at the meal to join the list by itself.
    static let minimumDays = 2
    static let maxRows = 12

    /// Some row has last time's amount.
    var canRepeat: Bool { rows.contains { $0.last != nil } }

    /// The list for `slot` from the `FoodPicker.recentDays` before `today`, with your changes.
    static func make(_ entries: [FoodEntry], foods: [Food], slot: MealSlot, today: Day, list: MealList?,
                     calendar: Calendar = .current) -> MealFill {
        let first = today.adding(days: -FoodPicker.recentDays, calendar: calendar)
        let byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let removed = Set(list?.removed ?? [])
        let meal = entries.filter { $0.slot == slot && $0.day >= first && $0.day < today }
        var days: [UUID: Set<Day>] = [:]
        for entry in meal {
            guard let id = entry.foodID, byID[id]?.unit == entry.unit else { continue }
            days[id, default: []].insert(entry.day)
        }
        let lastDay = meal.map(\.day).max()
        var last: [UUID: Double] = [:]
        for entry in meal where entry.day == lastDay {
            guard let id = entry.foodID, byID[id]?.unit == entry.unit else { continue }
            last[id, default: 0] += entry.amount
        }
        var counted: [(food: Food, days: Int)] = []
        for (id, eaten) in days where eaten.count >= minimumDays && !removed.contains(id) {
            if let food = byID[id] { counted.append((food: food, days: eaten.count)) }
        }
        counted.sort { a, b in a.days == b.days ? a.food.name < b.food.name : a.days > b.days }
        var chosen: [Food] = counted.map(\.food)
        for id in list?.added ?? [] where !removed.contains(id) && !chosen.contains(where: { $0.id == id }) {
            if let food = byID[id] { chosen.append(food) }
        }
        let rows = chosen.prefix(maxRows).map { Row(food: $0, last: last[$0.id]) }
        return MealFill(slot: slot, rows: Array(rows))
    }

    /// The foods with an amount over zero, in the list's order.
    func items(_ amounts: [UUID: Double]) -> [(food: Food, amount: Double)] {
        rows.compactMap { row in
            guard let amount = amounts[row.id], amount > 0, amount.isFinite else { return nil }
            return (food: row.food, amount: amount)
        }
    }

    /// What the typed amounts add up to.
    func total(_ amounts: [UUID: Double]) -> Nutrients {
        NutrientTotals(items(amounts).map { $0.food.nutrients(amount: $0.amount) }).total
    }

    /// Last time's amounts, for Same as last time.
    var lastAmounts: [UUID: Double] {
        Dictionary(rows.compactMap { row in row.last.map { (row.id, $0) } }, uniquingKeysWith: { first, _ in first })
    }
}
