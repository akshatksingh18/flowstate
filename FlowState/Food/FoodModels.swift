import Foundation

/// How a food is measured. Grams and millilitres are stated per 100; pieces and a dish's portions per 1.
enum FoodUnit: String, Codable, CaseIterable {
    case gram, milliliter, piece, portion

    var baseAmount: Double {
        switch self {
        case .gram, .milliliter: 100
        case .piece, .portion: 1
        }
    }
}

/// A unit of a food's own, like a scoop or a link, as an amount of the food's unit: "1 scoop" of
/// a food in grams is 29. A food has at most two, and can be logged in any of them.
struct FoodMeasure: Codable, Equatable, Hashable {
    var name: String
    var amount: Double

    static let limit = 2

    /// "1 scoop", "1½ scoops", "6 pieces": a count with the name, plural unless it already ends in s.
    func count(_ value: Double) -> String {
        let one = value == 1
        let plural = one || name.lowercased().hasSuffix("s") ? name : name + "s"
        return "\(Self.number(value)) \(plural)"
    }

    /// Quarters as fractions (½, ¼, ¾), so a portion reads as it is said.
    static func number(_ value: Double) -> String {
        let whole = value.rounded(.down)
        let quarter = Int(((value - whole) * 4).rounded())
        if quarter > 0, quarter < 4, abs(value - whole - Double(quarter) / 4) < 0.001 {
            let fraction = ["", "¼", "½", "¾"][quarter]
            return whole == 0 ? fraction : "\(Format.number(whole))\(fraction)"
        }
        return value.formatted(.number.precision(.fractionLength(0...2)))
    }
}

enum FoodSource: String, Codable {
    /// Typed from a pack label or another trusted source.
    case label
    /// Filled from Open Food Facts after a barcode scan; input, never a measurement.
    case barcode
    /// Copied from USDA FoodData Central's Foundation Foods, bundled with the app.
    case usda
}

enum MealSlot: String, Codable, CaseIterable {
    case breakfast, lunch, dinner, snack
}

/// A food in My foods, with nutrients per `unit.baseAmount`.
struct Food: StoredValue {
    static let kind = "food"

    let id: UUID
    var name: String
    var brand: String
    /// The user's own label; empty means uncategorised.
    var category: String
    var barcode: String?
    var unit: FoodUnit
    var nutrientsPerBase: Nutrients
    /// One serving in `unit`, when known, to pre-fill the amount.
    var servingAmount: Double?
    /// What the pack calls a serving ("30 g", "2 biscuits"); shown, never parsed.
    var servingLabel: String
    var source: FoodSource
    var createdAt: Date
    /// Starred: pinned at the top of the add sheet. nil is not starred.
    var favorite: Bool?
    /// The food's own units beside `unit`; nil is none.
    var measures: [FoodMeasure]?

    var date: Date { createdAt }

    init(id: UUID = UUID(), name: String, brand: String = "", category: String = "", barcode: String? = nil,
         unit: FoodUnit = .gram, nutrientsPerBase: Nutrients, servingAmount: Double? = nil,
         servingLabel: String = "", source: FoodSource = .label, createdAt: Date = .now, favorite: Bool? = nil,
         measures: [FoodMeasure]? = nil) {
        self.id = id
        self.name = name
        self.brand = brand
        self.category = category
        self.barcode = barcode
        self.unit = unit
        self.nutrientsPerBase = nutrientsPerBase
        self.servingAmount = servingAmount
        self.servingLabel = servingLabel
        self.source = source
        self.createdAt = createdAt
        self.favorite = favorite
        self.measures = measures
    }

    var isFavorite: Bool { favorite == true }

    /// The units it can be logged in besides its own: valid ones only, at most two.
    var ownUnits: [FoodMeasure] {
        Array((measures ?? []).filter { !$0.name.isEmpty && $0.amount.isFinite && $0.amount > 0 }.prefix(FoodMeasure.limit))
    }

    func nutrients(amount: Double) -> Nutrients {
        nutrientsPerBase.scaled(by: amount / unit.baseAmount)
    }
}

/// One logged item in the food diary. Its nutrients are copied when logged, so editing the food
/// later never rewrites past days.
struct FoodEntry: HealthWritable {
    static let kind = "foodEntry"

    let id: UUID
    var day: Day
    var slot: MealSlot
    /// A sub-heading inside the meal ("Omelette"); logging a saved meal fills it with its name.
    var group: String
    var foodID: UUID?
    var name: String
    var amount: Double
    var unit: FoodUnit
    var nutrients: Nutrients
    /// When it was eaten; inside `day`.
    var eatenAt: Date
    var loggedAt: Date
    var revision: Int
    var healthRevision: Int?
    /// The food's own unit it was logged in, shown in the diary; `amount` stays in `unit`.
    var measure: FoodMeasure? = nil

    var date: Date { eatenAt }

    static let healthFields = Nutrient.allCases.compactMap { HealthField(rawValue: $0.rawValue) }

    var healthSamples: [HealthSample] {
        Nutrient.allCases.compactMap { nutrient in
            HealthField(rawValue: nutrient.rawValue).flatMap { sample($0, nutrients[nutrient], at: eatenAt, foodName: name) }
        }
    }
}

/// A saved meal: foods at fixed amounts, logged together.
struct SavedMeal: StoredValue {
    static let kind = "savedMeal"

    struct Item: Codable, Equatable {
        let foodID: UUID
        var amount: Double
    }

    let id: UUID
    var name: String
    var slot: MealSlot
    var items: [Item]
    var createdAt: Date

    var date: Date { createdAt }
}

/// Daily targets from a day onward. Earlier days keep the goal they had, so a changed target
/// never rewrites history.
struct NutritionGoal: StoredValue {
    static let kind = "nutritionGoal"

    let id: UUID
    var effectiveFrom: Day
    var targets: Nutrients

    var date: Date { effectiveFrom.start() }
}
