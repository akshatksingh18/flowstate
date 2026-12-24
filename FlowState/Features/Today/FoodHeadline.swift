import Foundation

/// Today's food in one sentence: what is left of the goal, or what was eaten. Pure.
struct FoodHeadline: Equatable {
    struct Part: Equatable {
        let text: String
        var isStrong = false
    }

    let parts: [Part]

    /// "640 kcal and 52 g protein left".
    var text: String { parts.map(\.text).joined() }

    /// Nil when nothing was logged and there is no goal to count down from.
    static func make(_ food: FoodToday, isToday: Bool, units: Units = Units(), locale: Locale = .current) -> FoodHeadline? {
        func energy(_ kilocalories: Double) -> Part {
            Part(text: "\(units.energyText(kilocalories)) \(units.energyName)", isStrong: true)
        }
        func protein(_ grams: Double) -> Part { Part(text: "\(Format.number(grams, locale: locale)) g protein", isStrong: true) }

        if food.isPartial {
            guard food.entryCount > 0 else { return nil }
            let logged = food.eaten.energy.map { [energy($0), Part(text: " logged")] } ?? [Part(text: "Food logged")]
            return FoodHeadline(parts: logged + [Part(text: " · Partial log")])
        }
        if food.incompleteEnergy { return FoodHeadline(parts: [Part(text: "Food logged · Energy incomplete")]) }
        let eaten = food.eaten.energy ?? 0
        let eatenProtein = food.eaten.protein ?? 0
        guard isToday, let goal = food.allowance else {
            guard food.entryCount > 0 else { return nil }
            return FoodHeadline(parts: [energy(eaten), Part(text: " and "), protein(eatenProtein), Part(text: " eaten")])
        }
        let left = goal - eaten
        let proteinLeft = food.goal?.protein.map { $0 - eatenProtein }
        let needsProtein = (proteinLeft ?? 0) >= 0.5
        if left < 0 {
            let over = [energy(-left), Part(text: food.bank == nil ? " over your goal" : " over today’s budget")]
            return FoodHeadline(parts: needsProtein ? over + [Part(text: ", "), protein(proteinLeft ?? 0), Part(text: " left")] : over)
        }
        if needsProtein {
            return FoodHeadline(parts: [energy(left), Part(text: " and "), protein(proteinLeft ?? 0), Part(text: " left")])
        }
        return FoodHeadline(parts: [energy(left), Part(text: proteinLeft == nil ? " left" : " left, protein goal met")])
    }
}
