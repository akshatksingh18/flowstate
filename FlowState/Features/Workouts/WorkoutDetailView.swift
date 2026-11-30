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
        .dockPage()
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
            model = WorkoutDetailModel.make(record: record, day: ref.day, today: Day(.now), detail: detail, anchors: anchors, units: units)
            error = nil
        } catch {
            model = WorkoutDetailModel.make(record: record, day: ref.day, today: Day(.now), detail: WorkoutDetail(), anchors: anchors,
                                            units: units)
            self.error = "The workout's samples couldn't be read from Health: \(error.localizedDescription)"
        }
    }

    @ViewBuilder
    private func content(_ model: WorkoutDetailModel) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                if model.route.count >= 2 { RouteView(points: model.route).frame(height: 160) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 12) {
                    ForEach(model.stats.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.stats[index].value).font(Theme.number(17))
                            Text(model.stats[index].label).font(.system(size: 11.5)).foregroundStyle(Theme.text2)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }

        if !model.splits.isEmpty { splits(model) }

        if !model.zones.isEmpty {
            let total = model.zones.reduce(0, +)
            Panel("Heart-rate zones", footer: model.zoneFootnote) {
                ProportionBar(parts: model.zones.indices.map { index in
                    ProportionBar.Part(name: WorkoutDetailModel.zoneNames[index], value: model.zones[index] / total,
                                       color: Theme.strain.opacity(0.3 + 0.175 * Double(index)),
                                       detail: "\(Format.number(model.zones[index] / 60, digits: (1..<600).contains(model.zones[index]) ? 1 : 0)) min")
                })
            }
        }

        if let best = model.bestFiveKm {
            RowsPanel("Best effort", items: [RowItem("Fastest 5 km in this workout", value: Format.elapsed(best))])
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
