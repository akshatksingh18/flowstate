import SwiftUI

/// Where the lift pages push to inside the Train tab.
enum LiftRoute: Hashable {
    case split
    case workout(UUID)
    case exercise(split: UUID, exercise: UUID)
    case starter(String)
    case library
    /// An exercise of the library, by `LiftLibrary.Entry.id`.
    case libraryExercise(String)
}

/// Train's Lifts page: the next workout of the split (or a short version of it), a treadmill session,
/// sets per muscle, strength, the week and recent sessions. A running session opens full screen
/// (`LiveSessionView`); while one runs, the page starts with a row that opens it again.
struct LiftsView: View {
    let sync: HealthSync
    let data: ScreenData

    @Environment(\.openLifts) private var openLifts

    @State private var lifts = ScreenData.Lifts.empty
    @State private var loaded = false
    @State private var summary: LiftWorkout?
    @State private var deleting: LiftWorkout?
    @State private var editing: SessionEditView.Subject?
    @State private var treadmill: [TreadmillSession] = []
    @State private var treadmillSummary: TreadmillSession?

    var body: some View {
        Group {
                ScrollViewReader { proxy in
                    List {
                        if loaded {
                            running
                            between
                        } else {
                            ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear)
                        }
                        if let error = data.error {
                            Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
                        }
                        if DemoMode.scroll == .end {
                            Color.clear.frame(height: 1).listRowBackground(Color.clear).id(DemoMode.end)
                        }
                    }
                    .confirmationDialog(deleting.map { "Delete \(name($0))?" } ?? "", isPresented: Binding(
                        get: { deleting != nil }, set: { if !$0 { deleting = nil } }
                    ), titleVisibility: .visible, presenting: deleting) { workout in
                        Button("Delete session", role: .destructive) { data.deleteLift(workout.id) }
                    } message: { workout in
                        Text(LiftText.deleteNote(workout))
                    }
                    .task {
                        guard let scroll = DemoMode.scroll else { return }
                        try? await Task.sleep(for: .seconds(1))
                        if scroll == .end {
                            await DemoMode.scrollToEnd(proxy)
                        } else if scroll == .marker("muscles") {
                            proxy.scrollTo(Muscle.chest, anchor: .center)
                        } else {
                            proxy.scrollTo(Muscle.triceps, anchor: .top)
                        }
                    }
                }
        }
        .listStyle(.insetGrouped)
        .listGutter()
        .task(id: data.revision) {
            lifts = data.lifts()
            treadmill = data.treadmillSessions()
            loaded = true
            if DemoMode.page == "edit-session" || DemoMode.page == "past-session", editing == nil {
                try? await Task.sleep(for: .seconds(1))
                if DemoMode.page == "past-session" { logPast(lifts.splits.first) } else { editing = lifts.finished.first.map { .init(workout: $0, isNew: false) } }
            }
            // Demo mode's finish summaries, shown as a tap would.
            if DemoMode.page == "treadmill-done" || DemoMode.page == "lift-summary" || DemoMode.page == "lift-share", summary == nil, treadmillSummary == nil {
                try? await Task.sleep(for: .seconds(1))
                if DemoMode.page == "lift-summary" || DemoMode.page == "lift-share" { summary = lifts.active } else { treadmillSummary = treadmill.last { !$0.isActive } }
            }
        }
        .sheet(item: $summary) { workout in
            LiftSummaryView(data: data, workout: workout, finished: lifts.finished, profile: sync.profile, history: sync.history)
        }
        .sheet(item: $editing) { subject in
            SessionEditView(data: data, lifts: lifts, subject: subject)
        }
        .sheet(item: $treadmillSummary) { walk in
            TreadmillSummaryView(data: data, session: walk,
                                 workouts: sync.history.first { $0.day == Day(walk.startedAt) }?.workouts ?? [])
        }
        .navigationDestination(for: LiftRoute.self) { route in
            switch route {
            case .split: SplitEditorView(data: data)
            case .workout(let id): SplitWorkoutView(data: data, splitID: id)
            case .exercise(let split, let exercise): SplitExerciseView(data: data, splitID: split, exerciseID: exercise)
            case .starter(let id): StarterSplitView(data: data, starterID: id)
            case .library: ExerciseLibraryView(data: data)
            case .libraryExercise(let id): ExercisePageView(data: data, entryID: id)
            }
        }
    }

    // MARK: Between sessions

    /// The running session, which opens full screen again.
    @ViewBuilder
    private var running: some View {
        let walk = treadmill.last(where: \.isActive)
        if lifts.active != nil || walk != nil {
            Section {
                Button(action: openLifts) {
                    HStack(spacing: 12) {
                        Image(systemName: lifts.active == nil ? "figure.walk.treadmill" : "dumbbell")
                            .foregroundStyle(Theme.train).accessibilityHidden(true)
                        TimelineView(.everyMinute) { context in
                            RowView(item: RowItem(runningTitle(walk), sub: runningLine(walk, now: context.date)))
                        }
                        Text("Continue").font(Theme.font(15, weight: .semibold)).foregroundStyle(Theme.train)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowInsets(RowView.listInsets)
            } header: {
                Text("Now")
            }
            .listRowBackground(Theme.surface)
        }
    }

    private func runningTitle(_ walk: TreadmillSession?) -> String {
        if let active = lifts.active { return name(active) }
        return walk?.liveTitle ?? ""
    }

    private func runningLine(_ walk: TreadmillSession?, now: Date) -> String {
        if let active = lifts.active {
            return "\(LiftText.minutes(from: active.startedAt, to: now)) min · \(LiftText.count(active.setCount, "set", "sets")) so far"
        }
        return walk.map { "\(LiftText.minutes(from: $0.startedAt, to: now)) min so far" } ?? ""
    }

    @ViewBuilder
    private var between: some View {
        let now = Date.now
        let isRunning = lifts.active != nil || treadmill.contains(where: \.isActive)
        if isRunning {
            EmptyView()
        } else if let next = LiftPlan.next(lifts.splits, finished: lifts.finished) {
            Section {
                Poster(family: .train, symbol: "dumbbell.fill") {
                    Text(next.name).font(Theme.display(27)).padding(.bottom, 4)
                    Text(nextLine(next, now: now)).font(Theme.font(13.5)).foregroundStyle(Theme.text2)
                    if !data.preferences.quiet, let recovery = recoveryLine { recovery.font(Theme.font(13.5)).foregroundStyle(Theme.text2) }
                    Button { start(next) } label: {
                        Label("Start session", systemImage: "play")
                            .font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 48)
                            .background(Theme.train, in: Capsule()).foregroundStyle(Theme.page)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 14)
                    shortMenu(next).buttonStyle(.plain).padding(.top, 6)
                }
                .listRowInsets(EdgeInsets())
            } header: {
                Text("Next session")
            } footer: {
                Text(RoutineTiming(next, finished: lifts.finished).minutes > LiftPlan.shortChoices.min() ?? 0
                     ? "Short on time? Do fewer sets and exercises without counting any as missed."
                     : "Next in your split.")
                    .foregroundStyle(Theme.text2)
            }
            .listRowBackground(Color.clear)
            Section {
                Menu {
                    ForEach(lifts.splits.filter { $0.id != next.id }) { split in
                        Button(split.name) { start(split) }
                    }
                    Button("Empty session") { start(nil) }
                } label: {
                    Label("Start another", systemImage: "play")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                treadmillButton
                NavigationLink(value: LiftRoute.split) { Label("Edit split", systemImage: "list.bullet") }
                NavigationLink(value: LiftRoute.library) { Label("Exercises", systemImage: "books.vertical") }
            }
            .listRowBackground(Theme.surface)
        } else {
            Section {
                Text("Ready to lift? Start an empty session and add exercises as you go. Or make a split, your repeating list of workouts, and FlowState picks the next one for you.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                Button { start(nil) } label: { Label("Start an empty session", systemImage: "play") }
                treadmillButton
                NavigationLink(value: LiftRoute.split) { Label("Make a split", systemImage: "list.bullet") }
                if !lifts.finished.isEmpty {
                    NavigationLink(value: LiftRoute.library) { Label("Exercises", systemImage: "books.vertical") }
                }
            } header: {
                Text("Lifts")
            }
            .listRowBackground(Theme.surface)
        }
        strength(now: now)
        week(now: now)
        recent(now: now)
        recentTreadmill(now: now)
    }

    /// 20, 30 or 40 minutes of the next workout, each shorter than the whole.
    @ViewBuilder
    private func shortMenu(_ split: LiftSplit) -> some View {
        let timing = RoutineTiming(split, finished: lifts.finished)
        let choices = LiftPlan.shortChoices.compactMap { minutes in LiftPlan.short(split, minutes: timing.budget(minutes)).map { (minutes, $0) } }
        if !choices.isEmpty {
            Menu {
                ForEach(choices.indices, id: \.self) { index in
                    let minutes = choices[index].0
                    Button { start(split, minutes: minutes) } label: {
                        Text("\(minutes) min: \(LiftText.shortPlan(choices[index].1, of: split))")
                    }
                }
            } label: {
                Label("Short on time", systemImage: "clock")
                    .font(Theme.font(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    private var treadmillButton: some View {
        Button { data.startTreadmill() } label: { Label("Start treadmill or stair climber", systemImage: "figure.walk.treadmill") }
    }

    @ViewBuilder
    private func recentTreadmill(now: Date) -> some View {
        let recent = Array(treadmill.filter { !$0.isActive }.reversed().prefix(4))
        if !recent.isEmpty {
            Section {
                ForEach(recent) { walk in
                    Button { treadmillSummary = walk } label: {
                        RowView(item: RowItem(Treadmill.title(walk.mode()), sub: treadmillLine(walk, now: now)))
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(RowView.listInsets)
                }
            } header: {
                Text("Treadmill")
            }
            .listRowBackground(Theme.surface)
        }
    }

    private func treadmillLine(_ walk: TreadmillSession, now: Date) -> String {
        var parts = [LiftText.when(walk.startedAt, now: now).capitalizedFirst]
        if let end = walk.endedAt { parts.append("\(LiftText.minutes(from: walk.startedAt, to: end)) min") }
        let metres = Treadmill.metres(walk)
        if metres > 0 { parts.append("\(data.preferences.units.distanceText(metres, digits: 1)) \(data.preferences.units.distanceName)") }
        return parts.joined(separator: " · ")
    }

    /// Sets per muscle and the strength trends, each once there is something to show.
    @ViewBuilder
    private func strength(now: Date) -> some View {
        let book = MuscleBook(splits: lifts.splits, finished: lifts.finished)
        let week = MuscleWeek.compute(lifts.finished, book: book, now: now, weekday: data.preferences.weekday, calendar: .current)
        if !week.rows.isEmpty { MuscleSection(week: week) }
        let trends = StrengthTrend.compute(lifts.finished, now: now)
        if !trends.isEmpty { StrengthSection(trends: trends) }
    }

    private func nextLine(_ split: LiftSplit, now: Date) -> String {
        let last = LiftPlan.lastDone(split, finished: lifts.finished).map { "Last done \(LiftText.when($0.startedAt, now: now))" }
            ?? "Not done yet"
        return [last, LiftText.count(split.exercises.count, "exercise", "exercises"), RoutineTiming(split, finished: lifts.finished).label]
            .joined(separator: " · ")
    }

    /// "Recovery this morning: 65, high", the score in its band's colour.
    private var recoveryLine: Text? {
        guard let recovery = Recovery.compute(Day(.now), history: ScoreHistory(sync.history)).value else { return nil }
        let band = ScoreSummary.bandWord(recovery.band).lowercased()
        let value = Text("\(Format.number(recovery.score)), \(band)").foregroundStyle(Theme.color(.band(recovery.band)))
        return Text("Recovery this morning: \(value)")
    }

    private func week(now: Date) -> some View {
        let week = LiftPlan.week(lifts.finished, splits: lifts.splits.count, now: now,
                                 weekday: data.preferences.weekday, calendar: .current)
        let plan = lifts.splits.isEmpty ? "No split yet" : "Plan: " + lifts.splits.map(\.name).joined(separator: ", ")
        return Section("This week") {
            RowView(item: RowItem("Sessions", sub: plan, value: week.target > 0 ? "\(week.sessions)/\(week.target)" : "\(week.sessions)"))
            RowView(item: RowItem("Sets", sub: "\(week.lastWeekSets) by this time last week", value: "\(week.sets)"))
        }
        .listRowBackground(Theme.surface)
    }

    @ViewBuilder
    private func recent(now: Date) -> some View {
        let recent = Array(lifts.finished.prefix(6))
        Section {
            ForEach(recent) { workout in
                let records = LiftProgress.records(in: workout, earlier: lifts.finished).count
                Button { editing = .init(workout: workout, isNew: false) } label: {
                    RowView(item: RowItem(name(workout), sub: recentLine(workout, now: now),
                                          value: records == 0 ? nil : LiftText.count(records, "record", "records")))
                }
                .buttonStyle(.plain)
                .listRowInsets(RowView.listInsets)
                .accessibilityHint("Opens it to correct")
                .swipeActions {
                    Button("Delete", role: .destructive) { deleting = workout }.tint(.red)
                }
            }
            Menu {
                ForEach(lifts.splits) { split in
                    Button(split.name) { logPast(split) }
                }
                Button("Empty session") { logPast(nil) }
            } label: {
                Label("Log a past session", systemImage: "calendar.badge.plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
        } header: {
            Text("Recent")
        } footer: {
            if !recent.isEmpty {
                Text("Tap a session to correct it, or swipe to delete it.").foregroundStyle(Theme.text2)
            }
        }
        .listRowBackground(Theme.surface)
    }

    /// Opens the editor on an hour that ended just now, with the split's exercises to fill in.
    private func logPast(_ split: LiftSplit?) {
        let minutes = split.map { RoutineTiming($0, finished: lifts.finished).minutes } ?? 60
        let start = Date.now.addingTimeInterval(-TimeInterval(minutes) * 60)
        editing = .init(workout: .past(split: split, startedAt: start, minutes: minutes), isNew: true)
    }

    private func recentLine(_ workout: LiftWorkout, now: Date) -> String {
        var parts = [LiftText.when(workout.startedAt, now: now).capitalizedFirst]
        if let end = workout.endedAt { parts.append("\(LiftText.minutes(from: workout.startedAt, to: end)) min") }
        parts.append(LiftText.count(workout.setCount, "set", "sets"))
        if workout.healthWorkoutID != nil { parts.append("in Health") }
        return parts.joined(separator: " · ")
    }

    private func name(_ workout: LiftWorkout) -> String {
        workout.splitName ?? "Session"
    }

    private func start(_ split: LiftSplit?, minutes: Int? = nil) {
        Task { await data.startSession(split, minutes: minutes) }
    }
}

extension ScreenData {
    /// Starts a session, asking first for the rest alert's permission; false when it couldn't start.
    @discardableResult
    func startSession(_ split: LiftSplit?, minutes: Int? = nil) async -> Bool {
        if let message = await RestAlerts.shared.requestPermission() { report(message) }
        return startLift(split, minutes: minutes)
    }
}

extension String {
    /// "Today" from "today"; the rest unchanged.
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
