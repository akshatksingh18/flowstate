import SwiftUI

/// The Train tab, titled Train: Workouts and Lifts behind one switch. Workouts scrolls panels; Lifts
/// is a list, so sets and sessions can be swiped away. A running session opens over it full screen.
struct TrainView: View {
    enum Page: String, CaseIterable { case workouts = "Workouts", lifts = "Lifts" }

    /// Pages pushed from Workouts.
    enum Route: Hashable { case fitness }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath
    @Binding var page: Page

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch page {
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
            .navigationTitle("Train")
            .navigationBarTitleDisplayMode(.inline)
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
