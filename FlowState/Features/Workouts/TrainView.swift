import SwiftUI

/// The Train tab: Workouts and Lifts behind one switch.
struct TrainView: View {
    enum Page: String, CaseIterable { case workouts = "Workouts", lifts = "Lifts" }

    let sync: HealthSync
    let data: ScreenData

    @State private var page: Page = .workouts

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Picker("Page", selection: $page) {
                        ForEach(Page.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    switch page {
                    case .workouts:
                        WorkoutsView(sync: sync, data: data)
                    case .lifts:
                        Panel {
                            Text("The lift log comes in a later phase.").font(.system(size: 15)).foregroundStyle(Theme.text2)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .flowPage()
            .navigationTitle(page.rawValue)
            .navigationDestination(for: WorkoutRef.self) { ref in WorkoutDetailView(sync: sync, ref: ref) }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
        }
    }
}
