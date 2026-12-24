import SwiftUI

/// Train → Exercises: every exercise logged, grouped by its main muscle, each with its sessions
/// and trend, opening its own page (`ExercisePageView`).
struct ExerciseLibraryView: View {
    let data: ScreenData

    @State private var library: LiftLibrary?
    @State private var search = ""

    var body: some View {
        List {
            if let library {
                if library.groups.isEmpty {
                    Text("An exercise appears here once a session with it is finished.")
                        .font(Theme.font(14)).foregroundStyle(Theme.text2)
                        .listRowBackground(Theme.surface)
                }
                let groups = library.filtered(search)
                ForEach(groups) { group in
                    Section {
                        ForEach(group.entries) { entry in
                            NavigationLink(value: LiftRoute.libraryExercise(entry.id)) {
                                RowView(item: RowItem(entry.exercise.name, sub: LiftText.libraryLine(entry, now: .now),
                                                      value: LiftText.trendShort(entry.trend, mode: entry.exercise.loadMode)))
                            }
                            .listRowInsets(RowView.listInsets)
                        }
                    } header: {
                        Text(group.muscle.map(LiftText.muscle) ?? "Other")
                    } footer: {
                        if group.id == groups.last?.id {
                            Text("Grouped by the main muscle; an exercise working two shows under the first. The change is the estimated max over the last 6 sessions.")
                                .foregroundStyle(Theme.text2)
                        }
                    }
                    .listRowBackground(Theme.surface)
                }
                if !library.groups.isEmpty && groups.isEmpty {
                    Text("No exercise matches.").foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .listGutter()
        .tabPage()
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Search \(LiftText.count(library?.entries.count ?? 0, "exercise", "exercises"))")
        .navigationTitle("Exercises")
        .task(id: data.revision) {
            let lifts = data.lifts()
            library = LiftLibrary(finished: lifts.finished, splits: lifts.splits)
        }
    }
}
