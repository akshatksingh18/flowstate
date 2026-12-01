import SwiftUI

/// The app's root: the five tabs on the system tab bar, and the running lift session above it.
/// Settings and diagnostics open from Today's gear.
struct RootView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var pages = TabPages(current: DemoMode.tab ?? .today)
    @State private var trainPage: TrainView.Page = DemoMode.opensLifts ? .lifts : .workouts
    @State private var session: LiftWorkout?

    /// Set on every tap, also of the tab on screen.
    private var selection: Binding<AppTab> {
        Binding(get: { pages.current }, set: { tab in
            Haptics.tick()
            pages.tap(tab)
        })
    }

    private var showsSession: Bool {
        pages.current == .train && trainPage == .lifts && pages[.train].isEmpty
    }

    var body: some View {
        TabView(selection: selection) {
            ForEach(AppTab.allCases) { tab in
                Tab(tab.rawValue, systemImage: tab.symbol, value: tab) {
                    content(tab)
                        .environment(\.tabIsCurrent, tab == pages.current)
                        .environment(\.tabStarts, pages.starts(tab))
                        .environment(\.openLifts, openLifts)
                }
            }
        }
        .tint(Theme.accent)
        .tabBarMinimizeBehavior(.never)
        .sessionAccessory(session, isShown: !showsSession, open: openLifts)
        .task(id: data.revision) { session = data.lifts().active }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(...TextSize.largest)
    }

    private func openLifts() {
        trainPage = .lifts
        pages.open(.train)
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
