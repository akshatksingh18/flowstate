import SwiftUI

/// What this is: the day's heart alerts from Apple Watch, what FlowState does with them (nothing but
/// show them) and the way to Apple Health, which explains each one. Opened from Recovery's line.
struct HeartAlertView: View {
    let day: Day
    let alerts: [HeartAlert]
    /// Closes the sheet; nil when the page is pushed (demo mode).
    var onDone: (() -> Void)?

    @Environment(\.openURL) private var openURL
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Panel(Format.dayTitle(day, today: Day(DemoMode.now)), trailing: HeartAlertWords.source, flush: !alerts.isEmpty) {
                    if alerts.isEmpty {
                        Text(HeartAlertWords.none).font(Theme.font(14)).foregroundStyle(Theme.text2)
                    } else {
                        ForEach(Array(HeartAlertWords.rows(alerts, day: day).enumerated()), id: \.offset) { index, row in
                            if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                            RowView(item: RowItem(row.label, sub: row.sub))
                        }
                    }
                }
                Panel {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(HeartAlertWords.about, id: \.title) { part in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(part.title).font(Theme.font(15, weight: .semibold))
                                Text(part.text).font(Theme.font(14)).foregroundStyle(Theme.text2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                Button(HeartAlertWords.openHealth) {
                    guard let url = URL(string: "x-apple-health://") else { failed = true; return }
                    openURL(url) { opened in failed = !opened }
                }
                .buttonStyle(.borderedProminent).foregroundStyle(Theme.page)
                .tint(Theme.accent)
                .frame(maxWidth: .infinity)
                if failed {
                    Text(HeartAlertWords.healthFailed).font(Theme.font(14)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 16)
        }
        .background(Theme.page.ignoresSafeArea())
        .navigationTitle(HeartAlertWords.pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: onDone) }
            }
        }
    }
}

/// The line under a Recovery score that opens What this is; nothing on a day without an alert.
struct HeartAlertLine: View {
    let title: String
    let sub: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "heart").font(Theme.font(14)).foregroundStyle(Theme.text2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.font(14))
                    if let sub { Text(sub).font(Theme.font(13)).foregroundStyle(Theme.text2) }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Explains heart alerts from Apple Watch")
    }
}
