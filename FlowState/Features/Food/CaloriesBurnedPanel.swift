import SwiftUI

/// Calories you burn: the day so far with where it ends, its parts as a bar and rows, Apple's number
/// beside, then the calories learned from food and weight that the day is matched to.
struct CaloriesBurnedPanel: View {
    let model: FoodModel
    let units: Units

    var body: some View {
        if let burned = model.burned {
            Panel("Calories you burn", trailing: units.energyName) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(burned.total).font(Theme.number(34, weight: .bold))
                        Text(burned.caption).font(Theme.font(15)).foregroundStyle(Theme.text2)
                    }
                    .accessibilityElement(children: .combine)
                    if let end = burned.byMidnight { Text(end).font(Theme.font(15)) }
                    Text(burned.basis).font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                .fixedSize(horizontal: false, vertical: true)
                PartsBar(parts: burned.parts)
                    .padding(.top, 12)
                    .accessibilityHidden(true)
                Text(burned.caption == "that day" ? "Share of that day's calories" : "Share of today's calories so far")
                    .font(Theme.font(12)).foregroundStyle(Theme.text2).padding(.top, 4)
                    .accessibilityHidden(true)
                ForEach(burned.parts.indices, id: \.self) { index in
                    let part = burned.parts[index]
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack(spacing: 10) {
                        Circle().fill(Theme.color(part.tone)).frame(width: 8, height: 8).accessibilityHidden(true)
                        RowView(item: RowItem(part.label, sub: part.sub, value: part.value))
                    }
                }
                if let apple = burned.apple {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    RowView(item: RowItem("Apple says", sub: "Active + resting energy from the Watch; shown beside, not added",
                                          value: apple, color: Theme.text2))
                }
                if let unmatched = burned.unmatched {
                    Text(unmatched).font(Theme.font(13)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                }
            }
        } else if let note = model.burnedNote {
            Text(note).font(.caption).foregroundStyle(Theme.text2).padding(.horizontal, 16)
        }
        if let learned = model.learned {
            Panel("Learned from your weight", trailing: "\(units.energyName) a day") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(learned.value).font(Theme.number(34, weight: .bold))
                        Text(units.energyName).font(Theme.font(15)).foregroundStyle(Theme.text2)
                    }
                    .accessibilityElement(children: .combine)
                    Text(learned.source).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    Text(learned.range).font(Theme.font(15)).padding(.top, 4)
                    if let goal = learned.goal { Text(goal).font(Theme.font(15)) }
                    if model.burned != nil {
                        Text("The day above is matched to it.").font(Theme.font(13)).foregroundStyle(Theme.text2).padding(.top, 4)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The parts side by side, each as wide as its share.
private struct PartsBar: View {
    let parts: [BurnedModel.Part]

    var body: some View {
        let shown = parts.filter { $0.kilocalories > 0 }
        let total = max(1, shown.map(\.kilocalories).reduce(0, +))
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(shown.indices, id: \.self) { index in
                    Rectangle().fill(Theme.color(shown[index].tone))
                        .frame(width: max(2, (proxy.size.width - CGFloat(shown.count - 1) * 2) * shown[index].kilocalories / total))
                }
            }
        }
        .frame(height: 10)
        .clipShape(Capsule())
    }
}

extension RowItem {
    /// The reference line in the goal editors: the learned calories, else today's estimate.
    static func caloriesBurned(learned: Double?, estimate: Double?, units: Units) -> RowItem {
        let sub = learned != nil ? "Learned from your food log and weight" : estimate != nil ? "Today so far, an estimate" : "Not enough data yet"
        let value = (learned.map { ($0 / 10).rounded() * 10 } ?? estimate).map { units.energyText($0) }
        return RowItem("Calories you burn", sub: sub, value: value ?? "—", unit: units.energyName)
    }
}
