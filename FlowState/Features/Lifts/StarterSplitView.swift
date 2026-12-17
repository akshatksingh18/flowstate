import SwiftUI

/// A starter split before it is added: each workout with its exercises, the week's sets per
/// muscle, the lift days it suggests for the week plan, and the unit loads start in.
struct StarterSplitView: View {
    let data: ScreenData
    let starterID: String

    @Environment(\.dismiss) private var dismiss
    @State private var days: Set<Int> = []
    @State private var setDays = true
    @State private var unit: LoadUnit = .lb
    @State private var ready = false

    private var starter: StarterSplit? { StarterSplit.all.first { $0.id == starterID } }

    var body: some View {
        List {
            if let starter {
                let splits = starter.splits(after: [], unit: unit)
                Section {
                    Text(starter.summary).font(Theme.font(14)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .listRowBackground(Theme.surface)
                // Offsets, not ids: the preview's workouts are made afresh on each render.
                ForEach(Array(splits.enumerated()), id: \.offset) { _, split in
                    Section {
                        ForEach(Array(split.exercises.enumerated()), id: \.offset) { _, exercise in
                            let partner = Superset.partner(of: exercise, in: split.exercises)
                            RowView(item: RowItem(exercise.name, sub: LiftText.detail(exercise) + (partner.map { " · superset with \($0.name)" } ?? "")))
                                .listRowInsets(RowView.listInsets)
                        }
                    } header: {
                        Text("\(split.name) · about \(LiftPlan.minutes(split)) min")
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    ForEach(Self.weekly(starter)) { line in
                        RowView(item: RowItem(LiftText.muscle(line.muscle), value: LiftText.half(line.sets)))
                            .listRowInsets(RowView.listInsets)
                    }
                } header: {
                    Text("Sets a week")
                } footer: {
                    Text("A helping muscle counts half a set. About 10 or more a week for each muscle suits most people.")
                        .foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
                Section {
                    Toggle(isOn: $setDays) { Text("Set the week plan's lift days").font(Theme.font(15)) }
                        .tint(Theme.accent)
                    if setDays {
                        WeekdayPicker(label: "Lift days", chosen: days,
                                      order: WeekPlan.ordered(Set(1...7), weekday: data.preferences.weekday)) { days = $0 }
                    }
                    Picker("Loads in", selection: $unit) {
                        ForEach(LoadUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Your week")
                } footer: {
                    Text("Starts from your lift days in Settings, if set. Today shows the next workout on each lift day; the split's order decides which.")
                        .foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
                Section {
                    Button {
                        if data.addStarter(starter, unit: unit, liftDays: setDays ? days.sorted() : nil) { dismiss() }
                    } label: {
                        Label("Add \(LiftText.count(starter.workouts.count, "workout", "workouts"))", systemImage: "plus")
                    }
                }
                .listRowBackground(Theme.surface)
                if let error = data.error {
                    Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listGutter()
        .tabPage()
        .navigationTitle(starter?.name ?? "Template")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !ready, let starter else { return }
            ready = true
            days = Self.startingDays(saved: data.preferences.liftDays, suggested: starter.liftDays)
            unit = data.lifts().finished.first?.exercises.first?.unit ?? (Locale.current.measurementSystem == .us ? .lb : .kg)
        }
    }

    struct Line: Identifiable, Equatable {
        let muscle: Muscle
        let sets: Double
        var id: Muscle { muscle }
    }

    /// The lift days already in Settings when there are some, so adding a template never quietly
    /// changes them; else the template's suggestion.
    nonisolated static func startingDays(saved: [Int]?, suggested: [Int]) -> Set<Int> {
        let saved = Set((saved ?? []).filter { (1...7).contains($0) })
        return saved.isEmpty ? Set(suggested) : saved
    }

    /// The week's sets per muscle in the app's muscle order, leaving out those with none.
    nonisolated static func weekly(_ starter: StarterSplit) -> [Line] {
        let week = starter.weeklySets()
        return Muscle.allCases.compactMap { muscle in week[muscle].map { Line(muscle: muscle, sets: $0) } }.filter { $0.sets > 0 }
    }
}
