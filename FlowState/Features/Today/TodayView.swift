import SwiftUI

/// Today, or an earlier day: one sentence, a way back after a break from logging, a reminder when there
/// is one, the morning's weight, the three scores, what is next or done, food with the usual meal, the
/// week and the Watch's values.
struct TodayView: View {
    private enum Page: Hashable { case settings, week, notifications }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    @Environment(\.tabStarts) private var starts
    @Environment(\.openLifts) private var openLifts
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: TodayModel?
    /// Nil while today is shown.
    @State private var chosenDay: Day?
    @State private var addingFood = false
    @State private var connecting = false
    @State private var starting = false
    @State private var weight: MorningWeight?
    @State private var usual: UsualMeal?
    @State private var filling: MealSlot?
    @State private var toast: UndoToast?
    /// Found when Today opens, not after each write, so a line the card logged ticks until the next time.
    @State private var back: WayBack?
    @State private var backWeight: MorningWeight?
    @State private var backFood: [FoodEntry]?
    @State private var backReading: WeightReading?
    @State private var reminder: Reminder? = ReminderAlerts.current()
    @State private var reminding = DemoMode.page == "reminder-sheet"
    @State private var lastNight: LastNightTags?
    @State private var felt: FeltLine?
    @State private var heartAlerts: [HeartAlert]?
    @State private var problemNote: ProblemReport?
    @State private var news: [String] = []
    /// A notification was sent since the page was last opened.
    @State private var unread = false
    /// The night whose card stays open after a tap, until Today opens again.
    @State private var keptNight: Day?

