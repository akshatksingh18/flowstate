import Charts
import SwiftUI

/// The Trends tab: one metric over 7 days, 30 days or 3 months with its average, low, high and
/// latest, and every other metric over the same range below.
struct TrendsView: View {
    private struct Reload: Equatable {
        let revision: Int
        let writes: Int
    }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    @State private var model: TrendsModel?
    @State private var metric: TrendsModel.Metric = .hrv
    @State private var range: TrendsModel.Range = .month

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .dockPage()
            .navigationTitle("Trends")
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .task(id: Reload(revision: sync.revision, writes: data.revision)) {
                let today = Day(.now)
                let records = data.trends(on: today, days: TrendsModel.days)
                model = TrendsModel.make(history: sync.history, readings: records.readings, eaten: records.eaten,
                                         profile: sync.profile, today: today, unit: data.preferences.massUnit, units: data.preferences.units)
            }
        }
    }

    @ViewBuilder
    private func content(_ model: TrendsModel) -> some View {
        Text("Pick a number to see how it has changed.").font(.system(size: 14)).foregroundStyle(Theme.text2)
        chips

        Picker("Range", selection: $range) {
            ForEach(TrendsModel.Range.allCases, id: \.self) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)

        let summary = model.summary(metric, range)
        let unit = model.units[metric] ?? ""
        Panel(metric.rawValue, trailing: unit.isEmpty ? nil : unit, footer: summary.values.isEmpty ? nil : TrendsModel.footer) {
            if summary.values.isEmpty {
                Text(model.empty(metric, range)).font(.system(size: 14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                chart(summary)
                stats(summary)
            }
        }

        Panel("Everything else", flush: true) {
            let others = TrendsModel.Metric.allCases.filter { $0 != metric }
            ForEach(others.indices, id: \.self) { index in
                let other = model.summary(others[index], range)
                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                Button { metric = others[index] } label: {
                    RowView(item: RowItem(others[index].rawValue, sub: other.average.map { "Average \($0)" } ?? "Nothing yet",
                                          value: other.latest ?? "—", unit: model.units[others[index]].flatMap { $0.isEmpty || other.latest == nil ? nil : $0 },
                                          viz: other.values.count >= 2
                                              ? AnyView(Sparkline(values: other.values.map(\.value), color: Self.color(others[index]), width: 60, height: 22))
                                              : nil))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TrendsModel.Metric.allCases, id: \.self) { item in
                    let color = Self.color(item)
                    Button { metric = item } label: {
                        Text(item.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(item == metric ? color.opacity(0.22) : Theme.surfaceHigh))
                            .foregroundStyle(item == metric ? color : Theme.text)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item == metric ? .isSelected : [])
                }
            }
        }
    }

    private func chart(_ summary: TrendsModel.Summary) -> some View {
        let calendar = Calendar.current
        let color = Self.color(summary.metric)
        let domain = TrendsModel.domain(summary.values.map(\.value))
        return Chart(summary.values, id: \.day) { point in
            AreaMark(x: .value("Day", point.day.start(calendar: calendar)), yStart: .value("Base", domain.lowerBound), yEnd: .value("Value", point.value))
                .interpolationMethod(.monotone)
                .foregroundStyle(color.opacity(0.12))
            LineMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Value", point.value))
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .foregroundStyle(color)
            if range != .quarter {
                PointMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Value", point.value))
                    .symbolSize(14)
                    .foregroundStyle(color)
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
        .chartXAxis { axis }
        .chartYAxis { valueAxis() }
        .frame(height: 170)
    }

    /// Weekdays over 7 days, weekly dates over 30, months over 3 months; edge labels stay inside.
    private var axis: some AxisContent {
        let (component, count): (Calendar.Component, Int) = range == .quarter ? (.month, 1) : (.day, range == .week ? 1 : 7)
        let style: Date.FormatStyle = range == .week ? .dateTime.weekday(.abbreviated)
            : range == .month ? .dateTime.month(.abbreviated).day() : .dateTime.month(.abbreviated)
        return AxisMarks(preset: .aligned, values: .stride(by: component, count: count)) { _ in
            AxisGridLine().foregroundStyle(Theme.line)
            AxisValueLabel(format: style).foregroundStyle(Theme.text2)
        }
    }

    private func stats(_ summary: TrendsModel.Summary) -> some View {
        HStack(alignment: .top, spacing: 8) {
            stat(summary.average, "Average")
            stat(summary.low, "Low")
            stat(summary.high, "High")
            stat(summary.latest, summary.latestDay.map { "Latest, \($0)" } ?? "Latest")
        }
        .padding(.top, 14)
    }

    private func stat(_ value: String?, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value ?? "—").font(Theme.number(17, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.system(size: 11.5)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func color(_ metric: TrendsModel.Metric) -> Color {
        switch TrendsModel.family(metric) {
        case .recovery: Theme.recovery
        case .strain: Theme.strain
        case .sleep: Theme.sleep
        case .accent: Theme.accent
        }
    }
}
