import Charts
import SwiftUI

/// Train's Workouts page: the last seven days, the workouts by week, bests and the pace trend.
struct WorkoutsView: View {
    private struct Reload: Equatable {
        let revision: Int
        let weekday: Int
        let units: Units
    }

    let sync: HealthSync
    let data: ScreenData

    @State private var model: WorkoutsModel?
    @State private var effort: WorkoutsModel.Effort?
    @State private var effortError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if let model {
                content(model)
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
            }
        }
        .task(id: Reload(revision: sync.revision, weekday: data.preferences.weekday, units: units)) {
            let model = WorkoutsModel.make(history: sync.history, profile: sync.profile, today: Day(.now),
                                           weekday: data.preferences.weekday, units: units)
            self.model = model
            do {
                let series = try await DemoMode.isOn ? model.effortRuns.map { ($0, DemoData.detail($0).distance) }
                    : WorkoutDetailReader.distances(model.effortRuns)
                effort = WorkoutsModel.effort(series)
                effortError = nil
            } catch {
                effortError = "Run distances couldn't be read from Health: \(error.localizedDescription)"
            }
        }
    }

    private var units: Units { data.preferences.units }

    @ViewBuilder
    private func content(_ model: WorkoutsModel) -> some View {
        if model.weeks.isEmpty {
            Panel("Workouts") {
                Text("No workouts yet. Runs, walks and other sessions recorded with Apple's Workout app appear here next time you open FlowState.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if let recent = model.recent { recentPanel(recent) }
        ForEach(model.weeks, id: \.title) { week in list(week) }
        bests(model)
        if let trend = model.paceTrend { paceTrend(trend) }
        if let effortError { Text(effortError).font(.caption).foregroundStyle(Theme.red) }
        if !model.weeks.isEmpty { HowLink(how: .workouts(units: units)) }
    }

    private func recentPanel(_ recent: RecentWorkouts) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 0) {
                    ForEach(recent.days, id: \.day) { mark in
                        VStack(spacing: 5) {
                            Text(mark.label).font(Theme.font(11)).foregroundStyle(Theme.text2)
                            WorkoutSymbol(activity: mark.activity)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(mark.label), \(mark.activity.map { Format.activity($0) } ?? "no workout")")
                    }
                }
                .dynamicTypeSize(...TextSize.largestInTables)
                VStack(alignment: .leading, spacing: 3) {
                    Text(recent.headline).font(Theme.font(17, weight: .semibold))
                    if let detail = recent.detail { Text(detail).font(Theme.font(13.5)).foregroundStyle(Theme.text2) }
                }
            }
        }
    }

    private func list(_ week: WorkoutsModel.Week) -> some View {
        Panel(week.title, trailing: week.total, flush: true) {
            ForEach(week.items.indices, id: \.self) { index in
                let item = week.items[index]
                NavigationLink(value: item.ref) {
                    HStack(spacing: 12) {
                        WorkoutSymbol(activity: item.ref.activity)
                        RowView(item: RowItem(item.name, sub: item.sub, value: item.strain.map { Format.number($0, digits: 1) } ?? "—",
                                              unit: "strain"))
                        Image(systemName: "chevron.right").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.text2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < week.items.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
    }

    @ViewBuilder
    private func bests(_ model: WorkoutsModel) -> some View {
        let items = bestItems(model)
        if !items.isEmpty {
            RowsPanel("Personal bests", items: items)
        }
    }

    private func bestItems(_ model: WorkoutsModel) -> [RowItem] {
        var items: [RowItem] = []
        if let effort {
            let sub = effort.latestRank.map { "Newest run: \($0 == 1 ? "fastest" : "\(Format.ordinal($0)) fastest")" }
                ?? "Fastest stretch of any run"
            items.append(RowItem("5 km", sub: sub, value: Format.elapsed(effort.best)))
        }
        if let longest = model.bests.longestRun {
            items.append(RowItem("Longest run", sub: Format.shortDate(longest.day), value: units.distanceText(longest.metres, digits: 1),
                                 unit: units.distanceName))
        }
        if model.bests.bestMonthRuns > 0 {
            items.append(RowItem("Runs this month", sub: "Best month: \(model.bests.bestMonthRuns)", value: "\(model.bests.runsThisMonth)",
                                 viz: AnyView(MeterBar(fraction: Double(model.bests.runsThisMonth) / Double(model.bests.bestMonthRuns), color: Theme.strain, width: 60))))
        }
        return items
    }

    private func paceTrend(_ trend: WorkoutsModel.PaceTrend) -> some View {
        let units = self.units
        let first = units.pace(perKilometre: trend.weeks.first?.pace ?? 0)
        let last = units.pace(perKilometre: trend.weeks.last?.pace ?? 0)
        return Panel("Pace at the same heart rate",
                     footer: "At \(Format.number(trend.reference)) bpm: \(Format.elapsed(first)) to \(Format.elapsed(last)) /\(units.distanceName) (estimate).") {
            Chart(trend.weeks, id: \.weekStart) { week in
                LineMark(x: .value("Week", week.weekStart.start()), y: .value("Pace", units.pace(perKilometre: week.pace)))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Theme.strain)
                PointMark(x: .value("Week", week.weekStart.start()), y: .value("Pace", units.pace(perKilometre: week.pace)))
                    .symbolSize(18)
                    .foregroundStyle(Theme.strain)
            }
            .chartYScale(domain: .automatic(includesZero: false, reversed: true))
            .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
            .chartXAxis { dayAxis() }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(Theme.line)
                    AxisValueLabel {
                        if let seconds = value.as(Double.self) {
                            Text(Format.elapsed(seconds)).font(.system(size: 11)).foregroundStyle(Theme.text2)
                        }
                    }
                }
            }
            .frame(height: 130)
            .dynamicTypeSize(...TextSize.largestInCharts)
        }
    }
}

/// A workout's symbol in a circle; an empty circle for a day without one.
struct WorkoutSymbol: View {
    let activity: UInt?

    var body: some View {
        Circle()
            .fill(activity == nil ? Theme.track : Theme.strain.opacity(0.16))
            .frame(width: 34, height: 34)
            .overlay {
                if let activity {
                    Image(systemName: Format.activitySymbol(activity)).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.strain)
                }
            }
            .accessibilityHidden(true)
    }
}
