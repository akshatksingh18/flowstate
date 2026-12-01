import SwiftUI

/// The cooked dishes with portions left: + logs one, and what went another way is taken off.
struct FridgePanel: View {
    let pots: [Pot]
    let units: Units
    let open: (Pot) -> Void
    let log: (Pot) -> Void
    let take: (Pot) -> Void
    let finish: (Pot) -> Void

    var body: some View {
        Panel("In the fridge", flush: true) {
            ForEach(pots, id: \.recipe.id) { pot in
                row(pot)
                if pot.recipe.id != pots.last?.recipe.id { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
    }

    private func row(_ pot: Pot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Button { open(pot) } label: {
                    RowView(item: RowItem(pot.recipe.name, sub: RecipeModel.fridge(pot, now: .now),
                                          value: pot.next.energy.map { units.energyText($0) } ?? "—", unit: units.energyName))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens its portions")
                Button { log(pot) } label: {
                    Image(systemName: "plus.circle.fill").font(Theme.font(26)).symbolRenderingMode(.hierarchical)
                        .frame(width: 48, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
                .accessibilityLabel("Log a portion of \(pot.recipe.name)")
                // The symbol, not its touch area, lines up with the panel's edge.
                .padding(.trailing, -11)
            }
            ProgressView(value: min(1, pot.left / Double(pot.recipe.portions)))
                .tint(Theme.food)
                .accessibilityHidden(true)
            HStack {
                textButton("Someone ate one") { take(pot) }
                Spacer(minLength: 12)
                textButton("Finished") { finish(pot) }
            }
        }
        .padding(.bottom, 2)
    }

    private func textButton(_ title: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title).font(Theme.font(14, weight: .medium)).foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
