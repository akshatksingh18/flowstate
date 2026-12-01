import SwiftUI

/// A row whose + logs what it shows.
struct AddRow: View {
    let item: RowItem
    /// What VoiceOver calls the +.
    let name: String
    let add: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            RowView(item: item)
            Button(action: add) {
                Image(systemName: "plus.circle.fill").font(Theme.font(26)).symbolRenderingMode(.hierarchical)
                    .frame(width: 48, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
            .accessibilityLabel(name)
            // The symbol, not its touch area, lines up with the panel's edge.
            .padding(.trailing, -11)
        }
    }
}
