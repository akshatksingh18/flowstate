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

    private var trainingPlan: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Train").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    ScheduleButton(data: data)
                }
                let plan = data.preferences.schedule(on: Day(DemoMode.now))
                if data.preferences.isResting {
                    Text("Rest mode is on. Start when you’re ready.").foregroundStyle(Theme.text2)
                }
                if !plan.isEmpty {
                    Text(plan.summary(weekday: data.preferences.weekday)).font(.subheadline).foregroundStyle(Theme.text2)
                }
                if running {
                    Button("Resume session") { resume() }.buttonStyle(.borderedProminent)
                } else {
                    if let next = LiftPlan.next(lifts.splits, finished: lifts.finished) {
                        SessionPlanView(data: data, split: next).id(next.id)
                    } else {
                        Button("Choose a routine or start an empty session") { page = .lifts }
                    }
                    Button("Treadmill or stair climber", systemImage: "figure.walk.treadmill") { data.startTreadmill() }
                }
                Button("Lift history and exercise library") { page = .lifts }
                Button("Runs and activity history") { page = .workouts }
                if let error = data.error { Text(error).foregroundStyle(Theme.red) }
            }
            .padding(Theme.gutter)
        }
        .task(id: data.revision) {
            lifts = data.lifts()
            running = LiveSession.current(data) != nil
        }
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
