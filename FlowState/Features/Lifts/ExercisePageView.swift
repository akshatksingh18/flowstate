import Charts
import SwiftUI

/// One exercise of the library: its estimated max or best set over its sessions, its records,
/// its note and every session; the menu merges it into another exercise (`MergeExerciseView`).
struct ExercisePageView: View {
    enum Measure: String, CaseIterable, Identifiable {
        case estimate = "Estimated max"
        case best = "Best set"

        var id: String { rawValue }
    }

    let data: ScreenData
    let entryID: String

    @Environment(\.dismiss) private var dismiss
    @State private var library: LiftLibrary?
    @State private var note: String?
    @State private var measure = Measure.estimate
    @State private var merging = false
    @State private var merged = false

    var body: some View {
        let entry = library?.entry(entryID)
        List {
            if let entry {
                progress(entry)
                records(entry)
                if let note, !note.isEmpty {
                    Section("Note") { Text(note).font(Theme.font(14)) }.listRowBackground(Theme.surface)
                }
                sessions(entry)
            } else if library != nil {
                Text("This exercise is no longer in the log.").foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
            } else {
                ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear)
            }
            if let error = data.error {
                Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .listGutter()
        .tabPage()
        .navigationTitle(entry?.exercise.name ?? "Exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let entry {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Merge into…", systemImage: "arrow.triangle.merge") { merging = true }
                            .disabled(library?.mergeTargets(for: entry).isEmpty ?? true)
                    } label: {
                        Image(systemName: "ellipsis.circle").accessibilityLabel("More")
                    }
                }
            }
        }
        .sheet(isPresented: $merging, onDismiss: { if merged { dismiss() } }) {
            if let entry, let library {
                MergeExerciseView(data: data, source: entry, targets: library.mergeTargets(for: entry)) { merged = true }
            }
        }
        .task(id: data.revision) {
            let lifts = data.lifts()
            let built = LiftLibrary(finished: lifts.finished, splits: lifts.splits)
            library = built
            note = built.entry(entryID).flatMap { lifts.note($0.exercise.name) }
        }
    }

    // MARK: Progress

    private func progress(_ entry: LiftLibrary.Entry) -> some View {
        // Seconds estimate no max.
        let timed = entry.exercise.loadMode == .timed
        let measure = timed ? Measure.best : self.measure
        let points = Self.points(entry, measure)
        let unit = entry.exercise.unit.rawValue
        return Section {
            if !timed {
                Picker("Show", selection: $measure) {
                    ForEach(Measure.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if let newest = points.last {
                VStack(alignment: .leading, spacing: 2) {
                    Text(measure == .estimate ? "\(Format.number(newest.value)) \(unit)" : newest.label)
                        .font(Theme.number(24, weight: .bold))
                    Text(measure == .estimate ? "estimated max, \(LiftText.when(newest.date, now: .now))"
                         : "best set, \(LiftText.when(newest.date, now: .now))")
                        .font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                .accessibilityElement(children: .combine)
            }
            if points.count >= 2 {
                ExerciseChart(points: points, color: Theme.train)
            } else {
                Text(points.isEmpty ? "No set of 10 reps or fewer to estimate from yet." : "The chart starts at a second session.")
                    .font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            if let trend = LiftText.trendLine(entry.trend, mode: entry.exercise.loadMode) {
                Text(trend).font(Theme.font(14))
            }
        } footer: {
            Text(measure == .estimate
                 ? "Each session's best set as an estimated one-rep \(StrengthTrend.wholeLoad(1, entry.exercise) == nil ? "load on this setup" : "max") (Epley, sets of 10 reps or fewer). An estimate, not a test."
                 : "The best set of each session: \(timed ? "the heaviest, then the longest" : "the heaviest for its reps"). Warm-ups and drop sets are left out.")
                .foregroundStyle(Theme.text2)
        }
        .listRowBackground(Theme.surface)
    }

    /// The chart's points, oldest first.
    static func points(_ entry: LiftLibrary.Entry, _ measure: Measure) -> [ExerciseChart.Point] {
        let mode = entry.exercise.loadMode
        return entry.sessions.reversed().compactMap { session in
            switch measure {
            case .estimate:
                guard let score = session.score else { return nil }
                return ExerciseChart.Point(date: session.date, value: StrengthTrend.wholeLoad(score, entry.exercise) ?? score,
                                           label: Format.number(StrengthTrend.wholeLoad(score, entry.exercise) ?? score))
            case .best:
                let load = session.best.load
                return ExerciseChart.Point(date: session.date, value: load > 0 && mode != .timed ? load : Double(session.best.reps),
                                           label: LiftText.set(session.best, mode: mode))
            }
        }
    }

    // MARK: Records and sessions

    @ViewBuilder
    private func records(_ entry: LiftLibrary.Entry) -> some View {
        let mode = entry.exercise.loadMode
        let unit = entry.exercise.unit.rawValue
        if entry.heaviest != nil || entry.mostReps != nil {
            Section("Records") {
                if let heaviest = entry.heaviest {
                    RowView(item: RowItem("Heaviest", sub: LiftText.when(heaviest.date, now: .now).capitalizedFirst,
                                          value: LiftText.set(heaviest.set, mode: mode), unit: unit))
                }
                if let most = entry.mostReps {
                    RowView(item: RowItem(mode == .timed ? "Longest" : "Most reps", sub: LiftText.when(most.date, now: .now).capitalizedFirst,
                                          value: LiftText.set(most.set, mode: mode), unit: most.set.load > 0 ? unit : nil))
                }
            }
            .listRowBackground(Theme.surface)
        }
    }

    private func sessions(_ entry: LiftLibrary.Entry) -> some View {
        let mode = entry.exercise.loadMode
        return Section {
            ForEach(entry.sessions.indices, id: \.self) { index in
                let session = entry.sessions[index]
                RowView(item: RowItem(LiftText.when(session.date, now: .now).capitalizedFirst,
                                      sub: session.exercise.working.map { LiftText.set($0, mode: mode) }.joined(separator: ", ")))
            }
        } header: {
            Text("Sessions")
        } footer: {
            Text("\(LiftText.mode(mode)) · \(entry.exercise.unit.rawValue)\(entry.exercise.equipmentNote.isEmpty ? "" : " · \(entry.exercise.equipmentNote)")")
                .foregroundStyle(Theme.text2)
        }
        .listRowBackground(Theme.surface)
    }
}

/// An exercise's sessions as a line, with the value under a finger.
struct ExerciseChart: View {
    struct Point: Equatable {
        let date: Date
        let value: Double
        /// What the bubble shows.
        let label: String
    }

    let points: [Point]
    let color: Color

    @State private var chosenDate: Date?

    var body: some View {
        let picked = chosenDate.flatMap { date in
            ChartReading.nearest(points, to: date.timeIntervalSinceReferenceDate) { $0.date.timeIntervalSinceReferenceDate }
        }.map { points[$0] }
        Chart {
            ForEach(points.indices, id: \.self) { index in
                LineMark(x: .value("Date", points[index].date), y: .value("Value", points[index].value))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(color)
                PointMark(x: .value("Date", points[index].date), y: .value("Value", points[index].value))
                    .symbolSize(18)
                    .foregroundStyle(color)
            }
            if let picked {
                readingRule(x: picked.date, ChartBubble(value: picked.label, when: Format.shortDate(Day(picked.date))))
            }
        }
        .chartXSelection(value: $chosenDate)
        .sensoryFeedback(.selection, trigger: picked?.date)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 150)
        .dynamicTypeSize(...TextSize.largestInCharts)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("From \(points.first?.label ?? "") to \(points.last?.label ?? "") over \(points.count) sessions")
    }
}
