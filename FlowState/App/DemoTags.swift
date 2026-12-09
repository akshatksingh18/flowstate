import Foundation
import SwiftData

extension DemoData {
    /// Synthetic tags for the demo: Alcohol on ten nights where the synthetic HRV already dips,
    /// Travel on two (still collecting), and late coffee and late snacks logged on some evenings,
    /// yesterday's among them, so today's card has tags from what was logged; three of the four
    /// Alcohol evenings with food logged had a late snack, so Alcohol comes with Late meal.
    static func seedTags(_ context: ModelContext, today: Day, now: Date, calendar: Calendar) throws {
        let tags = TagLog(context: context, calendar: calendar)
        for back in 1..<TagEffect.days where back % 3 == 1 && sin(Double(back) * 0.7) > 0.55 {
            try tags.change(today.adding(days: -back, calendar: calendar), now: now) {
                $0.toggle(TagName.alcohol)
                $0.setDrinks(1 + back % 4)
            }
        }
        for back in [20, 47] {
            try tags.change(today.adding(days: -back, calendar: calendar), now: now) { $0.toggle(TagName.travel) }
        }

        let food = FoodLog(context: context, calendar: calendar)
        let foods = try food.foods()
        guard let coffee = foods.first(where: { $0.name == "Coffee, brewed" }), let almonds = foods.first(where: { $0.name == "Almonds" })
        else { return }
        for back in 1..<35 {
            let day = today.adding(days: -back, calendar: calendar)
            let start = day.start(calendar: calendar)
            if back == 1 || back % 3 == 0 {
                _ = try food.log(coffee, amount: 240, slot: .snack, on: day, now: start.addingTimeInterval(16.5 * 3_600))
            }
            if back == 1 || back % 5 == 2 || [11, 20].contains(back) {
                _ = try food.log(almonds, amount: 20, slot: .snack, on: day, now: start.addingTimeInterval(21.25 * 3_600))
            }
        }
    }
}
