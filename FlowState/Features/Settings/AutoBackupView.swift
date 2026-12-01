import SwiftUI
import UniformTypeIdentifiers

/// Automatic backup's sheet. Off: where the backup goes, then its password. On: how it is going,
/// another folder, or turning it off.
struct AutoBackupView: View {
    let data: ScreenData

    @Environment(\.dismiss) private var dismiss
    @State private var backup = AutoBackup.shared
    @State private var folder: AutoBackupFolder.Choice? = DemoMode.page == "backup-password"
        ? AutoBackupFolder.Choice(place: "iCloud Drive", bookmark: Data()) : nil
    @State private var picking = false
    @State private var password = ""
    @State private var again = ""
    @State private var problem: String?
    /// The first backup is being made; the setup stays up until it ends.
    @State private var starting = false
    @State private var turningOff = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let state = backup.state, !starting {
                        on(state)
                    } else if let folder {
                        secret(folder)
                    } else {
                        place
                    }
                    if let problem {
                        Text(problem).font(Theme.font(13)).foregroundStyle(Theme.red).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle(folder == nil ? "Automatic backup" : "Backup password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.disabled(starting) }
            }
        }
        .interactiveDismissDisabled(starting)
        .backupFolderPicker(isPresented: $picking, onFailure: { problem = $0 }, onPick: picked)
        .confirmationDialog("Turn off automatic backup?", isPresented: $turningOff, titleVisibility: .visible) {
            Button("Turn off", role: .destructive) {
                problem = backup.turnOff()
                if problem == nil { dismiss() }
            }
        } message: {
            Text("The backups already made stay in their folder.")
        }
    }

    // MARK: Off

    @ViewBuilder
    private var place: some View {
        lead("1 of 2. Choose where the backup goes. It's an encrypted file either way.")
        Panel(flush: true) {
            choice("iCloud Drive", "Safe if you lose the phone. The encrypted file goes to your iCloud.")
            Rectangle().fill(Theme.line).frame(height: 1)
            choice("On My iPhone", "Sends nothing. Lost with the phone, kept if the app is deleted.")
        }
        lead("Next, iOS shows its own folder picker. Open the place you chose, pick or make a folder, then tap Open.")
    }

    private func choice(_ label: String, _ sub: String) -> some View {
        Button { picking = true } label: {
            HStack(spacing: 10) {
                RowView(item: RowItem(label, sub: sub))
                Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func secret(_ folder: AutoBackupFolder.Choice) -> some View {
        let wrong = SettingsModel.passwordProblem(password, confirm: again)
        lead("2 of 2. You need it to restore, on this phone or a new one. FlowState can't recover it.")
        Panel(footer: password.isEmpty ? "Goes to \(folder.place)" : wrong ?? "Goes to \(folder.place)", flush: true) {
            SecureField("Password", text: $password).textContentType(.newPassword).frame(minHeight: 48)
            Rectangle().fill(Theme.line).frame(height: 1)
            SecureField("Again", text: $again).textContentType(.newPassword).frame(minHeight: 48)
        }
        main(starting ? "Backing up…" : "Turn on and back up now", ready: wrong == nil && !starting) { start(folder) }
    }

    private func start(_ folder: AutoBackupFolder.Choice) {
        starting = true
        problem = nil
        Task {
            problem = await backup.turnOn(folder, password: password, AppStore.container)
            starting = false
            if problem == nil {
                Haptics.saved()
                dismiss()
            } else {
                Haptics.refused()
            }
        }
    }

    // MARK: On

    @ViewBuilder
    private func on(_ state: AutoBackupState) -> some View {
        Panel(footer: "Made when you open FlowState, at most once a day and only after a change. The newest \(AutoBackupState.keeps) are kept.",
              flush: true) {
            RowView(item: RowItem("Goes to", sub: SettingsModel.autoBackupSub(state), value: state.place))
        }
        main(backup.isRunning ? "Backing up…" : "Back up now", ready: !backup.isRunning) {
            Task {
                await backup.run(AppStore.container, always: true)
                if backup.state?.failure == nil { Haptics.saved() } else { Haptics.refused() }
            }
        }
        link("Choose another folder", color: Theme.accent) { picking = true }
        link("Turn off", color: Theme.red) { turningOff = true }
    }

    private func picked(_ choice: AutoBackupFolder.Choice) {
        problem = nil
        if backup.state == nil {
            folder = choice
        } else {
            Task { problem = await backup.move(to: choice, AppStore.container) }
        }
    }

    // MARK: Parts

    private func lead(_ text: String) -> some View {
        Text(text).font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
    }

    private func main(_ title: String, ready: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(Theme.font(16, weight: .semibold)).foregroundStyle(ready ? Color.black : Theme.text2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(ready ? Theme.accent : Theme.track))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!ready)
    }

    private func link(_ title: String, color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(Theme.font(15)).foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// iOS's folder picker for automatic backups, in Settings' sheet and the reminder.
    func backupFolderPicker(isPresented: Binding<Bool>, onFailure: @escaping (String) -> Void,
                            onPick: @escaping (AutoBackupFolder.Choice) -> Void) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: [.folder]) { result in
            do {
                onPick(try AutoBackupFolder.choose(try result.get()))
            } catch {
                onFailure("That folder can't be used: \(error.localizedDescription)")
            }
        }
    }
}
