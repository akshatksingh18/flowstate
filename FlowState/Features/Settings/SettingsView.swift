import SwiftUI

/// Settings, opened from Today's gear: the week and goals, units, what goes to Apple Health,
/// the barcode lookup, vibration, the Face ID lock, the encrypted backup and spreadsheet export, shortcuts,
/// and this install's signing and diagnostics.
struct SettingsView: View {
    private enum Sheet: String, Identifiable {
        case goal, autoBackup, restorePassword, diagnostics, spreadsheet, problems, whoopFoods
        var id: String { rawValue }
    }

    let sync: HealthSync
    let data: ScreenData

    @AppStorage(LiftSummaryView.saveToHealthKey) private var saveLifts = false
    @AppStorage(Haptics.key) private var haptics = true
    @Environment(\.openURL) private var openURL
    @State private var barcodeLookup = OpenFoodFacts.isAllowed()
    @State private var goal: Nutrients?
    @State private var sheet: Sheet? = DemoMode.page?.hasPrefix("backup") == true ? .autoBackup
        : DemoMode.page == "spreadsheet" ? .spreadsheet : DemoMode.page == "problems" ? .problems : nil
    @State private var exporting = false
    @State private var importing = false
    @State private var restoreFile: Data?
    @State private var lastExport = Backup.lastExport()
    @State private var notice: String?
    @State private var problemReports: [ProblemReport] = []
    @State private var working = false
    private let profile = ProvisioningProfile.installed()
    private let lock = AppLock.shared

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    DisplayPreferences(data: data)
                    ScheduleButton(data: data)
                    DetailSection("Goals and schedule", symbol: "calendar") {
                        weekAndGoals
                        WeekPlanPanel(data: data)
                    }
                    DetailSection("Units and controls", symbol: "slider.horizontal.3", expanded: DemoMode.scroll == .marker("units")) {
                        units.id("units")
                        feel
                        shortcuts
                    }
                    DetailSection("Health and privacy", symbol: "heart", expanded: DemoMode.scroll == .marker("privacy")) {
                        health
                        privacy.id("privacy")
                        foodLookup
                    }
                    DetailSection("Reminders", symbol: "bell") { reminders }
                    DetailSection("Backup and app status", symbol: "externaldrive",
                                  expanded: automatic?.failure != nil || DemoMode.scroll == .marker("backup")) {
                        backup.id("backup")
                        install
                    }
                    if let notice { Text(notice).font(.caption).foregroundStyle(Theme.text2) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .task { await DemoMode.scrollToMarker(proxy) }
        }
        .tabPage()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: data.revision) { goal = data.goal(on: Day(.now)) }
        .task(id: sheet) { loadProblemReports() }
        .onChange(of: barcodeLookup) { _, allowed in OpenFoodFacts.setAllowed(allowed) }
        .sheet(item: $sheet) { sheet in
            if sheet == .diagnostics {
                ProbeView(probe: HealthProbe.shared, sync: sync, storeError: AppStore.error)
            } else if sheet == .autoBackup {
                AutoBackupView(data: data)
            } else if sheet == .spreadsheet {
                SpreadsheetView(data: data)
            } else if sheet == .problems {
                ProblemReportsView()
            } else if sheet == .whoopFoods {
                WhoopFoodsView(data: data) { notice = $0 }
            } else {
                NavigationStack {
                    switch sheet {
                    case .goal:
                        GoalEditorView(data: data, current: goal, maintenance: nil) { self.sheet = nil }
                    case .restorePassword, .autoBackup, .diagnostics, .spreadsheet, .problems, .whoopFoods:
                        RestorePasswordView(file: restoreFile, working: working, error: data.error, onCancel: cancelRestore, onRestore: restore)
                    }
                }
            }
        }
        .backupExport(isPresented: $exporting, data: data) {
            lastExport = Backup.lastExport()
            notice = "Backup saved. Keep the password somewhere safe; without it the file can't be opened."
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            switch result {
            case let .success(url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                do {
                    restoreFile = try Data(contentsOf: url)
                    Task {
                        // The password sheet opens once the file picker has gone.
                        try? await Task.sleep(for: .milliseconds(450))
                        sheet = .restorePassword
                    }
                } catch {
                    data.report("That file couldn't be read: \(error.localizedDescription)")
                }
            case let .failure(error):
                data.report("No file was opened: \(error.localizedDescription)")
            }
        }
    }

    // MARK: Sections

    private var weekAndGoals: some View {
        let preferences = data.preferences
        let spread = SettingsModel.spread(preferences.spread)
        let goalText = SettingsModel.goal(goal, units: preferences.units)
        let spreads: [(Preferences.BankSpread, String)] = [(.even, "Spread evenly"), (.whole, "All at once")]
        return Panel("Week and goals", flush: true) {
            ChoiceRow(label: "Week starts on", sub: preferences.gentle ? "For your weekly plan" : "For the calorie bank, Strain and Body",
                      value: SettingsModel.weekdayName(preferences.weekday),
                      options: SettingsModel.weekdays.map { ($0, SettingsModel.weekdayName($0)) },
                      selection: preferences.weekday) { day in data.setPreferences { $0.weekStart = day } }
            Hairline()
            if !preferences.gentle {
                ChoiceRow(label: "Calorie bank", sub: spread.sub, value: spread.value,
                          options: spreads,
                          selection: preferences.spread) { choice in data.setPreferences { $0.bankSpread = choice } }
                Hairline()
                LinkRow(item: RowItem("Calorie and macro goals", sub: goalText.sub, value: goalText.value, unit: goalText.unit)) { sheet = .goal }
                Hairline()
            }
            ChoiceRow(label: "Sleep target", sub: "How long you want to sleep on a normal night",
                      value: Format.hoursMinutes(preferences.sleepTarget),
                      options: SettingsModel.sleepTargets.map { ($0, Format.hoursMinutes(Double($0) * 60)) },
                      selection: Int((preferences.sleepTarget / 60).rounded())) { minutes in
                data.setPreferences { $0.sleepTargetMinutes = minutes }
            }
        }
    }

    private var units: some View {
        let preferences = data.preferences
        let weights: [(String?, String)] = [(nil, "As weighed"), ("kg", "kg"), ("lb", "lb")]
        return Panel("Units", footer: "Only what you see and type changes; saved values convert. Height and age come from Apple Health.",
                     flush: true) {
            ChoiceRow(label: "Weight", sub: "As weighed shows each weigh-in in the unit it was typed in",
                      value: SettingsModel.weightUnit(preferences.massUnit),
                      options: weights,
                      selection: preferences.massUnit?.rawValue) { unit in data.setPreferences { $0.weightUnit = unit } }
            Hairline()
            ChoiceRow(label: "Distance and pace", sub: "Runs, walks, splits and records", value: preferences.units.distanceName,
                      options: Preferences.DistanceUnit.allCases.map { ($0, $0.rawValue) },
                      selection: preferences.units.distance) { unit in data.setPreferences { $0.distanceUnit = unit } }
            Hairline()
            ChoiceRow(label: "Measurements", sub: "Tape sites on Body", value: preferences.length.rawValue,
                      options: Preferences.LengthUnit.allCases.map { ($0, $0.rawValue) },
                      selection: preferences.length) { unit in data.setPreferences { $0.lengthUnit = unit } }
            Hairline()
            ChoiceRow(label: "Energy", sub: "Food, goals and burn", value: preferences.units.energyName,
                      options: Preferences.EnergyUnit.allCases.map { ($0, $0.rawValue) },
                      selection: preferences.units.energy) { unit in data.setPreferences { $0.energyUnit = unit } }
        }
    }

    private var health: some View {
        let preferences = data.preferences
        return Panel("Apple Health", footer: "Turning a switch off keeps what is already in Health; turning it back on writes what was logged meanwhile.",
                     flush: true) {
            LinkRow(item: RowItem("Health access", sub: "Opens the Health app; FlowState's access is under your profile, Apps")) {
                guard let url = URL(string: "x-apple-health://") else { return }
                openURL(url) { opened in
                    if !opened { data.report("The Health app didn't open. Find FlowState in it under your profile, Apps.") }
                }
            }
            Hairline()
            ToggleRow(label: "Write food to Health", sub: SettingsModel.foodWrites(),
                      isOn: Binding(get: { preferences.writesFood }, set: { on in data.setPreferences { $0.writeFoodToHealth = on } }))
            Hairline()
            ToggleRow(label: "Write weight to Health", sub: "Each weigh-in as body mass",
                      isOn: Binding(get: { preferences.writesWeight }, set: { on in data.setPreferences { $0.writeWeightToHealth = on } }))
            Hairline()
            ToggleRow(label: "Save lift sessions as workouts", sub: "Strength workouts in Health, or app only", isOn: $saveLifts)
        }
    }

    private var foodLookup: some View {
        Panel("Food lookup", flush: true) {
            ToggleRow(label: "Barcode lookup", sub: "Open Food Facts; sends only the barcode", isOn: $barcodeLookup)
        }
    }

    private var feel: some View {
        Panel("This app", flush: true) {
            ToggleRow(label: "Vibration", sub: "A tap when something saves or a rest ends", isOn: $haptics)
        }
    }

    /// Reminders that log, off until turned on; turning one on asks for notifications.
    private var reminders: some View {
        let preferences = data.preferences
        let footer = preferences.gentle ? "Meal and weight reminders are paused in Gentle mode."
            : "Meals and weight come only when not logged yet, a while after your usual time. The morning note comes once the night reaches the phone, before noon, and is silent on ordinary nights."
        return Panel("Reminders", footer: footer, flush: true) {
            if !preferences.gentle {
                ToggleRow(label: "Usual meals", sub: "Log breakfast, lunch or dinner from the notification",
                          isOn: reminderBinding(\.mealReminders, on: preferences.remindsMeals))
                Hairline()
                ToggleRow(label: "Morning weigh-in", sub: "Type your weight into the notification",
                          isOn: reminderBinding(\.weightReminder, on: preferences.remindsWeight))
                Hairline()
            }
            ToggleRow(label: "Morning note", sub: "Only when vitals sat outside your range or you slept an hour short",
                      isOn: morningNoteBinding(on: preferences.sendsMorningNote))
        }
    }

    private func morningNoteBinding(on: Bool) -> Binding<Bool> {
        Binding(get: { on }, set: { value in
            guard data.setPreferences({ $0.morningNote = value }), value else { return }
            Task { if let failure = await MorningNoteAlert.allow() { data.report(failure) } }
        })
    }

    private func reminderBinding(_ field: WritableKeyPath<Preferences, Bool?>, on: Bool) -> Binding<Bool> {
        Binding(get: { on }, set: { value in
            guard data.setPreferences({ $0[keyPath: field] = value }) else { return }
            Task {
                if value, let failure = await LogReminders.allow(data) { data.report(failure) } else { await LogReminders.schedule(data) }
            }
        })
    }

    private var privacy: some View {
        Panel("Privacy", flush: true) {
            ToggleRow(label: "Lock with Face ID", sub: "The whole app, after 1 minute away",
                      isOn: Binding(get: { lock.isOn }, set: { on in
                          Task {
                              if let failure = await lock.set(on) { data.report(failure) }
                          }
                      }))
        }
    }

    private var backup: some View {
        Panel("Backup", footer: "The backup is encrypted with your password. A spreadsheet export is not, and can't be restored from.",
              flush: true) {
            LinkRow(item: RowItem("Automatic backup", sub: SettingsModel.autoBackupSub(automatic), value: automatic?.place)) {
                notice = nil
                sheet = .autoBackup
            }
            Hairline()
            LinkRow(item: RowItem("Export encrypted backup", sub: SettingsModel.exportSub(lastExport: lastExport, automatic: automatic != nil))) {
                notice = nil
                exporting = true
            }
            Hairline()
            LinkRow(item: RowItem("Restore from a backup", sub: "Replaces everything on this iPhone")) {
                notice = nil
                importing = true
            }
            Hairline()
            LinkRow(item: RowItem("Import foods from WHOOP", sub: "Your saved foods, from WHOOP's database export")) {
                notice = nil
                sheet = .whoopFoods
            }
            Hairline()
            LinkRow(item: RowItem("Export as spreadsheet", sub: "Food, weights, tape and sets as CSV")) {
                notice = nil
                sheet = .spreadsheet
            }
        }
    }

    private var shortcuts: some View {
        Panel("Shortcuts", footer: "For the Action button: iOS Settings, Action Button, Shortcut.", flush: true) {
            ForEach(ShortcutWords.all.filter { !data.preferences.gentle || !$0.routineLog }, id: \.title) { shortcut in
                RowView(item: RowItem(shortcut.title, sub: shortcut.phrase))
                Hairline()
            }
            RowView(item: RowItem("Long press the app icon", sub: data.preferences.gentle ? "Take a moment or open a session" : "Scan, weight, meal and session"))
        }
    }

    private var automatic: AutoBackupState? { AutoBackup.shared.state }

    private var install: some View {
        let daysLeft = profile?.daysLeft(now: .now)
        let signing = SettingsModel.signing(daysLeft: daysLeft)
        return Panel("This install", flush: true) {
            HStack(spacing: 10) {
                RowView(item: RowItem("Signing", sub: SettingsModel.signingSub(daysLeft: daysLeft), value: signing.value))
                Circle().fill(Theme.color(signing.tone)).frame(width: 8, height: 8)
            }
            Hairline()
            RowView(item: RowItem("Version", value: Bundle.main.versionString))
            Hairline()
            LinkRow(item: RowItem("Diagnostics", sub: "For checking problems: signing and Apple Health")) { sheet = .diagnostics }
            Hairline()
            LinkRow(item: RowItem("Problem reports", sub: "Crashes and freezes on this iPhone", value: ProblemWords.count(problemReports))) {
                sheet = .problems
            }
        }
    }

    private func loadProblemReports() {
        guard !DemoMode.isOn else {
            problemReports = DemoData.problems(now: DemoMode.now)
            return
        }
        do {
            problemReports = try ProblemLog.standard().all()
        } catch {
            notice = "Problem reports couldn't be read: \(error.localizedDescription)"
        }
    }

    // MARK: Backup

    private func restore(_ password: String) {
        guard let file = restoreFile else { return }
        working = true
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            let summary = data.restoreBackup(file, passphrase: password)
            working = false
            guard let summary else { return }
            restoreFile = nil
            sheet = nil
            notice = SettingsModel.restored(summary)
            await sync.sync(reason: "restored a backup", rereading: true)
        }
    }

    private func cancelRestore() {
        restoreFile = nil
        sheet = nil
    }
}

