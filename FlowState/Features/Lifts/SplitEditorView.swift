import SwiftUI

/// The split: its workouts in rotation order. Drag to reorder (the order sets which comes
/// next), swipe to delete, and open one for its own page.
struct SplitEditorView: View {
    let data: ScreenData

    @State private var splits: [LiftSplit] = []
    @State private var naming = false
    @State private var newName = ""
    @State private var deleting: LiftSplit?

    var body: some View {
        List {
            Section {
                ForEach(splits) { split in
                    NavigationLink(value: LiftRoute.workout(split.id)) {
                        RowView(item: RowItem(split.name, sub: LiftText.count(split.exercises.count, "exercise", "exercises")
                            + " · about \(LiftPlan.minutes(split)) min"))
                    }
                    .listRowInsets(RowView.listInsets)
                }
                .onMove { from, to in
                    var moved = splits
                    moved.move(fromOffsets: from, toOffset: to)
                    splits = moved
                    data.reorder(moved)
                }
                .onDelete { offsets in
                    deleting = offsets.first.map { splits[$0] }
                }
                Button {
                    newName = ""
                    naming = true
                } label: {
                    Label("New workout", systemImage: "plus")
                }
            } header: {
                Text("Workouts")
            } footer: {
                Text("The order sets which workout comes next. Hold and drag to reorder; swipe to delete.").foregroundStyle(Theme.text2)
            }
            if let error = data.error {
                Section { Text(error).font(.caption).foregroundStyle(Theme.red) }
            }
        }
        .listStyle(.insetGrouped)
        .dockPage()
        .navigationTitle("Split")
        .toolbar { EditButton() }
        .task(id: data.revision) { splits = data.lifts().splits }
        .alert("New workout", isPresented: $naming) {
            TextField("Name, such as Push A", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Add") {
                // Place the older, unplaced workouts first so the new one goes last.
                if splits.contains(where: { $0.position == nil }) { data.reorder(splits) }
                data.save(LiftSplit(name: newName, exercises: [], position: splits.count))
            }
        } message: {
            Text("Add its exercises on its own page.")
        }
        .confirmationDialog(deleting.map { "Delete \($0.name)?" } ?? "", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), titleVisibility: .visible, presenting: deleting) { split in
            Button("Delete workout", role: .destructive) { data.deleteSplit(split.id) }
        } message: { _ in
            Text("Sessions already logged from it stay in the log.")
        }
    }
}
