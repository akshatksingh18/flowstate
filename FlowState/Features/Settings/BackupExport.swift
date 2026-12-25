import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// The encrypted export: a password, then where in Files to save it. Settings and the reminder
    /// open the same one. `onSaved` runs once the file is written.
    func backupExport(isPresented: Binding<Bool>, data: ScreenData, onSaved: @escaping () -> Void) -> some View {
        modifier(BackupExport(isPresented: isPresented, data: data, onSaved: onSaved))
    }
}

private struct BackupExport: ViewModifier {
    @Binding var isPresented: Bool
    let data: ScreenData
    let onSaved: () -> Void

    @State private var working = false
    @State private var file: BackupDocument?
    @State private var saving = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    ExportPasswordView(working: working, error: data.error, onCancel: { isPresented = false }, onExport: export)
                }
            }
            .fileExporter(isPresented: $saving, document: file, contentType: .data, defaultFilename: Backup.fileName()) { result in
                file = nil
                switch result {
                case .success:
                    Backup.recordExport()
                    Task { await ReminderAlerts.schedule() }
                    onSaved()
                case let .failure(error):
                    data.report("The backup wasn't saved: \(error.localizedDescription)")
                }
            }
    }

    private func export(_ password: String) {
        working = true
        Task {
            // Lets the sheet show its spinner before the key derivation holds the main thread.
            try? await Task.sleep(for: .milliseconds(80))
            let sealed = data.exportBackup(passphrase: password)
            working = false
            isPresented = false
            guard let sealed else { return }
            file = BackupDocument(data: sealed)
            // The exporter opens once the sheet has gone.
            try? await Task.sleep(for: .milliseconds(450))
            saving = true
        }
    }
}

/// The backup file handed to Files.
struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.data]
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// The export password, typed twice.
private struct ExportPasswordView: View {
    let working: Bool
    let error: String?
    let onCancel: () -> Void
    let onExport: (String) -> Void

    @State private var password = ""
    @State private var confirm = ""

    var body: some View {
        let problem = SettingsModel.passwordProblem(password, confirm: confirm)
        Form {
            Section {
                SecureField("Password", text: $password).textContentType(.newPassword)
                SecureField("Again", text: $confirm).textContentType(.newPassword)
            } footer: {
                Text(password.isEmpty ? "Everything FlowState owns, encrypted. You'll choose where in Files to save it." : problem ?? "Ready.")
                    .foregroundStyle(problem == nil || password.isEmpty ? Theme.text2 : Theme.red)
            }
            .listRowBackground(Theme.surface)
            if working {
                HStack { ProgressView(); Text("Encrypting…").foregroundStyle(Theme.text2) }.listRowBackground(Color.clear)
            }
            if let error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .flowPage()
        .navigationTitle("Export backup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel).disabled(working) }
            ToolbarItem(placement: .confirmationAction) {
                SheetButton("Export", disabled: problem != nil || working) { onExport(password) }
            }
        }
    }
}