// MARK: Rows

private struct Hairline: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1) }
}

/// A row that opens something, with a chevron.
private struct LinkRow: View {
    let item: RowItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                RowView(item: item)
                Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A row whose value is chosen from a short menu.
private struct ChoiceRow<Value: Hashable>: View {
    let label: String
    let sub: String
    let value: String
    let options: [(Value, String)]
    let selection: Value
    let choose: (Value) -> Void

    var body: some View {
        Menu {
            Picker(label, selection: Binding(get: { selection }, set: choose)) {
                ForEach(options.indices, id: \.self) { index in Text(options[index].1).tag(options[index].0) }
            }
        } label: {
            HStack(spacing: 10) {
                RowView(item: RowItem(label, sub: sub, value: value))
                Image(systemName: "chevron.up.chevron.down").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .foregroundStyle(Theme.text)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ToggleRow: View {
    let label: String
    let sub: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            RowView(item: RowItem(label, sub: sub))
        }
        .tint(Theme.accent)
    }
}

/// The restore's password and its warning; the button is the confirmation.
private struct RestorePasswordView: View {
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
                Text("Everything on this iPhone is replaced by the backup: food, lifts, body, goals and settings. A wrong password changes nothing.")
                    .foregroundStyle(Theme.text2)
            }
            .listRowBackground(Theme.surface)
            .disabled(checking || working)
            .onChange(of: password) { preview = nil; issue = nil }
            Section {
                if let preview {
                    Text("Created " + preview.createdAt.formatted())
                    Text("\(preview.records) records · \(preview.dailySummaries) daily summaries")
                    if let newest = preview.newest { Text("Latest saved change " + newest.formatted()) }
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
