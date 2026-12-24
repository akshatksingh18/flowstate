import Foundation
import SwiftData

/// The food diary's operations: My foods, saved meals, goals and logged entries. Every change
/// to an entry bumps its revision, so `HealthWriteBack` rewrites it in Apple Health.
@MainActor
struct FoodLog {
    enum Failure: Error, Equatable {
        case emptyName
        case invalidAmount
        case unknownFood(UUID)
        case noGoal
        case incorrectDraftDay
    }

    let context: ModelContext
    var calendar: Calendar = .current

    private var foodsStore: RecordStore<Food> { RecordStore(context: context) }
    private var entriesStore: RecordStore<FoodEntry> { RecordStore(context: context) }
    private var mealsStore: RecordStore<SavedMeal> { RecordStore(context: context) }
    private var goalsStore: RecordStore<NutritionGoal> { RecordStore(context: context) }

    // MARK: My foods

    func foods() throws -> [Food] {
        try foodsStore.all().sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func food(barcode: String) throws -> Food? {
        try foodsStore.all().first { $0.barcode == barcode }
    }

    func save(_ food: Food) throws {
        var food = food
        food.name = food.name.trimmingCharacters(in: .whitespacesAndNewlines)
        food.category = food.category.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !food.name.isEmpty else { throw Failure.emptyName }
        try foodsStore.save(food)
    }

    /// Removes the food from My foods, with its recipe when it is a dish; diary entries keep their
    /// copied name and nutrients.
    func deleteFood(_ id: UUID) throws {
        let recipes = RecordStore<Recipe>(context: context)
        for recipe in try recipes.all() where recipe.foodID == id { try recipes.delete(recipe.id) }
        try foodsStore.delete(id)
    }

    // MARK: Diary

    /// The day's entries by their own `day`, so a time-zone change never moves one.
    func entries(on day: Day) throws -> [FoodEntry] {
        let window = DateInterval(start: day.adding(days: -1, calendar: calendar).start(calendar: calendar),
                                  end: day.adding(days: 2, calendar: calendar).start(calendar: calendar))
        return try entriesStore.values(in: window).filter { $0.day == day }
    }

    /// Entries eaten in the `days` days ending on `day`, for the recent foods.
    func entries(endingOn day: Day, days: Int) throws -> [FoodEntry] {
        try entriesStore.values(in: DateInterval(start: day.adding(days: 1 - days, calendar: calendar).start(calendar: calendar),
                                                 end: day.adding(days: 1, calendar: calendar).start(calendar: calendar)))
    }

    /// Every day with at least one entry, for the food streak.
    func loggedDays() throws -> Set<Day> {
        Set(try entriesStore.all().map(\.day))
    }

    func totals(on day: Day) throws -> NutrientTotals {
        NutrientTotals(try entries(on: day).map(\.nutrients))
    }

    /// Logs a portion. A USDA food picked from the search joins My foods here, so only looking at
    /// one leaves nothing behind.
    @discardableResult
    func log(_ food: Food, amount: Double, measure: FoodMeasure? = nil, slot: MealSlot, on day: Day, group: String = "",
             now: Date = .now) throws -> FoodEntry {
        let entry = try makeEntry(food, amount: amount, measure: measure, slot: slot, on: day, group: group, now: now)
        if food.source == .usda, try !foodsStore.all().contains(where: { $0.id == food.id }) { try save(food) }
        try entriesStore.save(entry)
        return entry
    }

    func makeEntry(_ food: Food, amount: Double, measure: FoodMeasure? = nil,
                   slot: MealSlot, on day: Day, group: String, now: Date) throws -> FoodEntry {
        guard amount.isFinite, amount > 0 else { throw Failure.invalidAmount }
        return FoodEntry(
            id: UUID(), day: day, slot: slot, group: group, foodID: food.id, name: food.name,
            amount: amount, unit: food.unit, nutrients: food.nutrients(amount: amount),
            eatenAt: eatenAt(day, now: now), loggedAt: now, revision: 1, healthRevision: nil, measure: measure
        )
    }

    /// Logs calories, and any macros typed, as one portion of no saved food, so a restaurant meal
    /// or a label read once needs no food made first. A blank name reads "Quick add".
    @discardableResult
    func quickAdd(_ nutrients: Nutrients, name: String = "", slot: MealSlot, on day: Day, now: Date = .now) throws -> FoodEntry {
        guard let energy = nutrients.energy, energy.isFinite, energy > 0 else { throw Failure.invalidAmount }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = FoodEntry(
            id: UUID(), day: day, slot: slot, group: "", foodID: nil, name: trimmed.isEmpty ? Self.quickAddName : trimmed,
            amount: 1, unit: .portion, nutrients: nutrients,
            eatenAt: eatenAt(day, now: now), loggedAt: now, revision: 1, healthRevision: nil
        )
        try entriesStore.save(entry)
        return entry
    }

    static let quickAddName = "Quick add"

    /// Logs every item of a saved meal under one group named after it.
    @discardableResult
    func log(_ meal: SavedMeal, slot: MealSlot? = nil, on day: Day, now: Date = .now) throws -> [FoodEntry] {
        let entries = try preview(meal, slot: slot, on: day, now: now)
        try entriesStore.saveTogether(entries, now: now)
        return entries
    }

    func preview(_ meal: SavedMeal, slot: MealSlot? = nil, on day: Day, now: Date = .now) throws -> [FoodEntry] {
        let foods = Dictionary(uniqueKeysWithValues: try foodsStore.all().map { ($0.id, $0) })
        let resolved = try meal.items.map { item in
            guard let food = foods[item.foodID] else { throw Failure.unknownFood(item.foodID) }
            return (food, item.amount)
        }
        return try resolved.map { food, amount in
            try makeEntry(food, amount: amount, slot: slot ?? meal.slot, on: day, group: meal.name, now: now)
        }
    }

    /// Logs the same foods again, at the same amounts, into a meal of `day`. The copied nutrients are
    /// the ones logged before, so a food changed or deleted since copies as it was eaten.
    @discardableResult
    func copy(_ entries: [FoodEntry], to slot: MealSlot, on day: Day, now: Date = .now) throws -> [FoodEntry] {
        try repeatEntries(entries, slot: slot, on: day, now: now)
    }

    func repeatEntries(_ entries: [FoodEntry], slot: MealSlot?, on day: Day, now: Date = .now) throws -> [FoodEntry] {
        let made = try entries.map { old -> FoodEntry in
            guard old.amount.isFinite, old.amount > 0 else { throw Failure.invalidAmount }
            return FoodEntry(
                id: UUID(), day: day, slot: slot ?? old.slot, group: old.group, foodID: old.foodID, name: old.name,
                amount: old.amount, unit: old.unit, nutrients: old.nutrients,
                eatenAt: eatenAt(day, now: now), loggedAt: now, revision: 1, healthRevision: nil, measure: old.measure
            )
        }
        try entriesStore.saveTogether(made, now: now)
        return made
    }

    /// Saves an edited entry, keeping its day and time consistent, and marks it for Health.
    func update(_ entry: FoodEntry) throws {
        guard entry.amount.isFinite, entry.amount > 0 else { throw Failure.invalidAmount }
        var entry = entry
        if !interval(entry.day).contains(entry.eatenAt) {
            entry.eatenAt = eatenAt(entry.day, now: entry.eatenAt)
        }
        entry.revision += 1
        try entriesStore.save(entry)
    }

    /// Changes the amount and scales the copied nutrients with it.
    func update(_ entry: FoodEntry, amount: Double) throws {
        guard amount.isFinite, amount > 0, entry.amount > 0 else { throw Failure.invalidAmount }
        var entry = entry
        entry.nutrients = entry.nutrients.scaled(by: amount / entry.amount)
        entry.amount = amount
        try update(entry)
    }

    func delete(_ entry: FoodEntry) throws {
        try entriesStore.deleteRemovingFromHealth(entry.id)
    }

    // MARK: Saved meals

    func meals() throws -> [SavedMeal] {
        try mealsStore.all().sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func save(_ meal: SavedMeal) throws {
        var meal = meal
        meal.name = meal.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !meal.name.isEmpty else { throw Failure.emptyName }
        guard meal.items.allSatisfy({ $0.amount.isFinite && $0.amount > 0 }) else { throw Failure.invalidAmount }
        try mealsStore.save(meal)
    }

    func deleteMeal(_ id: UUID) throws {
        try mealsStore.delete(id)
    }

    // MARK: Goals

    /// The goal in force on `day`: the latest one effective on or before it.
    func goal(on day: Day) throws -> NutritionGoal? {
        let latest = try goalsStore.all().filter { $0.effectiveFrom <= day }.max { $0.effectiveFrom < $1.effectiveFrom }
        // One saved with every target blank ends the goal before it.
        return latest?.targets == Nutrients() ? nil : latest
    }

    /// Sets targets from `day` onward, replacing a goal that started the same day.
    func setGoal(_ targets: Nutrients, from day: Day) throws {
        let existing = try goalsStore.all().first { $0.effectiveFrom == day }
        try goalsStore.save(NutritionGoal(id: existing?.id ?? UUID(), effectiveFrom: day, targets: targets))
    }

    /// Sets the goal's calories from `day` onward, keeping its other targets. Returns the goal that
    /// started on `day` before, nil when none did, for `restoreGoal`.
    func setEnergy(_ kilocalories: Double, from day: Day) throws -> NutritionGoal? {
        guard var targets = try goal(on: day)?.targets else { throw Failure.noGoal }
        let replaced = try goalsStore.all().first { $0.effectiveFrom == day }
        targets.energy = kilocalories
        try setGoal(targets, from: day)
        return replaced
    }

    /// Puts back what `setEnergy` replaced on `day`: the goal that started then, or none.
    func restoreGoal(_ replaced: NutritionGoal?, on day: Day) throws {
        if let replaced { return try goalsStore.save(replaced) }
        if let made = try goalsStore.all().first(where: { $0.effectiveFrom == day }) { try goalsStore.delete(made.id) }
    }

    // MARK: Helpers

    private func interval(_ day: Day) -> DateInterval {
        DateInterval(start: day.start(calendar: calendar), end: day.adding(days: 1, calendar: calendar).start(calendar: calendar))
    }

    /// `now` when it falls on `day`; otherwise noon of `day`, for food logged on another day.
    private func eatenAt(_ day: Day, now: Date) -> Date {
        interval(day).contains(now) ? now : day.start(calendar: calendar).addingTimeInterval(12 * 3600)
    }
}
