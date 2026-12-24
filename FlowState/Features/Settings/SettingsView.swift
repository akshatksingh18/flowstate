import SwiftUI

/// Settings, opened from Today's gear: the week and goals, units, what goes to Apple Health,
/// the barcode lookup, vibration, the Face ID lock, the encrypted backup and spreadsheet export, shortcuts,
/// and this install's signing and diagnostics.
struct SettingsView: View {
    private enum Sheet: String, Identifiable {
        case goal, autoBackup, restorePassword, diagnostics, spreadsheet, problems, whoopFoods, report
        var id: String { rawValue }
    }

    let sync: HealthSync
    let data: ScreenData
    var initialGroup: SettingsGroup? = nil
    @State private var lastFood: Day?
    @State private var lastTraining: Day?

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
    @State private var search = ""
    @State private var opened: SettingsGroup? = DemoMode.scroll == .marker("units") ? .units :
        DemoMode.scroll == .marker("privacy") ? .privacy : DemoMode.scroll == .marker("backup") ? .backup : nil

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    let groups = SettingsGroup.matching(search)
                    if groups.isEmpty { ContentUnavailableView.search(text: search) }
                    ForEach(groups) { group in
                        SettingsGroupRow(group: group, open: opened == group, warning: warning(group)) {
                            opened = opened == group ? nil : group
                            if opened != nil {
                                Task { @MainActor in
                                    await Task.yield()
                                    proxy.scrollTo(group.id, anchor: .top)
                                }
                            }
                        }.id(group.id)
                        if opened == group {
                            VStack(alignment: .leading, spacing: 16) { controls(group) }.padding(.bottom)
                        }
                        Hairline()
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
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find a setting")
        .onChange(of: search) {
            let matches = SettingsGroup.matching(search)
            opened = matches.count == 1 ? matches.first : nil
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task { if let initialGroup { opened = initialGroup } }
        .task(id: data.revision) { goal = data.goal(on: Day(.now)) }
        .task(id: "\(opened?.rawValue ?? "")-\(data.revision)-\(sync.revision)") {
            guard opened == .status else { return }
            lastFood = data.foodDays().max()
            let lifts = data.lifts().finished.map { Day($0.startedAt) }
            let treadmill = data.treadmillSessions().filter { !$0.isActive }.map { Day($0.startedAt) }
            let workouts = sync.history.filter { !$0.workouts.isEmpty }.map(\.day)
            lastTraining = (lifts + treadmill + workouts).max()
        }
        .task(id: sheet) { loadProblemReports() }
        .onChange(of: barcodeLookup) { _, allowed in OpenFoodFacts.setAllowed(allowed) }
        .sheet(item: $sheet) { sheet in
            if sheet == .diagnostics {
                ProbeView(probe: HealthProbe.shared, sync: sync, storeError: AppStore.error)
            } else if sheet == .autoBackup {
                AutoBackupView(data: data)
            } else if sheet == .report {
                HealthReportView(data: data, sync: sync)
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
                    case .restorePassword, .autoBackup, .diagnostics, .spreadsheet, .problems, .whoopFoods, .report:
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

    private func warning(_ group: SettingsGroup) -> String? {
        if group == .backup, automatic?.failure != nil { return "Check automatic backup" }
        if group == .status, let left = profile?.daysLeft(now: .now), left <= 2 { return SettingsModel.signingSub(daysLeft: left) }
        return nil
    }

    @ViewBuilder private func controls(_ group: SettingsGroup) -> some View {
        switch group {
        case .display:
            DisplayPreferences(data: data)
            Panel { SettingsDayPicker(data: data) }
        case .plan:
            ScheduleButton(data: data)
            weekAndGoals
            WeekPlanPanel(data: data)
        case .units:
            units.id("units")
            feel
            shortcuts
        case .privacy:
            health
            privacy.id("privacy")
            foodLookup
        case .reminders: reminders
        case .backup: backup.id("backup")
        case .status:
            Panel("Latest records", footer: "A sync can finish without readings. Check Health access if expected data is missing.", flush: true) {
                let today = Day(DemoMode.now)
                let sleep = sync.history.filter { $0.sleep != nil }.map(\.day).max()
                let stale = sync.lastSync.map { Date.now.timeIntervalSince($0) > 48 * 3600 } ?? false
                let last = sync.lastSync.map { Format.stamp($0) } ?? "No completed sync"
                RowView(item: RowItem("Apple Health", sub: sync.isSyncing ? "Syncing…" : (stale ? "Last sync over 48 hours ago · " : "") + last))
                Hairline()
                RowView(item: RowItem("Sleep", sub: sleep == today ? "Last night available" : SettingsModel.recency(sleep, today: today)))
                Hairline()
                RowView(item: RowItem("Workout history", sub: SettingsModel.recency(lastTraining, today: today)))
                if !data.preferences.gentle {
                    Hairline()
                    let partial = lastFood.map { data.preferences.partial($0) } ?? false
                    RowView(item: RowItem("Food diary", sub: SettingsModel.recency(lastFood, today: today) + (partial ? " · Partial" : "")))
                }
                if stale && !sync.isSyncing {
                    Button("Sync now") { Task { await sync.sync(reason: "App status") } }
                }
                Hairline()
                let latest = [lastExport, automatic?.last].compactMap { $0 }.max()
                RowView(item: RowItem("Encrypted backup", sub: automatic?.failure == nil ? (latest.map { Format.stamp($0) } ?? "No backup recorded") : "Automatic backup stopped · Check Backup and transfer"))
            }
            install
        }
    }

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
            LinkRow(item: RowItem("Export health trends", sub: "Preview, copy or save a text report")) {
                notice = nil
                sheet = .report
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
