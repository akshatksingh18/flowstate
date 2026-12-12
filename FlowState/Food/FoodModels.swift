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

    var date: Date { createdAt }

    init(id: UUID = UUID(), name: String, brand: String = "", category: String = "", barcode: String? = nil,
         unit: FoodUnit = .gram, nutrientsPerBase: Nutrients, servingAmount: Double? = nil,
         servingLabel: String = "", source: FoodSource = .label, createdAt: Date = .now, favorite: Bool? = nil) {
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
    }

    var isFavorite: Bool { favorite == true }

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
