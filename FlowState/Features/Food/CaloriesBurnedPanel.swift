import SwiftUI

/// Calories you burn: the learned number with the formula folded under it, or the formula's rows
/// until there is enough to learn from.
struct CaloriesBurnedPanel: View {
    let model: FoodModel
    let units: Units

    @State private var showsFormula = DemoMode.page == "formula"

    var body: some View {
        if let learned = model.learned {
            Panel("Calories you burn", trailing: "\(units.energyName) a day") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(learned.value).font(Theme.number(34, weight: .bold))
                        Text(units.energyName).font(Theme.font(15)).foregroundStyle(Theme.text2)
                    }
                    .accessibilityElement(children: .combine)
                    Text(learned.source).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    Text(learned.range).font(Theme.font(15)).padding(.top, 4)
                    if let goal = learned.goal { Text(goal).font(Theme.font(15)) }
                }
                .fixedSize(horizontal: false, vertical: true)
                if let total = model.maintenance.first(where: \.emphasised) { formula(total) }
            }
        } else if !model.maintenance.isEmpty {
            RowsPanel("Calories you burn", trailing: units.energyName, items: model.maintenance.map(item))
        } else if let note = model.maintenanceNote {
            Text(note).font(.caption).foregroundStyle(Theme.text2).padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func formula(_ total: FoodModel.Row) -> some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.top, 14)
        Button { showsFormula.toggle() } label: {
            HStack(spacing: 12) {
                RowView(item: RowItem(model.formulaTitle, sub: "At rest, walking, running, digestion", value: total.value))
                Image(systemName: showsFormula ? "chevron.up" : "chevron.down")
                    .font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(showsFormula ? "Hides its parts" : "Shows its parts")
        if showsFormula {
            ForEach(model.maintenance.indices, id: \.self) { index in
                Rectangle().fill(Theme.line).frame(height: 1)
                RowView(item: item(model.maintenance[index]))
            }
        }
    }

    private func item(_ row: FoodModel.Row) -> RowItem {
        RowItem(row.label, sub: row.sub, value: row.value, emphasised: row.emphasised)
    }
}

extension RowItem {
    /// The reference line in the goal editors: the learned calories, else today's estimate.
    static func caloriesBurned(learned: Double?, estimate: Double?, units: Units) -> RowItem {
        let sub = learned != nil ? "Learned from your food log and weight" : estimate != nil ? "Today, an estimate" : "Not enough data yet"
        let value = (learned.map { ($0 / 10).rounded() * 10 } ?? estimate).map { units.energyText($0) }
        return RowItem("Calories you burn", sub: sub, value: value ?? "—", unit: units.energyName)
    }
}
