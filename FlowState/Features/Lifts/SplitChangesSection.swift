import SwiftUI

/// The finish summary's "Different from the split": each way the session differed from its split
/// workout with a switch, and one button that keeps the chosen ones in the split (`SplitChanges`).
/// Left alone, the split stays as it was.
struct SplitChangesSection: View {
    let split: LiftSplit
    let changes: [SplitChanges.Change]
    @Binding var kept: Set<String>
    let keep: ([SplitChanges.Change]) -> Void

    var body: some View {
        let chosen = changes.filter { kept.contains($0.id) }
        Section {
            ForEach(changes) { change in
                Toggle(isOn: Binding(
                    get: { kept.contains(change.id) },
                    set: { on in if on { kept.insert(change.id) } else { kept.remove(change.id) } }
                )) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(LiftText.splitChange(change)).font(Theme.font(15))
                        Text(LiftText.splitChangeDetail(change, in: split)).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                    }
                }
                .tint(Theme.accent)
            }
            Button { keep(chosen) } label: {
                Text(chosen.isEmpty ? "Keep in \(split.name)" : "Keep \(chosen.count) in \(split.name)")
                    .font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundStyle(Color.black)
            .disabled(chosen.isEmpty)
        } header: {
            HStack {
                Text("Different from the split")
                Spacer(minLength: 8)
                Text(LiftText.count(changes.count, "change", "changes")).font(.caption)
            }
        } footer: {
            Text("Left alone, the split stays as it was. Kept changes show a notice with Undo.").foregroundStyle(Theme.text2)
        }
    }
}
