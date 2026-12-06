import SwiftUI

/// A yellow note that opens something: what is wrong, then why it matters.
struct NoteRow: View {
    let title: String
    let sub: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { NoteLabel(title: title, sub: sub) }
            .buttonStyle(.plain)
    }
}

/// The note's look, for a button or a link; `opens` false drops the chevron for a note that only informs.
struct NoteLabel: View {
    let title: String
    let sub: String
    var opens = true

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(Theme.font(19)).foregroundStyle(Theme.yellow)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.font(15, weight: .semibold))
                Text(sub).font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if opens {
                Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            }
        }
        .accessibilityElement(children: .combine)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 48)
        .background(PanelSurface())
        .contentShape(Rectangle())
    }
}
