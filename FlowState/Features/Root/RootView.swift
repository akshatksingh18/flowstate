import SwiftUI

/// The app's root: the five tabs, kept alive so each keeps its place, the dock and the
/// diagnostics sheet.
struct RootView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var tab: AppTab = .today
    @State private var showsDiagnostics = false

    var body: some View {
        ZStack {
            ForEach(AppTab.allCases) { page in
                content(page)
                    .opacity(page == tab ? 1 : 0)
                    .allowsHitTesting(page == tab)
                    .accessibilityHidden(page != tab)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { Dock(selection: $tab) }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showsDiagnostics) {
            ProbeView(probe: HealthProbe.shared, sync: sync, storeError: AppStore.error)
        }
    }

    @ViewBuilder
    private func content(_ page: AppTab) -> some View {
        switch page {
        case .today: TodayView(sync: sync, data: data) { showsDiagnostics = true }
        case .train: PlaceholderPage(tab: page, note: "Workouts and the lift log come in the next phase.")
        case .food: PlaceholderPage(tab: page, note: "The food diary, goals and the weekly calorie bank come in a later phase.")
        case .body: PlaceholderPage(tab: page, note: "Weight, measurements and photos come in a later phase.")
        case .trends: PlaceholderPage(tab: page, note: "Long-range trends come in a later phase.")
        }
    }
}
