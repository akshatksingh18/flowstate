import Foundation

/// Logging a food in one of its own units (a scoop, a link) instead of grams, and the amount that
/// uses up the calories left. Amounts here are counts of the unit shown; nil is the food's unit.
enum OwnUnits {
    /// The labelled serving can be counted even if it has no separate named measure.
    static func loggingMeasures(_ food: Food) -> [FoodMeasure] {
        let own = food.ownUnits
        guard let serving = food.servingAmount, serving.isFinite, serving > 0,
              !own.contains(where: { abs($0.amount - serving) < 0.000001 }),
              !own.contains(where: { $0.name.caseInsensitiveCompare("serving") == .orderedSame }),
              food.unit != .portion else { return own }
        if food.unit == .piece && serving == 1 { return own }
        return own + [FoodMeasure(name: "serving", amount: serving)]
    }

    /// The unit and count the amount screen starts on: the food's first own unit when last time's
    /// amount, or else the serving, is a whole number of quarters of it; otherwise the food's unit.
    static func start(_ food: Food, last: Double?) -> (measure: FoodMeasure?, count: Double) {
        let amount = FoodPicker.loggingAmount(food, last: last) ?? food.unit.baseAmount
        guard let first = food.ownUnits.first else { return (nil, amount) }
        if last == nil, food.servingAmount == nil { return (first, 1) }
        let count = amount / first.amount
        return isQuarters(count) ? (first, (count * 4).rounded() / 4) : (nil, amount)
    }

    /// The amount in the food's unit for a count of `measure`.
    static func base(_ count: Double, _ measure: FoodMeasure?) -> Double {
        count * (measure?.amount ?? 1)
    }

    /// A label may give the count and the weight of the entire serving.
    static func countedServing(name: String, count: Double?, serving: Double?) -> FoodMeasure? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let count, count.isFinite, count > 0,
              let serving, serving.isFinite, serving > 0 else { return nil }
        let amount = serving / count
        guard amount.isFinite, amount > 0 else { return nil }
        return FoodMeasure(name: name, amount: amount)
    }

    /// The same amount as a count of another unit: grams and millilitres to the gram, the rest to
    /// two decimals.
    static func convert(_ count: Double, from: FoodMeasure?, to: FoodMeasure?, unit: FoodUnit) -> Double {
        let value = base(count, from) / (to?.amount ?? 1)
        let whole = to == nil && (unit == .gram || unit == .milliliter)
        return whole ? value.rounded() : (value * 100).rounded() / 100
    }

    /// The picks for an own unit: half, one, one and a half and two of it.
    static let counts: [Double] = [0.5, 1, 1.5, 2]

    /// The most of the food that fits `kcalLeft`, rounded down to the gram or millilitre, or to a
    /// quarter of a piece, portion or own unit; nil when nothing fits or the food has no calories.
    static func fitting(_ food: Food, kcalLeft: Double?, measure: FoodMeasure?) -> Double? {
        guard let kcalLeft, kcalLeft > 0, let energy = food.nutrientsPerBase.energy, energy > 0 else { return nil }
        let count = kcalLeft / (energy / food.unit.baseAmount) / (measure?.amount ?? 1)
        let whole = measure == nil && (food.unit == .gram || food.unit == .milliliter)
        let rounded = whole ? count.rounded(.down) : (count * 4 + 1e-9).rounded(.down) / 4
        return rounded > 0 ? rounded : nil
    }

    /// The own units typed in the food form: rows with a name and an amount above zero, the name
    /// trimmed and singular as typed; nil when there are none.
    static func measures(names: [String], amounts: [String], previous: [FoodMeasure] = [],
                         locale: Locale = .current) -> [FoodMeasure]? {
        let rows = zip(names, amounts).enumerated().compactMap { index, row -> FoodMeasure? in
            let (name, amount) = row
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let original = previous.indices.contains(index) ? previous[index].amount : nil
            let value = original.flatMap { FoodForm.amountText($0, locale: locale) == amount ? $0 : nil }
                ?? FoodForm.number(amount, locale: locale)
            guard !trimmed.isEmpty, let value, value.isFinite, value > 0 else { return nil }
            return FoodMeasure(name: trimmed, amount: value)
        }
        return rows.isEmpty ? nil : Array(rows.prefix(FoodMeasure.limit))
    }

    /// A row with only a name or only an amount, which `measures` would leave out.
    static func hasHalfRow(names: [String], amounts: [String]) -> Bool {
        zip(names, amounts).contains { name, amount in
            name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                != amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    static func isQuarters(_ value: Double) -> Bool {
        value > 0 && abs(value * 4 - (value * 4).rounded()) < 0.001
    }
}
