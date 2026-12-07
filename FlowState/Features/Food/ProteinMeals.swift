import Foundation

/// The day's protein meal by meal against about 0.4 g per kg of body weight in a meal, the amount
/// a review suggests makes the most of each (Schoenfeld and Aragon 2018). The day's total matters
/// more; this is the smaller second lever. Without SwiftUI.
struct ProteinMeals: Equatable {
    struct Meal: Equatable {
        let slot: MealSlot
        let grams: Double
    }

    static let gramsPerKilogram = 0.4

    /// Grams a meal reaches, rounded to the gram.
    let target: Double
    /// Meals with logged protein, in the day's order.
    let meals: [Meal]

    var reached: Int { meals.filter { $0.grams >= target }.count }

    /// "2 meals reached 31 g today", "No meal reached 31 g yet".
    func headline(isToday: Bool) -> String {
        let grams = "\(Format.number(target)) g"
        switch reached {
        case 0: return "No meal reached \(grams)\(isToday ? " yet" : "")"
        case 1: return "1 meal reached \(grams)\(isToday ? " today" : "")"
        default: return "\(reached) meals reached \(grams)\(isToday ? " today" : "")"
        }
    }

    /// nil without a body weight or a meal with protein logged.
    static func make(_ entries: [FoodEntry], kilograms: Double?) -> ProteinMeals? {
        guard let kilograms, kilograms > 0 else { return nil }
        let meals = MealSlot.allCases.compactMap { slot -> Meal? in
            let grams = entries.filter { $0.slot == slot }.compactMap(\.nutrients.protein).reduce(0, +)
            return grams > 0 ? Meal(slot: slot, grams: grams) : nil
        }
        guard !meals.isEmpty else { return nil }
        return ProteinMeals(target: (kilograms * gramsPerKilogram).rounded(), meals: meals)
    }
}
