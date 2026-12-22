import SwiftUI

/// The daily overview, quick logging and the next useful action. Earlier days stay retrospective.
struct TodayView: View {
    enum Page: Hashable { case replay, steps, settings, week, notifications, health, journal, bedtime, alerts }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    @Environment(\.tabStarts) private var starts
    @Environment(\.openLifts) var openLifts
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: TodayModel?
    @State var chosenDay: Day? // Nil while today is shown.
    @State var schedule = DemoMode.page == "schedule-preview"
    @State var chooseTask = false
    @State var showDates = DemoMode.page == "day-strip"
    @State var deferredFocus: Day?
    @State var explainingFocus = false
    @State private var reviewMeal = false
    @State var addingFood = false
    @State var weighing = false
    @State var live: LiveSession?
    @State private var connecting = false
    @State private var starting = false
    @State private var weight: MorningWeight?
    @State var usual: UsualMeal?
    @State private var filling: MealSlot?
    @State private var toast: UndoToast?
    /// Found when Today opens, not after each write, so a line the card logged ticks until the next time.
    @State var back: WayBack?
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
    @State private var unread = false
    @State private var keptNight: Day?

    var day: Day { chosenDay ?? Day(.now) }
    private var units: Units { data.preferences.units }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        dateHeader
                        if chosenDay == nil { StatusIntervention(sync: sync, data: data) }
                        if let model {
                            switch DemoMode.page {
                            case "score-details", "watch-readings": health(model)
                            case "journal", "night-tags", "energy-details", "way-back": journal(model)
                            default: overview(model)
                            }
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
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { MomentButton() }
                ToolbarItem(placement: .topBarLeading) { QuickLog(data: data, sync: sync, day: day) }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { path.append(Page.notifications) } label: {
                        Image(systemName: unread ? "bell.badge" : "bell")
                            .symbolRenderingMode(unread ? .palette : .monochrome)
                            .foregroundStyle(Theme.accent, Theme.text)
                    }
                    .accessibilityLabel(unread ? "Notifications, new" : "Notifications")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { path.append(Page.settings) } label: { Image(systemName: "slider.horizontal.3") }
                        .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .replay: DayReplay(data: data, sync: sync, initial: day)
                case .steps: StepDetail(sync: sync, day: day)
                case .health: section("Health") { health($0) }
                case .journal: section("Journal") { journal($0) }
                case .bedtime: section("Tonight") { day in
                    if let bedtime = day.bedtime { BedtimeCard(bedtime: bedtime) { data.report($0) } }
                    else { Text("No upcoming bedtime for this day.") }
                }
                case .alerts: HeartAlertView(day: day, alerts: heartAlerts ?? [])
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
            .onChange(of: AutoBackup.shared.state?.failure) { reload() }
            .onChange(of: reminding) { if !reminding { reminder = ReminderAlerts.current() } }
            .demoPage("replay") { DayReplay(data: data, sync: sync, initial: day) }
            .demoPage("privacy-preview") { VisibilityExamples(quiet: true) }
            .demoPage("settings") { SettingsView(sync: sync, data: data) }
            .demoPage("health-report") { HealthReportView(data: data, sync: sync) }
            .demoPage("report-preview") { HealthReportView(data: data, sync: sync) }
            .demoPage("app-status") { SettingsView(sync: sync, data: data, initialGroup: .status) }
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
            .demoPage("score-source") { ScoreSource(sync: sync, data: data, day: day, metric: .recovery).details }
            .demoPage("recovery") { RecoveryView(sync: sync, data: data, day: $chosenDay.orToday) }
            .demoPage("strain") { StrainView(sync: sync, data: data, day: $chosenDay.orToday) }
            .demoPage("sleep") { SleepView(sync: sync, data: data, day: $chosenDay.orToday) }
            .demoPage("heart-alerts") { HeartAlertView(day: day, alerts: heartAlerts ?? []) }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                reload()
                findWayBack()
            }
            .onChange(of: starts) { chosenDay = nil }
            .navigationDestination(for: TagsRoute.self) { _ in TagsView(sync: sync, data: data) }
            .onChange(of: LaunchRequest.shared.onScreen, initial: true) { logAsked() }
            // The words turn from the plan to the day behind you, so they are made again on return.
            .onChange(of: scenePhase) {
                guard scenePhase == .active else { return }
                reload()
                findWayBack()
            }
            .onAppear {
                if DemoMode.page == "past" { chosenDay = Day(.now).adding(days: -2) }
                findWayBack()
            }
        }
        .task(id: DayLoad(day: day, revision: sync.revision, writes: data.revision)) { reload() }
        .confirmationDialog("Why this?", isPresented: $explainingFocus, titleVisibility: .visible) {
            Button("Later") { deferredFocus = day }
            Button("Show preferences") { path.append(Page.settings) }
        } message: {
            Text("The next step uses your schedule, time of day, completed sessions and usual meals. Rest mode and a low recovery keep lifting out of the suggestion.")
        }
        .confirmationDialog("Pick one thing for today", isPresented: $chooseTask, titleVisibility: .visible) {
            ForEach(Preferences.SingleTask.allCases, id: \.self) { task in
                Button(task.rawValue) { data.setPreferences { $0.simplify(task, on: day) } }
            }
        } message: { Text("Only Today changes. Your regular plan returns tomorrow.") }
        .sheet(isPresented: $schedule) { ScheduleEditor(data: data) }
        .confirmationDialog(usual?.title ?? "Log meal", isPresented: $reviewMeal, titleVisibility: .visible) {
            if let usual { Button("Log meal") { log(usual) } }
            Button("Choose food") { addingFood = true }
        } message: { Text(usual?.names ?? "") }
        .sheet(isPresented: $weighing) {
            WeighInView(data: data, last: data.preferences.quiet ? nil : data.weighIns().max { $0.measuredAt < $1.measuredAt }) { weighing = false }
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $addingFood) {
            FoodAddView(data: data, day: day, start: .search,
                        slot: chosenDay == nil ? FoodPicker.slot(at: .now) : nil,
                        left: data.left(on: day))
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
        live = LiveSession.current(data)
        weight = MorningWeight.current(data.weighIns(), preferred: data.preferences.massUnit, now: DemoMode.now)
        usual = data.usualMeal(now: DemoMode.now)
        model = data.today(sync: sync, day: day, now: DemoMode.now)
        if let model, !DemoMode.isOn, let message = WidgetShare.write(model, quiet: data.preferences.quiet) { data.report(message) }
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

    private func section<Content: View>(_ title: String, @ViewBuilder content: @escaping (TodayModel) -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let model { content(model) }
                if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
            }
            .padding(Theme.gutter)
        }
        .tabPage()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .undoToast($toast)
        .refreshable { await sync.sync(reason: "pulled to refresh") }
    }

    @ViewBuilder
    private func overview(_ model: TodayModel) -> some View {
        let resting = data.preferences.isResting
        let suggested = DayFocus.choose(model, live: live != nil, setup: (DemoMode.isOn ? DemoMode.isEmpty : HealthProbe.shared.isUnasked) && data.preferences.skippedSetup != true,
                                    resting: resting, usual: usual != nil && back?.lastFood == nil)
        let focus = DayFocus.preferred(suggested, preference: data.preferences.openingFocus, model: model, resting: resting)
        if let line = HeartAlertWords.line(heartAlerts, day: model.day) {
            HeartAlertLine(title: line.title, sub: line.sub) { path.append(Page.alerts) }.padding(.horizontal, 10)
        }
        if model.isToday, !model.vitals.isEmpty {
            NavigationLink(value: ScoreSummary.Kind.recovery) {
                NoteLabel(title: "\(model.vitals.count) vitals outside your range", sub: TodayModel.vitalsWords(model.vitals))
            }.buttonStyle(.plain)
        }
        if model.isToday, let reminder { NoteRow(title: reminder.title, sub: reminder.sub) { reminding = true } }
        if data.preferences.gentle {
            gentleDay(model)
        } else {
            dailyPlan(model, focus)
            SideBySide(spacing: 4, from: .xxLarge) {
                destination("Health", "heart", .health)
                destination("Journal", "book", .journal)
                destination("Week", "calendar", .week)
            }
            notices(model).id("notices")
        }
    }

    func destination(_ title: String, _ symbol: String, _ page: Page) -> some View {
        NavigationLink(value: page) {
            HStack(spacing: 7) {
                Image(systemName: symbol).foregroundStyle(Theme.accent)
                Text(title)
            }
            .font(Theme.font(15, weight: .medium))
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    func focusButton(_ focus: DayFocus, _ model: TodayModel) -> some View {
        let (title, symbol) = focus.button(split: model.next?.split.name, usual: usual?.title, liveSymbol: live?.symbol)
        return Button {
            switch focus {
            case .resume: openLifts()
            case .connect:
                connecting = true
                Task {
                    if let message = await HealthProbe.shared.requestAccess() { data.report(message) }
                    connecting = false
                }
            case .lift: if live == nil, let next = model.next { start(next.split) }
            case .bedtime: path.append(Page.bedtime)
            case .workouts, .journal: path.append(Page.journal)
            case .rest: path.append(Page.week)
            case .meal: reviewMeal = true
            case .food: addingFood = true
            }
        } label: {
            Label(title, systemImage: symbol)
                .font(Theme.font(17, weight: .semibold))
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(Theme.page)
                .background(Capsule().fill(Theme.accent))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(starting || connecting)
    }

    @ViewBuilder
    private func health(_ model: TodayModel) -> some View {
        if !model.watch.isEmpty { watch(model).id("watch") }
        SourceNote(sync: sync)
        ScoreCharts(model: model, resting: data.preferences.isResting, alerts: heartAlerts).id(model.day)
    }

    @ViewBuilder
    private func journal(_ model: TodayModel) -> some View {
        if !model.done.isEmpty && !data.preferences.quiet {
            DetailSection("Completed (\(model.done.count))", symbol: "checkmark.circle") { done(model) }
        }
        if let bedtime = model.bedtime { BedtimeCard(bedtime: bedtime) { data.report($0) } }
        if !data.preferences.quiet, model.isToday, let back {
            WayBackCard(back: back, weight: backWeight, units: units, loggedFood: backFood, savedWeight: backReading,
                        logMeal: { log($0, fromCard: true) }, addFood: { addingFood = true },
                        saveWeight: { weighIn($0, $1, fromCard: true) }, hide: hideWayBack)
        }
        if !data.preferences.quiet {
            TodayFoodPanel(model: model, units: units, usual: back?.lastFood == nil ? usual : nil,
                               add: { addingFood = true }, fill: { filling = $0 }, log: { log($0) })
                .id(model.day.description + "-food")
                .id("daily-food")
            // While the card offers a weigh-in or food, it carries them.
            if model.isToday, let weight, back?.lastWeighIn == nil {
                MorningWeightPanel(weight: weight) { weighIn($0, weight.unit) }
            }
        } else { Button("Log food") { addingFood = true } }
        if model.isToday, live == nil, let next = model.next {
            DetailSection("Next lift · " + next.split.name, symbol: "dumbbell") {
                SessionPlanView(data: data, split: next.split).id(next.split.id)
            }
        }
        if !model.planned.isEmpty && !DemoMode.isEmpty {
            Panel("Week plan") {
                ForEach(model.planned, id: \.self) { Text($0).font(Theme.font(15)).padding(.vertical, 3) }
            }
        }
        if let felt { RowsPanel(nil, items: [RowItem("Mood", sub: felt.sub, value: felt.value)]) }
        if let lastNight, LastNightTags.isShown(lastNight, today: Day(DemoMode.now), now: DemoMode.now, kept: keptNight == lastNight.day) {
            DetailSection(model.isToday ? "Tag last night" : "Tag that night", symbol: "tag", expanded: DemoMode.page == "night-tags") {
                LastNightCard(data: data, tags: lastNight, isToday: model.isToday, toast: $toast) { keptNight = lastNight.day }
            }
            .id(lastNight.day.description + "-tags")
            .id("tags")
        }
    }

    @ViewBuilder
    private func notices(_ model: TodayModel) -> some View {
        if model.isToday, HealthProbe.shared.hasNewTypes, !HealthProbe.shared.isUnasked {
            NoteRow(title: "Review Health access", sub: "Choose which new readings to share.") {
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
    }

    private func start(_ split: LiftSplit) {
        starting = true
        Task {
            let choice = SessionChoice(split, preferences: data.preferences, day: day, finished: data.lifts().finished)
            if !choice.preview.isEmpty, await data.startSession(choice.split, minutes: choice.minutes) { openLifts() }
            starting = false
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
    func logged(_ made: [FoodEntry], slot: MealSlot, fromCard: Bool = false) {
        if fromCard { backFood = made }
        let text = data.preferences.quiet ? "\(slot.title) logged" : FoodModel.toast("\(slot.title) logged", NutrientTotals(made.map(\.nutrients)).total, units: units)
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

}
