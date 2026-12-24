import SwiftUI

/// The restore's password and its warning; the button is the confirmation.
struct RestorePasswordView: View {
    let file: Data?
    @State private var preview: Backup.RestoreSummary?
    @State private var issue: String?
    @State private var checking = false
    let working: Bool
    let error: String?
    let onCancel: () -> Void
    let onRestore: (String) -> Void

    @State private var password = ""

    var body: some View {
        Form {
            Section {
                SecureField("Backup password", text: $password).textContentType(.password)
            } footer: {
                Text("Everything on this iPhone is replaced by the backup: food, notes, lifts, body, goals and settings. A wrong password changes nothing.")
                    .foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)
            .disabled(checking || working)
            .onChange(of: password) { preview = nil; issue = nil }
            Section {
                if let preview {
                    Text("Created " + Format.stamp(preview.createdAt))
                    Text("\(preview.records) records · \(preview.dailySummaries) daily summaries")
                    if let newest = preview.newest { Text("Latest saved change " + Format.stamp(newest)) }
                    Text("To keep your current data, cancel and export an encrypted backup first.")
                } else {
                    Button(checking ? "Checking…" : "Preview backup") {
                        guard let file else { return }
                        let key = password
                        checking = true
                        Task {
                            do {
                                let info = try await Task.detached { try Backup.preview(file, passphrase: key) }.value
                                if key == password { preview = info; issue = nil }
                            } catch { issue = Backup.message(error) }
                            checking = false
                        }
                    }.disabled(checking || password.isEmpty)
                }
                if let issue { Text(issue).foregroundStyle(Theme.red) }
                Button(role: .destructive) { onRestore(password) } label: {
                    HStack {
                        Text("Replace everything")
                        if working { Spacer(); ProgressView() }
                    }
                    .foregroundStyle(password.isEmpty || working || preview == nil ? Theme.text2 : Theme.red)
                }
                .disabled(password.isEmpty || working || preview == nil)
            }
            .listRowBackground(Theme.surface)
            if let error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle("Restore backup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel).disabled(working) }
        }
    }
}
