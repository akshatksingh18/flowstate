import SwiftUI

/// Train opens the plan. Workouts scrolls panels and Lifts
/// is a list, so sets and sessions can be swiped away. A running session opens over it full screen.
struct TrainView: View {
    enum Page: String, CaseIterable { case plan = "Plan", workouts = "Workouts", lifts = "Lifts" }

    /// Pages pushed from Workouts.
    enum Route: Hashable { case fitness }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath
    @Binding var page: Page

    @State private var lifts = ScreenData.Lifts.empty
    @State private var running = false
    @State private var statuses: [WeekPlan.Status] = []
    @State private var schedule = false

    private var trainingPlan: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Train").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    ScheduleButton(data: data, color: Theme.train)
                }
                let plan = data.preferences.schedule(on: Day(DemoMode.now))
                if data.preferences.isResting {
                    Text("Rest mode is on. Start when you’re ready.").foregroundStyle(Theme.text2)
                }
                let run = statuses.first { $0.kind == .run && !$0.doneToday }
                let lift = statuses.first { $0.kind == .lift && !$0.doneToday }
                let runFirst = !data.preferences.isResting && WeekPlan.runFirst(due: run != nil, carried: run?.carried == true,
                                                                                  liftDue: lift != nil && !lifts.splits.isEmpty)
                if running {
                    Button("Resume session") { resume() }.buttonStyle(.borderedProminent).foregroundStyle(Theme.page)
                } else {
                    if runFirst {
                        RunPlanCard(data: data, plan: plan, carried: run?.carried == true) { schedule = true }
                    }
                    if let next = LiftPlan.next(lifts.splits, finished: lifts.finished) {
                        if DemoMode.page != "finish-by" && (runFirst || data.preferences.isResting || (lift == nil && !plan.isEmpty)) {
                            DetailSection("Next routine · " + next.name, symbol: "dumbbell") {
                                SessionPlanView(data: data, split: next, carried: lift?.carried == true).id(next.id)
                            }
                        } else {
                            Text(lift == nil ? "Next routine" : lift?.carried == true ? "Next lift" : "Scheduled today")
                                .font(.subheadline).foregroundStyle(Theme.train)
                            SessionPlanView(data: data, split: next, carried: lift?.carried == true).id(next.id)
                        }
                    } else {
                        Panel(flush: true) { link("Choose a routine or start an empty session", "dumbbell") { page = .lifts } }
                    }
                }
                if !plan.isEmpty {
                    Text(plan.summary(weekday: data.preferences.weekday)).font(.subheadline).foregroundStyle(Theme.text2)
                }
                Panel(flush: true) {
                    if !running {
                        link("Start treadmill or stair climber", "figure.walk.treadmill") { data.startTreadmill() }
                        Divider()
                    }
                    link("Lift history and exercise library", "list.bullet") { page = .lifts }
                    Divider()
                    link("Runs and activity history", "figure.run") { page = .workouts }
                }
                if let error = data.error { Text(error).foregroundStyle(Theme.red) }
            }
            .padding(Theme.gutter)
        }
        .sheet(isPresented: $schedule) { ScheduleEditor(data: data) }
        .task(id: DayLoad(day: Day(DemoMode.now), revision: sync.revision, writes: data.revision)) {
            lifts = data.lifts()
            let prefs = data.preferences
            statuses = WeekPlanLine.statuses(prefs.schedule(on: Day(DemoMode.now)), finished: lifts.finished,
                                             history: sync.history, treadmill: data.treadmillSessions(),
                                             now: DemoMode.now, weekday: prefs.weekday)
            running = LiveSession.current(data) != nil
        }
    }

    /// A row that opens another part of Train, tappable along its whole width.
    private func link(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(Theme.train).frame(width: 24).accessibilityHidden(true)
                RowView(item: RowItem(title))
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.text2).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @Environment(\.openLifts) private var resume

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch page {
                case .plan: trainingPlan
                case .workouts:
                    ScrollViewReader { proxy in
                        ScrollView {
                            WorkoutsView(sync: sync, data: data)
                                .padding(.horizontal, Theme.gutter)
                                .padding(.bottom, 24)
                        }
                        .refreshable { await sync.sync(reason: "pulled to refresh") }
                        .task { await DemoMode.scrollToMarker(proxy) }
                    }
                case .lifts:
                    LiftsView(sync: sync, data: data)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                picker
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 8)
                    // Solid up to the top edge, so the page doesn't show through as it scrolls under.
                    .background { Theme.page.ignoresSafeArea(edges: .top) }
            }
            .tabPage()
            .navigationTitle(page == .plan ? "" : "Train")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { QuickLog(data: data, sync: sync) } }
            .navigationDestination(for: WorkoutRef.self) { ref in WorkoutDetailView(sync: sync, data: data, ref: ref) }
            .navigationDestination(for: Route.self) { _ in FitnessView(data: data, profile: sync.profile) }
            .demoPage("fitness") { FitnessView(data: data, profile: sync.profile) }
            .demoPage("run") {
                if let ref = DemoData.newestRun(sync.history) { WorkoutDetailView(sync: sync, data: data, ref: ref) }
            }
            .demoPage("run-share") {
                if let ref = DemoData.newestRun(sync.history) { WorkoutDetailView(sync: sync, data: data, ref: ref, showsShareCard: true) }
            }
            .demoPage("split") { SplitEditorView(data: data) }
        }
    }

    private var picker: some View {
        Picker("Page", selection: $page) {
            ForEach(Page.allCases, id: \.self) { Text($0.rawValue) }
        }
        .pickerStyle(.segmented)
        // Opaque, so rows scrolling under it don't show through.
        .background(Capsule().fill(Theme.surfaceHigh))
    }
}
