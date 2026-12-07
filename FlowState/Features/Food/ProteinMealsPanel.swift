import SwiftUI

/// Each meal's protein against about 0.4 g/kg, the meals that reached it in a line above.
struct ProteinMealsPanel: View {
    let meals: ProteinMeals
    let isToday: Bool

    static let footer = "Total protein matters most. A review suggests about 0.4 g/kg in each of 4 meals to make the most of each; a pointer, not a rule."

    var body: some View {
        Panel("Protein by meal", trailing: "\(Format.number(ProteinMeals.gramsPerKilogram, digits: 1)) g/kg a meal",
              footer: Self.footer, flush: true) {
            Text(meals.headline(isToday: isToday))
                .font(Theme.font(17, weight: .semibold))
                .padding(.top, 12)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(meals.meals.indices, id: \.self) { index in
                let meal = meals.meals[index]
                let reached = meal.grams >= meals.target
                Rectangle().fill(Theme.line).frame(height: 1)
                RowView(item: RowItem(meal.slot.title, sub: reached ? "Reached \(Format.number(meals.target)) g" : "Under \(Format.number(meals.target)) g",
                                      value: Format.number(meal.grams), unit: "g", color: reached ? Theme.green : nil))
            }
        }
    }
}
