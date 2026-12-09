import SwiftUI

/// Today's row after an update: a tap opens the sheet of what changed, and Done there or the row's ✕
/// marks it seen.
struct WhatsNewRow: View {
    let lines: [String]
    let version: String
    let dismiss: () -> Void

    @State private var reading = DemoMode.page == "whats-new-sheet"

    var body: some View {
        HStack(spacing: 12) {
            Button { reading = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles").font(Theme.font(19)).foregroundStyle(Theme.accent)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("FlowState was updated").font(Theme.font(15, weight: .semibold))
                        Text(WhatsNewWords.rowSub(count: lines.count, version: version))
                            .font(Theme.font(13)).foregroundStyle(Theme.text2)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                }
                .accessibilityElement(children: .combine)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows what changed")
            Button(action: dismiss) {
                Image(systemName: "xmark").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss what's new")
            .padding(.trailing, -12)
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 4)
        .frame(minHeight: 56)
        .background(PanelSurface())
        .sheet(isPresented: $reading, onDismiss: dismiss) {
            WhatsNewSheet(lines: lines, version: version)
                .presentationDetents([.medium, .large])
        }
    }
}

/// The lines, newest first, each with its lead words in bold.
struct WhatsNewSheet: View {
    let lines: [String]
    let version: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(WhatsNewWords.sheetSub(version: version)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    ForEach(lines, id: \.self) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Circle().fill(Theme.accent).frame(width: 6, height: 6).accessibilityHidden(true)
                            Text(WhatsNewWords.styled(line)).font(Theme.font(15)).foregroundStyle(Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle("What's new")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

enum WhatsNewWords {
    static func rowSub(count: Int, version: String) -> String {
        "\(count) \(count == 1 ? "change" : "changes") in version \(version)"
    }

    static func sheetSub(version: String) -> String { "Version \(version) · since your last update" }

    /// The line's Markdown as styled text; the words as written if it doesn't parse.
    static func styled(_ line: String) -> AttributedString {
        (try? AttributedString(markdown: line)) ?? AttributedString(line)
    }
}
