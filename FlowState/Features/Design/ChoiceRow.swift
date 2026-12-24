import SwiftUI

/// A row whose value is chosen from a short menu.
struct ChoiceRow<Value: Hashable>: View {
    let label: String
    var sub: String?
    let value: String
    let options: [(Value, String)]
    let selection: Value
    let choose: (Value) -> Void

    var body: some View {
        Menu {
            Picker(label, selection: Binding(get: { selection }, set: choose)) {
                ForEach(options.indices, id: \.self) { index in Text(options[index].1).tag(options[index].0) }
            }
        } label: {
            HStack(spacing: 10) {
                RowView(item: RowItem(label, sub: sub, value: value))
                Image(systemName: "chevron.up.chevron.down").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .foregroundStyle(Theme.text)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
