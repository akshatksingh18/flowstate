import SwiftUI

/// One workout: route by pace, stats, the run's heart rate and pace, effort, splits, heart-rate zones
/// and its fastest 5 km.
struct WorkoutDetailView: View {
    private struct Reload: Equatable {
        let revision: Int
        let units: Units
    }

    let sync: HealthSync
    let data: ScreenData
    let ref: WorkoutRef
    /// Demo screenshots only: the shared image in place of the page.
    var showsShareCard = false

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var model: WorkoutDetailModel?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model, showsShareCard { ShareCardView(card: model.shareCard).frame(maxWidth: .infinity) }
                else if let model { content(model) } else if error == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                if let error { Text(error).font(.caption).foregroundStyle(Theme.red) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle(model?.title ?? "Workout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let model { ToolbarItem(placement: .topBarTrailing) { ShareCardButton(card: model.shareCard, quiet: data.preferences.quiet) } }
        }
        .task(id: Reload(revision: sync.revision, units: units)) { await load() }
    }

    private var units: Units { data.preferences.units }

    private func load() async {
        let units = self.units
        guard let record = sync.history.first(where: { $0.day == ref.day })?.workouts.first(where: ref.matches) else {
            error = "This workout is no longer in Apple Health."
            return
        }
        let history = ScoreHistory(sync.history)
        let anchors = Strain.anchors(ref.day, history: history, profile: sync.profile).value
        let strain = Strain.compute(ref.day, history: history, profile: sync.profile).value?
            .workouts.first { $0.record.start == record.start }?.strain
        do {
            let detail = try await DemoMode.isOn ? DemoData.detail(record) : WorkoutDetailReader.detail(record)
            model = WorkoutDetailModel.make(record: record, day: ref.day, today: Day(.now), detail: detail, anchors: anchors, units: units,
                                            runs: RunJump.runs(sync.history), strain: strain)
            error = nil
        } catch {
            model = WorkoutDetailModel.make(record: record, day: ref.day, today: Day(.now), detail: WorkoutDetail(), anchors: anchors,
                                            units: units, runs: RunJump.runs(sync.history))
            self.error = "The workout's samples couldn't be read from Health: \(HealthProblem.words(error))"
        }
    }

