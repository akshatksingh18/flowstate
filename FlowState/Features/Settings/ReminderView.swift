import SwiftUI

/// What Today's reminder opens: the backup's button, and putting it off a day. Notifications are
/// asked for the first time it opens.
struct ReminderView: View {
    let reminder: Reminder
    let data: ScreenData
    /// The backup was saved or the reminder put off.
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(text).font(Theme.font(15)).fixedSize(horizontal: false, vertical: true)
                    Button { exporting = true } label: {
                        Text("Back up now").font(Theme.font(16, weight: .semibold))
                            .foregroundStyle(Theme.page)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(Capsule().fill(Theme.accent))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        Reminder.snooze()
                        onDone()
                    } label: {
                        Text("Remind me tomorrow").font(Theme.font(15)).foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle(reminder.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .backupExport(isPresented: $exporting, data: data, onSaved: onDone)
        .task { if let message = await ReminderAlerts.allow() { data.report(message) } }
    }

    private var text: String {
        let backup = "Opens the same export as Settings: a file with your password, saved to Files."
        switch reminder {
        case .backup: return backup
        case .installEnds: return "Refresh the install with Impactor and your records stay. A backup first keeps them safe either way. \(backup)"
        }
    }
}
