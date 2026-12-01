import SwiftUI

/// The foods a typed sentence was read as, one row each. A word that matches no food asks which one
/// it is; the pick is remembered.
struct MealSentenceRows: View {
    let reading: MealSentence.Reading
    let units: Units
    /// Opens a row to change its amount or food; nil when rows don't open.
    var open: ((MealSentence.Item) -> Void)?
    let pick: (MealSentence.Item, Food) -> Void
    /// Picks from every food.
    let choose: (MealSentence.Item) -> Void
    let newFood: (MealSentence.Item) -> Void
    var scan: ((MealSentence.Item) -> Void)?
    let leaveOut: (MealSentence.Item) -> Void

    var body: some View {
        ForEach(reading.items) { item in
            if item.found == nil {
                question(item)
                    .listRowBackground(Theme.yellow.opacity(0.12))
            } else {
                row(item).listRowBackground(Theme.surface)
            }
        }
    }

    @ViewBuilder
    private func row(_ item: MealSentence.Item) -> some View {
        let view = RowView(item: RowItem(MealSentenceModel.title(item), sub: MealSentenceModel.sub(item),
                                         value: item.nutrients?.energy.map { units.energyText($0) } ?? "—", unit: units.energyName))
        if let open {
            Button { open(item) } label: {
                HStack(spacing: 8) {
                    view
                    Image(systemName: "chevron.right").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.text2)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowInsets(RowView.listInsets)
            .accessibilityHint("Changes the amount or the food")
        } else {
            view
        }
    }

    private func question(_ item: MealSentence.Item) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(MealSentenceModel.title(item)).font(Theme.font(15, weight: .semibold))
                Text(MealSentenceModel.sub(item)).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
            }
            .accessibilityElement(children: .combine)
            ChipRow {
                ForEach(item.options, id: \.id) { food in
                    chip(food.name) { pick(item, food) }
                }
                chip("My foods", isAction: true) { choose(item) }
                chip("New food", isAction: true) { newFood(item) }
                if let scan { chip("Scan", isAction: true) { scan(item) } }
                chip("Leave out") { leaveOut(item) }
            }
        }
        .padding(.vertical, 6)
    }

    private func chip(_ title: String, isAction: Bool = false, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title).font(Theme.font(14, weight: .medium)).foregroundStyle(isAction ? Theme.accent : Theme.text)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(Capsule().fill(Theme.track))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
