import SwiftUI

/// Weight, tape, strength and photos over 4 or 12 weeks, each its first day against its last.
struct ProgressComparison: View {
    let model: BodyModel
    let records: ScreenData.BodyRecords
    let sessions: [LiftWorkout]
    let quiet: Bool
    @State private var weeks = 12
    @Environment(\.dismiss) private var dismiss

    private var today: Day { Day(DemoMode.now) }
    private var start: Day { today.adding(days: 1 - weeks * 7) }
    private var photos: [ProgressPhoto] { records.photos.filter { $0.day >= start && $0.day <= today } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Compare", selection: $weeks) {
                        Text("4 weeks").tag(4)
                        Text("12 weeks").tag(12)
                    }.pickerStyle(.segmented)
                    Text(Format.dateRange(start, today))
                    let weight = model.mean.filter { $0.day >= start }
                    if !quiet {
                        pair("Average weight", weight.map { ($0.day, $0.value) }, model.unit.rawValue)
                    }
                    let tape = records.measurements.filter { $0.day >= start && $0.day <= today }.sorted { $0.day < $1.day }
                    ForEach(BodySite.allCases, id: \.self) { site in
                        let values = tape.compactMap { entry in
                            entry[site].map { (entry.day, model.length.value(fromInches: $0)) }
                        }
                        if !values.isEmpty { pair(site.name, values, model.length.rawValue) }
                    }
                    Text("Strength").font(.headline)
                    let workouts = sessions.filter { $0.startedAt >= start.start() && Day($0.startedAt) <= today }
                    let changes = Self.changes(workouts)
                    if changes.isEmpty { Text("No lift on two days with matching equipment and units yet.").foregroundStyle(Theme.text2) }
                    ForEach(changes.indices, id: \.self) { index in RowView(item: changes[index]) }
                    if Set(photos.map(\.day)).count >= 2 {
                        NavigationLink {
                            PhotoCompareView(photos: photos, readings: quiet ? [] : records.readings, unit: model.unit)
                        } label: {
                            Text("Compare private photos").frame(minHeight: 44).contentShape(Rectangle())
                        }
                    } else { Text("Photos from two days in this period are needed to compare.").foregroundStyle(Theme.text2) }
                }.padding()
            }.flowPage().navigationTitle("Compare progress")
                .toolbar { Button("Done") { dismiss() } }
        }
    }

    @ViewBuilder private func pair(_ label: String, _ values: [(Day, Double)], _ unit: String) -> some View {
        if let a = values.first, let b = values.last, a.0 != b.0 {
            RowView(item: RowItem(label, sub: Format.shortDate(a.0) + " → " + Format.shortDate(b.0),
                                  value: Format.number(a.1, digits: 1) + " → " + Format.number(b.1, digits: 1), unit: unit))
        } else { Text(label + " · Need readings on two days").font(.subheadline).foregroundStyle(Theme.text2) }
    }

    /// Each lift's best set on its latest day against its first day in `workouts`.
    static func changes(_ workouts: [LiftWorkout], calendar: Calendar = .current) -> [RowItem] {
        var seen = Set<String>()
        var rows: [RowItem] = []
        for workout in workouts.sorted(by: { $0.startedAt > $1.startedAt }) {
            for exercise in workout.exercises {
                let key = LiftName.key(exercise.name)
                guard let best = LiftProgress.bestSet(exercise.working, mode: exercise.loadMode), seen.insert(key).inserted else { continue }
                let candidates = workouts.filter { Day($0.startedAt, calendar: calendar) < Day(workout.startedAt, calendar: calendar) }.sorted { $0.startedAt < $1.startedAt }
                for earlier in candidates {
                    guard let match = earlier.exercises.first(where: {
                        LiftName.key($0.name) == key && $0.unit == exercise.unit && $0.loadMode == exercise.loadMode
                            && $0.equipmentNote == exercise.equipmentNote
                    }), let prior = LiftProgress.bestSet(match.working, mode: match.loadMode) else { continue }
                    let dates = Format.shortDate(Day(earlier.startedAt)) + " → " + Format.shortDate(Day(workout.startedAt))
                    let sets = LiftText.set(prior, mode: match.loadMode) + " → " + LiftText.set(best, mode: exercise.loadMode)
                    rows.append(RowItem(exercise.name, sub: dates + " · " + exercise.unit.rawValue + (exercise.loadMode == .timed ? " × seconds" : " × reps"), value: sets))
                    break
                }
            }
        }
        return rows
    }
}
