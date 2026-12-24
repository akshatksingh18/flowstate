import SwiftUI

/// What Today's reminder opens: the backup's button, or the folder's once automatic backup stopped,
/// and putting it off a day. Notifications are asked for the first time it opens.
struct ReminderView: View {
    let reminder: Reminder
    let data: ScreenData
    /// The backup was saved or the reminder put off.
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false
    @State private var picking = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(text).font(Theme.font(15)).fixedSize(horizontal: false, vertical: true)
                    Button { if reminder == .backupStopped { picking = true } else { exporting = true } } label: {
                        Text(reminder == .backupStopped ? "Choose the folder again" : "Back up now").font(Theme.font(16, weight: .semibold))
                            .foregroundStyle(Theme.page)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(Capsule().fill(Theme.accent))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    if reminder == .backupStopped {
                        Button { exporting = true } label: {
                            Text("Back up by hand").font(Theme.font(15)).foregroundStyle(Theme.accent)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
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
            .backupFolderPicker(isPresented: $picking, onFailure: { data.report($0) }, onPick: restart)
            .navigationTitle(reminder.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .backupExport(isPresented: $exporting, data: data, onSaved: onDone)
        .task { if let message = await ReminderAlerts.allow() { data.report(message) } }
    }

    private func restart(_ folder: AutoBackupFolder.Choice) {
        Task {
            if let failure = await AutoBackup.shared.move(to: folder, AppStore.container) {
                data.report(failure)
            } else {
                Haptics.saved()
                onDone()
            }
        }
    }

    private var text: String {
        let backup = "Opens the same export as Settings: a file with your password, saved to Files."
        switch reminder {
        case .backup: return backup
        case .backupStopped:
            let why = AutoBackup.shared.state?.failure ?? "The last one failed."
            return "\(why) Your records are safe on this phone; only the automatic copy stopped."
        case .installEnds: return "Renew the install with IPA Installer and your records stay. A backup first keeps them safe either way. \(backup)"
        }
    }
}
