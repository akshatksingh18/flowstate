import SwiftUI

/// One workout: route, stats, splits, heart-rate zones and its fastest 5 km.
struct WorkoutDetailView: View {
    private struct Reload: Equatable {
        let revision: Int
        let units: Units
    }

    let sync: HealthSync
    let data: ScreenData
    let ref: WorkoutRef

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var model: WorkoutDetailModel?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model { content(model) } else if error == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                if let error { Text(error).font(.caption).foregroundStyle(Theme.red) }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle(model?.title ?? "Workout")
        .navigationBarTitleDisplayMode(.inline)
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
        do {
            let detail = try await DemoMode.isOn ? DemoData.detail(record) : WorkoutDetailReader.detail(record)
            model = WorkoutDetailModel.make(record: record, day: ref.day, today: Day(.now), detail: detail, anchors: anchors, units: units,
                                            runs: RunJump.runs(sync.history))
            error = nil
        } catch {
            model = WorkoutDetailModel.make(record: record, day: ref.day, today: Day(.now), detail: WorkoutDetail(), anchors: anchors,
                                            units: units, runs: RunJump.runs(sync.history))
            self.error = "The workout's samples couldn't be read from Health: \(error.localizedDescription)"
        }
    }

    @ViewBuilder
    private func content(_ model: WorkoutDetailModel) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                if model.route.count >= 2 { RouteView(points: model.route).frame(height: 160) }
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

        if let jump = model.jump { NoteLabel(title: jump.title, sub: jump.sub, opens: false) }

        if !model.splits.isEmpty { splits(model) }

        if !model.zones.isEmpty { zones(model.zones) }

        if let best = model.bestFiveKm {
            RowsPanel("Best effort", items: [RowItem("Fastest 5 km in this workout", value: Format.elapsed(best))])
        }

        if let how = model.how { HowLink(how: how) }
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

/// The route as a line on the panel, no map: map tiles would be a network request.
struct RouteView: View {
    let points: [RoutePoint]

    var body: some View {
        Canvas { context, size in
            let latitudes = points.map(\.latitude), longitudes = points.map(\.longitude)
            guard let south = latitudes.min(), let north = latitudes.max(),
                  let west = longitudes.min(), let east = longitudes.max() else { return }
            // Longitude degrees shrink with latitude; scale both axes alike so the shape is true.
            let squeeze = cos((south + north) / 2 * .pi / 180)
            let width = max(1e-9, (east - west) * squeeze), height = max(1e-9, north - south)
            let scale = min((size.width - 20) / width, (size.height - 20) / height)
            let offsetX = (size.width - width * scale) / 2, offsetY = (size.height - height * scale) / 2
            let mapped = points.map {
                CGPoint(x: offsetX + ($0.longitude - west) * squeeze * scale, y: offsetY + (north - $0.latitude) * scale)
            }
            var path = Path()
            path.addLines(mapped)
            context.stroke(path, with: .color(Theme.strain), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            if let start = mapped.first {
                let dot = Path(ellipseIn: CGRect(x: start.x - 5, y: start.y - 5, width: 10, height: 10))
                context.fill(dot, with: .color(Theme.page))
                context.stroke(dot, with: .color(Theme.strain), lineWidth: 2.5)
            }
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.text.opacity(0.06)))
        .accessibilityLabel("Route")
    }
}
