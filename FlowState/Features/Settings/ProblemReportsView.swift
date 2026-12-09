import SwiftUI

/// Settings' Problem reports: each crash and freeze Apple reported on this iPhone, newest first, with
/// what happened, when, the build and the tab; each report's full JSON to share, or all of them.
struct ProblemReportsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var reports: [ProblemReport] = []
    @State private var log: ProblemLog?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Panel(reports.isEmpty ? nil : "Last \(ProblemLog.days) days", trailing: reports.isEmpty ? nil : ProblemWords.count(reports),
                          footer: ProblemWords.footer) {
                        if reports.isEmpty {
                            Text(ProblemWords.empty).font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                        }
                        ForEach(reports) { report in row(report) }
                    }
                    if let problem = problem ?? ProblemReceiver.shared.failure {
                        Text(problem).font(Theme.font(13)).foregroundStyle(Theme.red).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle("Problem reports")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if let log, !reports.isEmpty, !DemoMode.isOn {
                    ToolbarItem(placement: .primaryAction) { ShareLink("Share all", items: reports.map(log.file)) }
                }
            }
            .task { load() }
        }
    }

    private func row(_ report: ProblemReport) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(ProblemWords.title(report)).font(Theme.font(15, weight: .semibold))
                    .foregroundStyle(report.kind == .crash ? Theme.red : Theme.text)
                Text(ProblemWords.sub(report)).font(Theme.font(13)).foregroundStyle(Theme.text2)
                if let cause = ProblemWords.cause(report) {
                    Text(cause).font(.system(size: 12, design: .monospaced)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let log, !DemoMode.isOn {
                ShareLink(item: log.file(report)) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("Share this report")
            }
        }
        .padding(.vertical, 4)
    }

    private func load() {
        if DemoMode.isOn {
            reports = DemoData.problems(now: DemoMode.now)
            return
        }
        do {
            let log = try ProblemLog.standard()
            self.log = log
            reports = try log.all()
        } catch {
            problem = "Problem reports couldn't be read: \(error.localizedDescription)"
        }
    }
}
