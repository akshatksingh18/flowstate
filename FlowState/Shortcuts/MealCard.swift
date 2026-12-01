import AppIntents
import SwiftUI

/// Siri's card for a meal, before and after it is logged. Drawn over the system's own
/// background, so it uses the system's text colours.
struct MealCard: View {
    struct Line: Equatable {
        let name: String
        let amount: String
        let energy: String
    }

    let title: String
    /// Each food on its own line, when the amounts were read from a sentence.
    var lines: [Line] = []
    let names: String
    let energy: String?
    let energyName: String
    let note: String?
    /// Takes the logged meal back; nil before it is logged.
    var undo: UndoMealIntent?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.font(20, weight: .semibold))
            if lines.isEmpty {
                Text(names).font(Theme.font(14)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(lines.indices, id: \.self) { index in line(lines[index]) }
            }
            if let energy {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(energy).font(Theme.number(34, weight: .bold))
                    Text(energyName).font(Theme.font(14)).foregroundStyle(.secondary)
                }
            }
            if let note { Text(note).font(Theme.font(14)).foregroundStyle(.secondary) }
            if let undo {
                Button(intent: undo) {
                    Text("Undo").font(Theme.font(15, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered)
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    private func line(_ line: Line) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(line.name).font(Theme.font(15))
                Text(line.amount).font(Theme.font(12.5)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(line.energy).font(Theme.font(14)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