    @ViewBuilder
    private func content(_ model: WorkoutDetailModel) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                if model.route.count >= 2 {
                    RouteView(points: model.route, shares: model.routeShares).frame(height: 170)
                    if !model.routeShares.isEmpty { RouteKey() }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: typeSize.isAccessibilitySize ? 2 : 3), alignment: .leading, spacing: 12) {
                    ForEach(model.stats.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.stats[index].value).font(Theme.number(17))
                            Text(model.stats[index].label).font(Theme.font(11.5)).foregroundStyle(Theme.text2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }

        if let record = sync.history.first(where: { $0.day == ref.day })?.workouts.first(where: ref.matches),
           let earlier = WorkoutDetailModel.earlierRun(record, runs: RunJump.runs(sync.history)),
           let previousDistance = earlier.record.distance, let distance = record.distance,
           let previous = Format.pace(seconds: earlier.record.end.timeIntervalSince(earlier.record.start), metres: previousDistance, units: units),
           let current = Format.pace(seconds: record.end.timeIntervalSince(record.start), metres: distance, units: units) {
            Panel("Similar run", footer: "Most recent earlier run within 5% of this distance. Terrain and effort can differ.") {
                NavigationLink {
                    WorkoutDetailView(sync: sync, data: data, ref: WorkoutRef(day: earlier.day, record: earlier.record))
                } label: {
                    RowView(item: RowItem("Pace per " + units.distanceName, sub: Format.shortDate(earlier.day) + " → " + Format.shortDate(ref.day),
                                          value: previous + " → " + current))
                }.buttonStyle(.plain)
            }
        }
        if let jump = model.jump { NoteLabel(title: jump.title, sub: jump.sub, opens: false) }

        if model.trace.count >= 4 {
            Panel("Over the run", trailing: units.distanceName, footer: "Higher is faster for pace. Shaded: the route's height.") {
                OverTheRunChart(trace: model.trace, units: units)
            }
        }

        if let effort = model.effort {
            RowsPanel("How hard it was", footer: effort.footer, items: [
                RowItem("Effort", sub: effort.sub, value: Format.number(effort.value), unit: "of 10", viz: AnyView(EffortSteps(value: effort.value))),
            ] + (effort.strain.map { [RowItem("Strain", sub: "From your heart rate", value: Format.number($0, digits: 1), unit: "of 21")] } ?? []))
        }

        if !model.splits.isEmpty { splits(model) }

        if model.heartRuns.count >= 1 || model.recovery != nil { heart(model) }

        if !model.zones.isEmpty { zones(model.zones) }

        if model.hasNoHeartRate {
            Text("No heart rate was recorded, so there's no strain or heart-rate zones for this workout.")
                .font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }

        if let best = model.bestFiveKm {
            RowsPanel("Best effort", items: [RowItem("Fastest 5 km in this workout", value: Format.elapsed(best))])
        }

        if let how = model.how { HowLink(how: how) }
    }

    /// The heart-rate line by zone, then the Watch's one-minute recovery after the workout.
    private func heart(_ model: WorkoutDetailModel) -> some View {
        Panel("Heart rate", footer: model.heartRuns.isEmpty ? nil : "The line takes each zone's colour, as in Heart-rate zones.") {
            VStack(alignment: .leading, spacing: 12) {
                if model.heartRuns.flatMap(\.points).count >= 2 { WorkoutHeartChart(runs: model.heartRuns) }
                if let recovery = model.recovery {
                    RowView(item: RowItem("Recovery after", sub: WorkoutDetailModel.recoveryWords(recovery),
                                          value: Format.number(recovery), unit: "bpm"))
                }
            }
        }
    }

    private func zones(_ zones: [WorkoutDetailModel.Zone]) -> some View {
        Panel("Heart-rate zones", trailing: WorkoutDetailModel.mostTime(zones)) {
            VStack(spacing: 12) {
                ForEach(zones, id: \.number) { zone in
                    ZoneRow(zone: zone)
                }
            }
            .dynamicTypeSize(...TextSize.largestInTables)
        }
    }

    private func splits(_ model: WorkoutDetailModel) -> some View {
        let paces = model.splits.map(\.pace)
        let slowest = paces.max() ?? 1
        let fastest = paces.min() ?? 0
        return Panel("Splits", footer: WorkoutDetailModel.fastestNote(model.splits, units: units), flush: true) {
            ForEach(model.splits.indices, id: \.self) { index in
                let split = model.splits[index]
                let label = split.metres >= units.distance.metres ? "\(index + 1)" : units.distanceText(split.metres, digits: 2)
                let share = slowest > fastest ? 0.25 + 0.75 * (slowest - split.pace) / (slowest - fastest) : 1
                RowView(item: RowItem("\(units.distanceName) \(label)", value: Format.elapsed(units.pace(perKilometre: split.pace)),
                                      unit: "/\(units.distanceName)",
                                      viz: AnyView(MeterBar(fraction: share, color: Theme.strain, width: 130))))
                if index < model.splits.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
    }
}

/// One zone: its number on its colour, its word, its share and its time.
private struct ZoneRow: View {
    let zone: WorkoutDetailModel.Zone

    @ScaledMetric(relativeTo: .subheadline) private var nameWidth: CGFloat = 58
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 66

    var body: some View {
        let color = Theme.zones[(zone.number - 1) % Theme.zones.count]
        HStack(spacing: 10) {
            Text("\(zone.number)").font(Theme.fixedNumber(13, weight: .bold)).foregroundStyle(.black)
                .frame(width: 24, height: 24)
                .background(Circle().fill(color))
            Text(zone.name).font(Theme.font(14)).frame(width: nameWidth, alignment: .leading)
            GeometryReader { geometry in
                MeterBar(fraction: zone.share, color: color, width: geometry.size.width, height: 10)
            }
            .frame(height: 10)
            Text(zone.time).font(Theme.number(13)).foregroundStyle(zone.seconds > 0 ? Theme.text : Theme.text2)
                .frame(width: timeWidth, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Zone \(zone.number), \(zone.name), \(zone.time)")
    }
}
