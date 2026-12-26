import SwiftUI

/// The app's root: the five tabs on the system tab bar, and the running lift or treadmill session
/// above it. A session that starts opens full screen; hidden, it stays above the tab bar until a tap
/// opens it again. Settings and diagnostics open from Today's gear. What the app was opened to do
/// shows its tab first.
struct RootView: View {
    let sync: HealthSync
    let data: ScreenData

    @Environment(\.scenePhase) private var scenePhase
    @State private var pages = TabPages(current: DemoMode.tab ?? .today)
    @State private var trainPage: TrainView.Page = DemoMode.opensLifts ? .lifts :
        (DemoMode.page == nil || ["short-session", "run-plan", "finish-by", "gentle"].contains(DemoMode.page ?? "") ? .plan : .workouts)
    @State private var live: LiveSession?
    @State private var liveOpen = false
    @State private var showMoment = false
    @State private var liveMoment = false
    @State private var liveLoaded = false

    /// Set on every tap, also of the tab on screen.
    private var selection: Binding<AppTab> {
        Binding(get: { pages.current }, set: { tab in
            Haptics.tick()
            pages.tap(tab)
        })
    }

    var body: some View {
        TabView(selection: selection) {
            ForEach(AppTab.allCases) { tab in
                Tab(tab.rawValue, systemImage: tab.symbol, value: tab) {
                    content(tab)
                        .tint(Theme.color(tab.tone))
                        .environment(\.tabIsCurrent, tab == pages.current)
                        .environment(\.tabStarts, pages.starts(tab))
                        .environment(\.openLifts, openLifts)
                }
            }
        }
        .tint(Theme.color(pages.current.tone))
        .tabBarMinimizeBehavior(.never)
        .sessionAccessory(live, open: { liveOpen = true })
        .sheet(isPresented: $showMoment) { MomentView(data: data) }
        .fullScreenCover(isPresented: $liveOpen) {
            LiveSessionView(sync: sync, data: data, live: live) { liveOpen = false }
                .sheet(isPresented: $liveMoment) { MomentView(data: data) }
        }
        .onChange(of: data.preferences.gentle) {
            if data.preferences.gentle {
                for tab in AppTab.allCases where tab != .train && (tab != .today || pages.current != .today || showMoment) {
                    pages[tab] = NavigationPath()
                }
            }
            if !DemoMode.isOn { QuickActionItems.refresh(data) }
        }
        .task { await DemoReady.shared.watch() }
        .task(id: data.revision) { findLive() }
        .task(id: data.revision) { await LogReminders.schedule(data) }
        .onChange(of: LaunchRequest.shared.asked, initial: true) { openAsked() }
        .onChange(of: pages.current, initial: true) { recordScreen() }
        .onChange(of: scenePhase) {
            if scenePhase == .active { data.refreshCalendar() } else if scenePhase == .inactive { shareToday() }
            recordScreen()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            data.refreshCalendar()
        }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(...TextSize.largest)
    }

    /// The tab on screen, or none in the background, so a crash report can say where it happened.
    private func recordScreen() {
        guard !DemoMode.isOn else { return }
        ProblemLog.recordScreen(scenePhase == .active ? pages.current.rawValue : nil)
    }

    /// Leaving the app hands today to the widgets, so a set or meal logged on any page shows there.
    private func shareToday() {
        guard !DemoMode.isOn else { return }
        let today = data.today(sync: sync, day: Day(.now), now: .now)
        if let issue = WidgetShare.write(today, quiet: data.preferences.quiet) { data.report(issue) }
    }

    private func openAsked() {
        guard let action = LaunchRequest.shared.asked else { return }
        LaunchRequest.shared.asked = nil
        if action == .moment || (data.preferences.gentle && action != .session) {
            if liveOpen { liveMoment = true } else { showMoment = true }
            return
        }
        guard action == .session else {
            pages.open(action.tab)
            LaunchRequest.shared.onScreen = action
            return
        }
        openLifts()
        let lifts = data.lifts()
        guard lifts.active == nil, let next = LiftPlan.next(lifts.splits, finished: lifts.finished) else { return }
        let choice = SessionChoice(next, preferences: data.preferences, day: Day(.now), finished: lifts.finished)
        guard !choice.preview.isEmpty else { trainPage = .plan; return }
        Task { await data.startSession(choice.split, minutes: choice.minutes) }
    }

    /// Train's Lifts page, and the running session over it when there is one.
    private func openLifts() {
        trainPage = .lifts
        pages.open(.train)
        if live != nil { liveOpen = true }
    }

    /// A session that wasn't running at the last look has just started, so it opens.
    private func findLive() {
        let now = LiveSession.current(data)
        if let now, now.id != live?.id, liveLoaded || DemoMode.opensSession { liveOpen = true }
        live = now
        liveLoaded = true
    }

    @ViewBuilder
    private func content(_ tab: AppTab) -> some View {
        switch tab {
        case .today: TodayView(sync: sync, data: data, path: $pages[tab])
        case .train: TrainView(sync: sync, data: data, path: $pages[tab], page: $trainPage)
        case .food: FoodView(sync: sync, data: data, path: $pages[tab])
        case .body: BodyView(sync: sync, data: data, path: $pages[tab])
        case .trends: TrendsView(sync: sync, data: data, path: $pages[tab])
        }
    }
}
