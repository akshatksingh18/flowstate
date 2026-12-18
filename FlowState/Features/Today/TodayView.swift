import SwiftUI

/// The daily overview, quick logging and the next useful action. Earlier days stay retrospective.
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
    @State private var weighing = false
    @State private var live: LiveSession?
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
                    VStack(alignment: .leading, spacing: 16) {
                        DayControl(day: $chosenDay.orToday, history: sync.history, weekday: data.preferences.weekday, showsDate: true)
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
            .sheet(isPresented: $weighing) {
                WeighInView(data: data, last: data.weighIns().max { $0.measuredAt < $1.measuredAt }) { weighing = false }
                    .presentationDetents([.medium, .large])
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
        live = LiveSession.current(data)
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
        let setup = model.isToday && (HealthProbe.shared.isUnasked || DemoMode.isEmpty)
        let resting = data.preferences.isResting
        let liftFirst = model.prioritizesLift(resting: resting) && live == nil
        let showScores = model.hasScores || heartAlerts?.isEmpty == false
        if setup { connectHealth }
        if showScores {
            ScoreCharts(model: model, resting: resting, alerts: heartAlerts).id(model.day)
        }
        if model.isToday, !model.vitals.isEmpty {
            NavigationLink(value: ScoreSummary.Kind.recovery) {
                NoteLabel(title: "\(model.vitals.count) vitals outside your range", sub: TodayModel.vitalsWords(model.vitals))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Recovery")
        }
        if model.isToday {
            SideBySide(spacing: 10, from: .xxLarge) {
                QuickActionButton(title: "Log food", symbol: "fork.knife") { addingFood = true }
                QuickActionButton(title: "Weigh in", symbol: "scalemass") { weighing = true }
                QuickActionButton(title: live == nil ? "Lifts" : "Resume", symbol: live?.symbol ?? "dumbbell", action: openLifts)
            }
            if resting { linkRow("Rest mode", sub: "Streaks paused · Manage rest", symbol: "bed.double") }
            if let reminder { NoteRow(title: reminder.title, sub: reminder.sub) { reminding = true } }
        }
        if !showScores {
            if !setup {
                Text(model.isToday ? (model.sentence.detail ?? model.sentence.title) : model.sentence.title).font(Theme.font(15)).foregroundStyle(Theme.text2)
            }
            ScoreCharts(model: model, resting: resting, alerts: heartAlerts).id(model.day)
        }
        if model.isToday, let back {
            WayBackCard(back: back, weight: backWeight, units: units, loggedFood: backFood, savedWeight: backReading,
                        logMeal: { log($0, fromCard: true) }, addFood: { addingFood = true },
                        saveWeight: { weighIn($0, $1, fromCard: true) }, hide: hideWayBack)
        }
        if liftFirst, let next = model.next { nextPanel(next) }
        if let bedtime = model.bedtime { BedtimeCard(bedtime: bedtime) { data.report($0) } }
        if !setup || model.foodHeadline != nil || usual != nil {
            TodayFoodPanel(model: model, units: units, usual: back?.lastFood == nil ? usual : nil,
                           add: { addingFood = true }, fill: { filling = $0 }, log: { log($0) })
                .id(model.day.description + "-food")
                .id("daily-food")
        }
        // While the card offers a weigh-in or food, it carries them.
        if model.isToday, let weight, back?.lastWeighIn == nil {
            MorningWeightPanel(weight: weight) { weighIn($0, weight.unit) }
        }
        if !model.done.isEmpty { done(model) }
        if !liftFirst, live == nil, let next = model.next {
            DetailSection("Next lift · " + next.split.name, symbol: "dumbbell") {
                nextPanel(next)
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
        if !model.watch.isEmpty { watch(model).id("watch") }
        if let week = model.week {
            let review = WeekReview.isOnToday(model.day, weekday: data.preferences.weekday)
            linkRow(review ? "Your week & last week’s review" : "Your week", sub: week, symbol: "calendar")
        }
        notices(model).id("notices")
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

    /// Offered until Health has been asked once; iOS then shows its own sheet.
    private var connectHealth: some View {
        Panel {
            Image(systemName: "heart.text.square.fill").font(.system(size: 36)).foregroundStyle(Theme.heart)
                .accessibilityHidden(true)
            Text("See your daily scores").font(Theme.font(23, weight: .semibold)).padding(.vertical, 8)
            Text("Connect Apple Health for sleep, recovery and activity. You choose what to share. Your data stays on this phone.")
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
                    .background(Capsule().fill(Theme.accent))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.black)
            .disabled(connecting)
            .padding(.top, 14)
        }
    }

    private func nextPanel(_ next: TodayNext) -> some View {
        Panel("Next lift") {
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
            .disabled(starting || live != nil)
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
}
