import SwiftUI

/// Today's note after a crash, once, until dismissed: when, where, that saved data is kept, with the
/// report to share.
struct ProblemNoteCard: View {
    let report: ProblemReport
    /// The report's JSON; nil in demo mode, where there is no file.
    let file: URL?
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(Theme.font(19)).foregroundStyle(Theme.yellow)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ProblemWords.noteTitle(report, now: DemoMode.now)).font(Theme.font(15, weight: .semibold))
                    Text(ProblemWords.noteSub(report)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                HStack(spacing: 10) {
                    share.font(Theme.font(14, weight: .semibold)).buttonStyle(.borderedProminent).foregroundStyle(Theme.page).tint(Theme.accent)
                    Button("Dismiss", action: dismiss).font(Theme.font(14)).buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(PanelSurface())
    }

    @ViewBuilder
    private var share: some View {
        if let file {
            ShareLink(item: file) { Text("Share the report") }
        } else {
            Button("Share the report") {}
        }
    }
}
