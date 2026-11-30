import Charts
import SwiftUI

/// The Body tab: the weight's 7-day mean and trend against the body goal, the 12-week chart,
/// weekly change, tape measurements, progress photos, and the scale against the food log.
struct BodyView: View {
    private struct Reload: Equatable {
        let revision: Int
        let writes: Int
    }

    private enum Sheet: String, Identifiable {
        case weigh, tape, camera, goal
        var id: String { rawValue }
    }

    let sync: HealthSync
    let data: ScreenData

    @State private var records: ScreenData.BodyRecords?
    @State private var model: BodyModel?
    @State private var sheet: Sheet?
    @State private var comparing = false
    @State private var deletingPhoto: ProgressPhoto?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let model, let records { content(model, records) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .dockPage()
            .navigationTitle("Body")
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Goal") { sheet = .goal } }
            }
            .task(id: Reload(revision: sync.revision, writes: data.revision)) {
                let today = Day(.now)
                let loaded = data.body(on: today, profile: sync.profile, history: sync.history)
                records = loaded
                model = BodyModel.make(loaded, today: today, weekday: data.preferences.weekday, unit: data.preferences.massUnit,
                                       length: data.preferences.length, units: data.preferences.units)
            }
            .navigationDestination(isPresented: $comparing) {
                PhotoCompareView(photos: records?.photos ?? [], readings: records?.readings ?? [], unit: data.preferences.massUnit)
            }
            .demoPage("weigh-ins") { WeighInsView(data: data) }
            .sheet(item: $sheet) { which in
                switch which {
                case .weigh:
                    WeighInView(data: data, last: records?.readings.max { $0.measuredAt < $1.measuredAt }) { sheet = nil }
                        .presentationDetents([.medium, .large])
                case .tape:
                    NavigationStack { MeasurementsView(data: data, sessions: records?.measurements ?? []) { sheet = nil } }
                case .camera:
                    ProgressCameraView(data: data, photos: records?.photos ?? []) { sheet = nil }
                case .goal:
                    NavigationStack {
                        BodyGoalView(data: data, records: records ?? .empty) { sheet = nil }
                    }
                }
            }
            .confirmationDialog("Delete this photo?", isPresented: Binding(get: { deletingPhoto != nil }, set: { if !$0 { deletingPhoto = nil } }),
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let photo = deletingPhoto { data.deletePhoto(photo.id) }
                    deletingPhoto = nil
                }
            } message: {
                Text("It is removed from FlowState; it was never in the photo library.")
            }
        }
    }

    @ViewBuilder
    private func content(_ model: BodyModel, _ records: ScreenData.BodyRecords) -> some View {
        hero(model)

        Panel("Weight, 12 weeks", trailing: "7-day mean",
              footer: "Dots: weigh-ins. Line: 7-day mean.\(model.target.isEmpty ? "" : " Dashed: the goal's rate.") Written to Apple Health.") {
            if model.dots.isEmpty {
                Text("No weigh-ins in the last 12 weeks.").font(.system(size: 14)).foregroundStyle(Theme.text2)
            } else {
                weightChart(model)
            }
            if !records.readings.isEmpty {
                Rectangle().fill(Theme.line).frame(height: 1).padding(.top, 12)
                NavigationLink {
                    WeighInsView(data: data)
                } label: {
                    HStack {
                        Text("All weigh-ins").font(.system(size: 15))
                        Spacer()
                        Text("\(records.readings.count)").font(Theme.number(14, weight: .regular)).foregroundStyle(Theme.text2)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text2)
                    }
                    .padding(.top, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }

        if !model.weeks.isEmpty {
            Panel("Weekly change", trailing: model.unit.rawValue, footer: model.weeksFooter) { weeklyChart(model) }
        }

        measurements(model)
        photos(model, records)

        Panel("Scale against the food log", footer: model.scaleNote, flush: !model.scale.isEmpty) {
            if model.scale.isEmpty {
                Text("Not enough food logged yet.").font(.system(size: 14)).foregroundStyle(Theme.text2)
            }
            ForEach(model.scale.indices, id: \.self) { index in
                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                RowView(item: RowItem(model.scale[index].label, value: model.scale[index].value))
            }
        }
    }

    private func hero(_ model: BodyModel) -> some View {
        Panel {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    if let hero = model.hero {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(hero.value).font(Theme.number(52, weight: .bold))
                            Text(model.unit.rawValue).font(.system(size: 17)).foregroundStyle(Theme.text2)
                        }
                        Text(hero.caption).font(.caption).foregroundStyle(Theme.text2)
                        Text(hero.trend).font(.system(size: 15, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                        Text(hero.goal).font(.system(size: 13.5)).foregroundStyle(Theme.text2)
                    } else {
                        Text("No weigh-ins yet").font(.system(size: 20, weight: .semibold))
                        Text("Tap + to log your weight; it is written to Apple Health too.")
                            .font(.system(size: 13.5)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Button { sheet = .weigh } label: {
                    Image(systemName: "plus").font(.system(size: 18, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.surfaceHigh))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
                .accessibilityLabel("Log a weigh-in")
            }
        }
    }

    private func weightChart(_ model: BodyModel) -> some View {
        let calendar = Calendar.current
        return Chart {
            ForEach(model.dots, id: \.day) { point in
                PointMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Weight", point.value))
                    .symbolSize(14)
                    .foregroundStyle(Theme.text2.opacity(0.55))
            }
            ForEach(model.mean, id: \.day) { point in
                LineMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Mean", point.value), series: .value("Line", "mean"))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .foregroundStyle(Theme.accent)
            }
            ForEach(model.target, id: \.day) { point in
                LineMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Goal", point.value), series: .value("Line", "goal"))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .foregroundStyle(Theme.text2)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
        .chartXAxis {
            AxisMarks(preset: .aligned, values: .stride(by: .day, count: 28)) { _ in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 170)
    }

    private func weeklyChart(_ model: BodyModel) -> some View {
        Chart(model.weeks, id: \.start) { week in
            BarMark(x: .value("Week", week.label), y: .value("Change", week.change), width: .ratio(0.6))
                .cornerRadius(2)
                .foregroundStyle(week.onTarget ? Theme.accent : Theme.text2.opacity(0.6))
            RuleMark(y: .value("Zero", 0)).foregroundStyle(Theme.line)
        }
        .chartXAxis {
            AxisMarks(values: sparseIndices(model.weeks.count, every: 3).map { model.weeks[$0].label }) { value in
                AxisValueLabel(collisionResolution: .disabled) {
                    if let label = value.as(String.self) {
                        Text(label).font(.system(size: 10)).foregroundStyle(Theme.text2).fixedSize()
                    }
                }
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 110)
    }

    private func measurements(_ model: BodyModel) -> some View {
        Panel("Measurements", trailing: model.tapeDay, flush: true) {
            if model.sites.isEmpty {
                RowView(item: RowItem("No measurements yet", sub: "Every site on one form, in \(model.length == .cm ? "centimetres" : "inches")."))
            }
            ForEach(model.sites.indices, id: \.self) { index in
                let site = model.sites[index]
                RowView(item: RowItem(site.site.name, sub: site.sub, value: site.value, unit: model.length.rawValue,
                                      viz: site.trend.count >= 2 ? AnyView(Sparkline(values: site.trend, color: Theme.accent, width: 60, height: 22)) : nil))
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            Button { sheet = .tape } label: {
                Label("Measure", systemImage: "ruler").font(.system(size: 15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
        }
    }

    private func photos(_ model: BodyModel, _ records: ScreenData.BodyRecords) -> some View {
        Panel("Progress photos",
              footer: "Kept only in FlowState, re-encoded without location or camera data, never in the photo library. Long-press a photo to delete it.") {
            if model.photoSets.isEmpty {
                Text("Front, side and back, with last time's photo faint on top to line up the next.")
                    .font(.system(size: 14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            }
            ForEach(model.photoSets, id: \.day) { set in
                Text(set.label).font(.caption).foregroundStyle(Theme.text2).padding(.bottom, 6)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(set.photos) { photo in
                        PhotoThumbnail(photo: photo)
                            .aspectRatio(3 / 4, contentMode: .fit)
                            .overlay(alignment: .bottomLeading) {
                                Text(photo.pose.name).font(.system(size: 11, weight: .semibold))
                                    .padding(.horizontal, 6).padding(.vertical, 3)
                                    .background(Capsule().fill(.black.opacity(0.55)))
                                    .padding(6)
                            }
                            .contextMenu {
                                Button(role: .destructive) { deletingPhoto = photo } label: { Label("Delete", systemImage: "trash") }
                            }
                    }
                }
                .padding(.bottom, 12)
            }
            HStack(spacing: 8) {
                photoButton("Take photos", "camera") { sheet = .camera }
                if records.photos.count >= 2 { photoButton("Compare", "square.split.2x1") { comparing = true } }
            }
        }
    }

    private func photoButton(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(Theme.surfaceHigh))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }
}
