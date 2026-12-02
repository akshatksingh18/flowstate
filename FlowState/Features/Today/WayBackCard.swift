import SwiftUI

/// Today's card after a break from logging: when you last logged, the usual meal to log with one
/// tap, the weight to save in place, and Not now. A logged line ticks; the card is gone the next
/// time Today opens.
struct WayBackCard: View {
    let back: WayBack
    /// The weight to step from, while the card offers a weigh-in.
    let weight: MorningWeight?
    let units: Units
    /// What the card logged, so its line ticks.
    let loggedFood: [FoodEntry]?
    let savedWeight: WeightReading?
    let logMeal: (UsualMeal) -> Void
    let addFood: () -> Void
    let saveWeight: (Double, MassUnit) -> Void
    let hide: () -> Void

    var body: some View {
        Panel {
            Text("Pick up with one tap").font(Theme.font(17, weight: .semibold)).accessibilityAddTraits(.isHeader)
            Text(back.when(today: Day(DemoMode.now))).font(Theme.font(13.5)).foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            if back.lastFood != nil { food }
            if back.lastWeighIn != nil, let weight { weigh(weight) }
            Button("Not now", action: hide)
                .font(Theme.font(15, weight: .semibold))
                .foregroundStyle(Theme.text2)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                .padding(.top, 6)
                .padding(.bottom, -10)
        }
    }

    @ViewBuilder
    private var food: some View {
        subhead("Food")
        if let loggedFood {
            done(back.meal.map { "\($0.slot.title) logged" } ?? "Logged",
                 sub: back.meal?.names ?? "\(loggedFood.count) foods")
        } else if let meal = back.meal {
            AddRow(item: RowItem(meal.title, sub: meal.names, value: meal.nutrients.energy.map { units.energyText($0) }, unit: units.energyName),
                   name: "Log your \(meal.title.lowercased())") { logMeal(meal) }
        } else {
            Button(action: addFood) {
                Label("Log food", systemImage: "plus").font(Theme.font(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
        }
    }

    @ViewBuilder
    private func weigh(_ weight: MorningWeight) -> some View {
        subhead("Weight")
        if let savedWeight {
            done("Weight saved", sub: "\(BodyModel.weight(savedWeight.kilograms, weight.unit)) \(weight.unit.rawValue) today")
        } else {
            WeightStepper(weight: weight, showsLast: false) { saveWeight($0, weight.unit) }
        }
    }

    private func subhead(_ text: String) -> some View {
        Text(text).font(Theme.font(12.5, weight: .semibold)).foregroundStyle(Theme.text2)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)
    }

    private func done(_ title: String, sub: String) -> some View {
        HStack(spacing: 4) {
            RowView(item: RowItem(title, sub: sub))
            Image(systemName: "checkmark.circle.fill").font(Theme.font(24)).foregroundStyle(Theme.accent)
                .frame(width: 48, height: 44)
                .padding(.trailing, -11)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
