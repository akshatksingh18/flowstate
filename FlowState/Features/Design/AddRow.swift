import SwiftUI

/// A row whose + logs what it shows. With `open`, tapping the row itself opens it to change first.
struct AddRow: View {
    let item: RowItem
    /// What VoiceOver calls the +.
    let name: String
    let open: (() -> Void)?
    let add: () -> Void

    init(item: RowItem, name: String, open: (() -> Void)? = nil, add: @escaping () -> Void) {
        self.item = item
        self.name = name
        self.open = open
        self.add = add
    }

    var body: some View {
        HStack(spacing: 4) {
            if let open {
                Button(action: open) { RowView(item: item).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens it to type the amounts")
            } else {
                RowView(item: item)
            }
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
