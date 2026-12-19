import SwiftUI

/// The food goal and usual meal stay in reach. Burn estimates and the weekly bank share one disclosure.
struct TodayFoodPanel: View {
    let model: TodayModel
    let units: Units
    let usual: UsualMeal?
    let add: () -> Void
    let fill: (MealSlot) -> Void
    let log: (UsualMeal) -> Void

    var body: some View {
        let food = model.food
        let line = food.entryCount > 0 || model.isToday ? FuelLine.make(food, isToday: model.isToday, units: units) : nil
        let bank = model.isToday ? FoodToday.bankLine(food, units: units) : nil
        Panel {
            HStack {
                Label("Food", systemImage: "fork.knife").font(Theme.font(17, weight: .semibold))
                    .foregroundStyle(Theme.food).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: add) {
                    Image(systemName: "plus").font(Theme.font(16, weight: .semibold))
                        .frame(width: 44, height: 44).background(Circle().fill(Theme.track))
                }
                .buttonStyle(.plain).foregroundStyle(Theme.accent).accessibilityLabel("Log food")
            }
            .padding(.bottom, 8)
            if let headline = model.foodHeadline {
                headline.parts.reduce(Text("")) { text, part in
                    let piece = part.isStrong ? Text(part.text).fontWeight(.bold).foregroundStyle(Theme.text)
                        : Text(part.text).foregroundStyle(Theme.text2)
                    return Text("\(text)\(piece)")
                }
                .font(Theme.font(17))
                .fixedSize(horizontal: false, vertical: true)
                if food.goal?.energy == nil && model.isToday {
                    Text("Set a daily goal on the Food tab.").font(Theme.font(12.5)).foregroundStyle(Theme.text2).padding(.top, 2)
                }
            } else {
                Text(model.isToday ? "Log your first meal to see your daily totals."
                     : "No food logged this day.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let line { FuelLineView(line: line).padding(.top, 12) }
            if model.isToday, let usual {
                Rectangle().fill(Theme.line).frame(height: 1).padding(.top, 14)
                AddRow(item: RowItem(usual.title, sub: usual.names, value: usual.nutrients.energy.map { units.energyText($0) },
                                     unit: units.energyName),
                       name: "Log your \(usual.title.lowercased())", open: { fill(usual.slot) }) { log(usual) }
                    .padding(.bottom, -4)
            }
            if let line, line.burned != nil || line.plan != nil || bank != nil || !line.note.isEmpty {
                DetailSection("Energy details", symbol: "chart.bar", expanded: DemoMode.page == "energy-details") {
                    VStack(alignment: .leading, spacing: 8) {
                        if let burned = line.burned { Text(burned) }
                        if let plan = line.plan { Text(plan) }
                        if let bank { Text(bank) }
                    if let base = food.goal?.energy, let allowance = food.allowance, model.isToday {
                        Text("Base " + units.energyText(base) + " · Bank " + units.signedEnergy(allowance - base) + " " + units.energyName)
                    }
                        if !line.note.isEmpty { Text(line.note) }
                    }
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                }
                .padding(.bottom, -10)
            }
        }
    }
}