    private var day: Day { chosenDay ?? Day(.now) }
    private var units: Units { data.preferences.units }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        DayControl(day: $chosenDay.orToday, history: sync.history, weekday: data.preferences.weekday)
                        if let model {
                            content(model)
                        } else {
                            ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                        }
                        if let error = data.error {
                            Text(error).font(.caption).foregroundStyle(Theme.red)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.immediately)
                .task { await DemoMode.scrollToMarker(proxy) }
            }
            .tabPage()
            .undoToast($toast)
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { path.append(Page.notifications) } label: {
                        Image(systemName: unread ? "bell.badge" : "bell")
                            .symbolRenderingMode(unread ? .palette : .monochrome)
                            .foregroundStyle(Theme.accent, Theme.text)
                    }
                    .accessibilityLabel(unread ? "Notifications, new" : "Notifications")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { path.append(Page.settings) } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .settings: SettingsView(sync: sync, data: data)
                case .week: WeekView(sync: sync, data: data)
                case .notifications: NotificationsView()
                }
            }
            .navigationDestination(for: ScoreSummary.Kind.self) { kind in
                switch kind {
                case .recovery: RecoveryView(sync: sync, data: data, day: $chosenDay.orToday)
                case .strain: StrainView(sync: sync, data: data, day: $chosenDay.orToday)
                case .sleep: SleepView(sync: sync, data: data, day: $chosenDay.orToday)
                }
            }
            .sheet(isPresented: $addingFood) {
                FoodAddView(data: data, day: day, start: .search,
                            slot: chosenDay == nil ? FoodPicker.slot(at: .now) : nil,
                            left: FoodForm.left(goal: model?.food.goal, eaten: model?.food.eaten ?? Nutrients()))
            }
            .sheet(isPresented: Binding(get: { filling != nil }, set: { if !$0 { filling = nil } })) {
                if let filling {
                    NavigationStack {
                        MealFillView(data: data, slot: filling, day: Day(DemoMode.now)) { made in
                            self.filling = nil
                            logged(made, slot: filling)
                        }
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { self.filling = nil } } }
                    }
                }
            }
            .sheet(isPresented: $reminding) {
                if let reminder {
                    ReminderView(reminder: reminder, data: data) { reminding = false }
                        .presentationDetents([.medium, .large])
                }
            }
            .onChange(of: AutoBackup.shared.state?.failure) { reload() }
            .onChange(of: reminding) { if !reminding { reminder = ReminderAlerts.current() } }
            .demoPage("settings") { SettingsView(sync: sync, data: data) }
            .demoPage("notifications") { NotificationsView() }
            .demoPage("backup") { SettingsView(sync: sync, data: data) }
            .demoPage("backup-password") { SettingsView(sync: sync, data: data) }
            .demoPage("problems") { SettingsView(sync: sync, data: data) }
            .demoPage("spreadsheet") { SettingsView(sync: sync, data: data) }
            .demoPage("meal-fill") { MealFillView(data: data, slot: .breakfast, day: Day(DemoMode.now)) { _ in } }
            .demoPage("siri-card") {
                if let usual {
                    MealCard(title: "\(usual.title)?", names: usual.names, energy: usual.nutrients.energy.map { units.energyText($0) },
                             energyName: units.energyName,
                             note: ShortcutWords.leftAfter(usual.nutrients, left: data.left(on: day), units: units))
                }
            }
            .demoPage("siri-food") { spokenMeal }
            .demoPage("week") { WeekView(sync: sync, data: data) }
            .demoPage("recovery") { RecoveryView(sync: sync, data: data, day: $chosenDay.orToday) }
            .demoPage("strain") { StrainView(sync: sync, data: data, day: $chosenDay.orToday) }
            .demoPage("sleep") { SleepView(sync: sync, data: data, day: $chosenDay.orToday) }
            .demoPage("heart-alerts") { HeartAlertView(day: day, alerts: heartAlerts ?? []) }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .onChange(of: starts) { chosenDay = nil }
            .navigationDestination(for: TagsRoute.self) { _ in TagsView(sync: sync, data: data) }
            .onChange(of: LaunchRequest.shared.onScreen, initial: true) { logAsked() }
            // The words turn from the plan to the day behind you, so they are made again on return.
            .onChange(of: scenePhase) {
                guard scenePhase == .active else { return }
                reload()
                findWayBack()
            }
            .task(id: DayLoad(day: day, revision: sync.revision, writes: data.revision)) { reload() }
            .onAppear {
                if DemoMode.page == "past" { chosenDay = Day(.now).adding(days: -2) }
                findWayBack()
            }
        }
    }

    /// The demo's spoken meal, as Siri's card shows it.
    @ViewBuilder
    private var spokenMeal: some View {
        let choices = data.foodChoices(on: day, slot: .breakfast)
        if let reading = MealSentence.read("Two eggs, 200 grams of yogurt and a banana", choices, always: true) {
            MealCard(title: ShortcutWords.logTitle(.breakfast), lines: ShortcutWords.lines(reading, units: units), names: "",
                     energy: reading.total.energy.map { units.energyText($0) }, energyName: units.energyName,
                     note: ShortcutWords.leftAfter(reading.total, left: data.left(on: day), units: units))
        }
    }

    private func reload() {
        if !reminding { reminder = ReminderAlerts.current() }
        unread = DemoMode.isOn ? DemoMode.page == "notifications-new" : SentNotifications.standard()?.hasUnread() ?? false
        weight = MorningWeight.current(data.weighIns(), preferred: data.preferences.massUnit, now: DemoMode.now)
        usual = data.usualMeal(now: DemoMode.now)
        model = data.today(sync: sync, day: day, now: DemoMode.now)
        if let model, !DemoMode.isOn, let message = WidgetShare.write(model) { data.report(message) }
        lastNight = LastNightTags.make(day: day, logs: data.tagLogs(endingOn: day, days: 1), history: ScoreHistory(sync.history),
                                       own: data.preferences.ownTags ?? [])
        let inputs = ScoreHistory(sync.history)[day]
        felt = FeltLine.make(inputs?.moods)
        heartAlerts = inputs?.heartAlerts
        problemNote = findProblemNote()
        news = findNews()
    }

    /// What the update brought; the demo's "whats-new" pages show the jump from build 16.
    private func findNews() -> [String] {
        guard DemoMode.isOn else { return WhatsNew.pending(current: Bundle.main.build) }
        return DemoMode.page?.hasPrefix("whats-new") == true ? WhatsNew.lines(current: Bundle.main.build ?? 0, seen: 16) : []
    }

    /// The report's JSON to share; none in demo mode.
    private func problemFile(_ report: ProblemReport) -> URL? {
        guard !DemoMode.isOn else { return nil }
        do { return try ProblemLog.standard().file(report) } catch { return nil }
    }

    /// The crash Today's note is about; the demo's "problem-note" page makes one up.
    private func findProblemNote() -> ProblemReport? {
        if DemoMode.isOn {
            return DemoMode.page == "problem-note" ? DemoData.problems(now: DemoMode.now).first : nil
        }
        do {
            return ProblemLog.noteReport(try ProblemLog.standard().all(), dismissed: ProblemLog.noteDismissed(), now: .now)
        } catch {
            data.report("Problem reports couldn't be read: \(error.localizedDescription)")
            return nil
        }
    }

    /// The card's way back, found again each time Today opens; the demo's "way-back" page makes one up.
    private func findWayBack() {
        let now = DemoMode.now, today = Day(now)
        backFood = nil
        backReading = nil
        if DemoMode.page == "way-back" {
            back = WayBack(lastFood: today.adding(days: -5), lastWeighIn: today.adding(days: -9),
                           meal: data.usualMeal(before: today, now: now))
        } else {
            back = data.wayBack(now: now)
        }
        backWeight = back?.lastWeighIn == nil ? nil : MorningWeight.latest(data.weighIns(), preferred: data.preferences.massUnit)
    }

    @ViewBuilder
    private func content(_ model: TodayModel) -> some View {
        if model.isToday && (HealthProbe.shared.isUnasked || DemoMode.isEmpty) { connectHealth }
        if model.isToday, HealthProbe.shared.hasNewTypes, !HealthProbe.shared.isUnasked {
            NoteRow(title: "Apple Health can share more", sub: "FlowState reads more than when you last chose, such as the moods you log in Health. Tap to choose.") {
                Task { if let message = await HealthProbe.shared.requestAccess() { data.report(message) } }
            }
        }
        if model.isToday, let problemNote {
            ProblemNoteCard(report: problemNote, file: problemFile(problemNote)) {
                ProblemLog.dismissNote()
                self.problemNote = nil
            }
        }
        if model.isToday, !news.isEmpty {
            WhatsNewRow(lines: news, version: Bundle.main.version) {
                if !DemoMode.isOn { WhatsNew.dismiss(current: Bundle.main.build) }
                news = []
            }
        }
        sentence(model.sentence)
        if model.isToday, data.preferences.isResting {
            linkRow("Rest mode is on", sub: "Streaks are paused. Turn it off on your week.", symbol: "bed.double")
        }
        if model.isToday, let back {
            WayBackCard(back: back, weight: backWeight, units: units, loggedFood: backFood, savedWeight: backReading,
                        logMeal: { log($0, fromCard: true) }, addFood: { addingFood = true },
                        saveWeight: { weighIn($0, $1, fromCard: true) }, hide: hideWayBack)
        }
        if model.isToday, let reminder {
            NoteRow(title: reminder.title, sub: reminder.sub) { reminding = true }
        }
        // While the card offers a weigh-in or food, it carries them.
        if model.isToday, let weight, back?.lastWeighIn == nil {
            MorningWeightPanel(weight: weight) { weighIn($0, weight.unit) }
        }
        if model.isToday, !model.vitals.isEmpty {
            NavigationLink(value: ScoreSummary.Kind.recovery) {
                NoteLabel(title: "\(model.vitals.count) vitals outside your range", sub: TodayModel.vitalsWords(model.vitals))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Recovery")
        }
        if let lastNight, LastNightTags.isShown(lastNight, today: Day(DemoMode.now), now: DemoMode.now, kept: keptNight == lastNight.day) {
            LastNightCard(data: data, tags: lastNight, isToday: model.isToday, toast: $toast) { keptNight = lastNight.day }
        }
        scores(model, alerts: heartAlerts)
        if let felt { RowsPanel(nil, items: [RowItem("Felt", sub: felt.sub, value: felt.value)]) }
        if let plan = model.plan { TodayPlanPanel(plan: plan).id("plan") }
        if !model.planned.isEmpty {
            Panel("Week plan", trailing: "from Settings") {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(model.planned, id: \.self) { Text($0).font(Theme.font(15)).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
        if let bedtime = model.bedtime { BedtimeCard(bedtime: bedtime) { data.report($0) } }
        if !model.learning.isEmpty { learning(model) }
        if model.leadsWithNext, let next = model.next { nextPanel(next) }
        food(model)
        if !model.done.isEmpty { done(model) }
        if !model.leadsWithNext, let next = model.next { nextPanel(next) }
        if model.isToday, WeekReview.isOnToday(model.day, weekday: data.preferences.weekday) {
            linkRow("Last week in review", sub: "Scores, training, food and weight beside the week before", symbol: "calendar")
        }
        if let week = model.week { weekRow(week) }
        watch(model)
    }

    /// Offered until Health has been asked once; iOS then shows its own sheet.
    private var connectHealth: some View {
        Panel("Start here", footer: "Next, Apple asks what FlowState may read and save. Your health data stays on this phone.") {
            Text("FlowState gets your heart rate, sleep and workouts from Apple Health.")
                .font(Theme.font(15))
                .fixedSize(horizontal: false, vertical: true)
            Button {
                connecting = true
                Task {
                    if let message = await HealthProbe.shared.requestAccess() { data.report(message) }
                    connecting = false
                }
            } label: {
                Label("Connect Apple Health", systemImage: "heart").font(Theme.font(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
            .disabled(connecting)
            .padding(.top, 14)
        }
    }

    private func nextPanel(_ next: TodayNext) -> some View {
        Panel("Next") {
            Text(next.split.name).font(Theme.font(20, weight: .semibold))
            Text(next.detail).font(Theme.font(13.5)).foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            Button { start(next.split) } label: {
                Text("Start session").font(Theme.font(16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Capsule().fill(Theme.accent))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.black)
            .disabled(starting)
            .padding(.top, 14)
        }
    }

    private func start(_ split: LiftSplit) {
        starting = true
        Task {
            if await data.startSession(split) { openLifts() }
            starting = false
        }
    }

    private func food(_ model: TodayModel) -> some View {
        let food = model.food
        let line = food.entryCount > 0 || model.isToday ? FuelLine.make(food, isToday: model.isToday, units: units) : nil
        return Panel("Food", footer: line?.note.isEmpty == false ? line?.note : nil) {
            if let headline = model.foodHeadline {
                headline.parts.reduce(Text("")) { text, part in
                    let piece = part.isStrong ? Text(part.text).fontWeight(.bold).foregroundStyle(Theme.text)
                        : Text(part.text).foregroundStyle(Theme.text2)
                    return Text("\(text)\(piece)")
                }
                .font(Theme.font(17))
                .fixedSize(horizontal: false, vertical: true)
                if food.goal?.energy == nil && model.isToday {
                    Text("Set a daily goal on the Food tab.").font(Theme.font(12.5)).foregroundStyle(Theme.text2).padding(.top, 2)
                }
            } else {
                Text(model.isToday ? "Nothing logged yet today. Log what you eat and your calories and protein add up here."
                     : "No food logged this day.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let line { FuelLineView(line: line).padding(.top, 12) }
            if let plan = line?.plan {
                Text(plan).font(Theme.font(13)).foregroundStyle(Theme.text2).padding(.top, 8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.isToday, let bank = FoodToday.bankLine(food, units: units) {
                Text(bank).font(Theme.font(13)).foregroundStyle(Theme.text2).padding(.top, 8)
            }
            if model.isToday, let usual, back?.lastFood == nil {
                Rectangle().fill(Theme.line).frame(height: 1).padding(.top, 14)
                AddRow(item: RowItem(usual.title, sub: usual.names, value: usual.nutrients.energy.map { units.energyText($0) },
                                     unit: units.energyName),
                       name: "Log your \(usual.title.lowercased())", open: { filling = usual.slot }) { log(usual) }
                    .padding(.bottom, -10)
            }
            Button { addingFood = true } label: {
                Label("Log food", systemImage: "plus").font(Theme.font(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Capsule().fill(Theme.accent.opacity(0.14)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
            .padding(.top, 14)
        }
    }

    /// The icon's "Log usual breakfast"; once that meal is logged, the food sheet instead.
    private func logAsked() {
        guard case .usualMeal(let slot) = LaunchRequest.shared.onScreen else { return }
        LaunchRequest.shared.onScreen = nil
        chosenDay = nil
        if let meal = data.usualMeal(slot, now: DemoMode.now) { log(meal) } else { addingFood = true }
    }

    private func log(_ meal: UsualMeal, fromCard: Bool = false) {
        guard let made = data.log(meal, on: Day(DemoMode.now), now: DemoMode.now) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        logged(made, slot: meal.slot, fromCard: fromCard)
    }

    /// The Undo toast for a meal just logged.
    private func logged(_ made: [FoodEntry], slot: MealSlot, fromCard: Bool = false) {
        if fromCard { backFood = made }
        let text = FoodModel.toast("\(slot.title) logged", NutrientTotals(made.map(\.nutrients)).total, units: units)
        toast = UndoToast(text: text) { [data] in
            guard data.delete(made) else { return false }
            if fromCard { backFood = nil }
            return true
        }
    }

    private func weighIn(_ value: Double, _ unit: MassUnit, fromCard: Bool = false) {
        guard let reading = data.weigh(value, unit, at: DemoMode.now) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        if fromCard { backReading = reading }
        toast = UndoToast(text: "\(BodyModel.weight(reading.kilograms, unit)) \(unit.rawValue) saved") { [data] in
            guard data.deleteWeight(reading.id) else { return false }
            if fromCard { backReading = nil }
            return true
        }
    }

    /// Not now: hidden for a week, with Undo.
    private func hideWayBack() {
        let shown = back, before = data.preferences.wayBackHiddenUntil
        guard data.setPreferences({ $0.wayBackHiddenUntil = Day(DemoMode.now).adding(days: WayBack.quietDays) }) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        back = nil
        toast = UndoToast(text: "Hidden for \(WayBack.quietDays) days") { [data] in
            guard data.setPreferences({ $0.wayBackHiddenUntil = before }) else { return false }
            back = shown
            return true
        }
    }

    /// A row that opens the week page.
    private func linkRow(_ title: String, sub: String, symbol: String) -> some View {
        NavigationLink(value: Page.week) {
            Panel(flush: true) {
                HStack(spacing: 12) {
                    Image(systemName: symbol).font(Theme.font(17)).foregroundStyle(Theme.accent).accessibilityHidden(true)
                    RowView(item: RowItem(
                        title, sub: sub,
                        viz: AnyView(Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2))
                    ))
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens your week")
    }

    private func weekRow(_ text: String) -> some View {
        NavigationLink(value: Page.week) {
            Panel(flush: true) {
                RowView(item: RowItem(
                    "This week", sub: text,
                    viz: AnyView(Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2))
                ))
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens your streaks and records")
    }
}
