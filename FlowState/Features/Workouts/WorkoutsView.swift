import Charts
import SwiftUI

/// Train's Workouts page: the last seven days, the workouts by week (treadmill sessions among them,
/// opening their summary), cardio fitness, bests and the pace trend.
struct WorkoutsView: View {
    private struct Reload: Equatable {
        let revision: Int
        let writes: Int
        let weekday: Int
        let units: Units
    }

    let sync: HealthSync
    let data: ScreenData

    @State private var model: WorkoutsModel?
    @State private var effort: WorkoutsModel.Effort?
    @State private var effortError: String?
    @State private var treadmill: [TreadmillSession] = []
    @State private var treadmillSummary: TreadmillSession?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if let model {
                content(model)
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
            }
        }
        .task(id: Reload(revision: sync.revision, writes: data.revision, weekday: data.preferences.weekday, units: units)) {
            treadmill = data.treadmillSessions()
            let liftDays = Set(data.lifts().finished.map { Day($0.startedAt) })
            let model = WorkoutsModel.make(history: sync.history, profile: sync.profile, today: Day(DemoMode.now),
                                           weekday: data.preferences.weekday, units: units, treadmill: treadmill,
                                           liftDays: liftDays, now: DemoMode.now)
            self.model = model
            do {
                let series = try await DemoMode.isOn ? model.effortRuns.map { ($0, DemoData.detail($0).distance) }
                    : WorkoutDetailReader.distances(model.effortRuns)
                effort = WorkoutsModel.effort(series)
                effortError = nil
            } catch {
                effortError = "Run distances couldn't be read from Health: \(HealthProblem.words(error))"
            }
        }
        .sheet(item: $treadmillSummary) { walk in
            TreadmillSummaryView(data: data, session: walk,
                                 workouts: sync.history.first { $0.day == Day(walk.startedAt) }?.workouts ?? [])
        }
    }

    private var units: Units { data.preferences.units }

    @ViewBuilder
    private func content(_ model: WorkoutsModel) -> some View {
        if model.weeks.isEmpty {
            Panel("Workouts") {
                Text("Record a workout on your Watch, or open Lifts to start a session here.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if let recent = model.recent { recentPanel(recent) }
        if model.activity != nil || model.longestRun != nil || model.intensity != nil || model.load != nil {
            DetailSection("Training insights", symbol: "chart.bar", expanded: DemoMode.page == "training-insights") {
                if let activity = model.activity { ActivityWeekPanel(week: activity) }
                if let longest = model.longestRun { RunLimitPanel(longest: longest, runs: model.recentRuns, units: units) }
                if let intensity = model.intensity { RunIntensityPanel(intensity: intensity).id("intensity") }
                if let load = model.load { StrainWeeksPanel(weeks: load).id("load") }
            }
        }
        if let latest = model.weeks.first { list(latest) }
        if model.weeks.count > 1 {
            DetailSection("Earlier workouts", symbol: "clock.arrow.circlepath", expanded: DemoMode.page == "workout-history") {
                ForEach(model.weeks.dropFirst(), id: \.title) { week in list(week) }
            }
        }
        fitnessRow
        bests(model)
        if let trend = model.paceTrend { paceTrend(trend) }
        if let effortError { Text(effortError).font(.caption).foregroundStyle(Theme.red) }
        if !model.weeks.isEmpty { HowLink(how: .workouts(units: units)) }
    }

    private func recentPanel(_ recent: RecentWorkouts) -> some View {
        let top = max(1, recent.days.map(\.seconds).max() ?? 0)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Last 7 days").font(Theme.font(16, weight: .medium)).foregroundStyle(Theme.text2)
            if recent.activeDays > 0 {
                SideBySide(spacing: 14, from: .xxLarge) {
                    Text(Format.shortDuration(recent.duration)).font(Theme.number(45, weight: .medium))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("of training")
                        Text("across \(recent.activeDays) \(recent.activeDays == 1 ? "day" : "days")")
                    }.font(Theme.font(16)).foregroundStyle(Theme.text2)
                }
            }
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(recent.days, id: \.day) { mark in
                    VStack(spacing: 7) {
                        if let activity = mark.activity {
                            Image(systemName: Format.activitySymbol(activity)).font(.system(size: 16)).foregroundStyle(Theme.strain)
                        }
                        Capsule().fill(mark.activity == nil ? Theme.track : Theme.strain)
                            .frame(width: 18, height: max(4, 72 * CGFloat(mark.seconds / top)))
                        Text(mark.label).font(.system(size: 12)).foregroundStyle(Theme.text2)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(mark.label), \(mark.activity.map { Format.activity($0) } ?? "no workout"), \(Format.duration(mark.seconds))")
                }
            }
            .frame(minHeight: recent.activeDays == 0 ? nil : 118, alignment: .bottom)
            if recent.activeDays == 0 { Text(recent.headline).font(Theme.font(16, weight: .medium)) }
            if let detail = recent.context ?? recent.detail { Text(detail).font(Theme.font(14)).foregroundStyle(Theme.text2) }
        }
        .padding(.top, 8)
    }

    private func list(_ week: WorkoutsModel.Week) -> some View {
        Panel(week.title, trailing: week.total, flush: true) {
            ForEach(week.items.indices, id: \.self) { index in
                let item = week.items[index]
                if let id = item.treadmill {
                    Button { treadmillSummary = treadmill.first { $0.id == id } } label: { row(item) }
                        .buttonStyle(.plain)
                } else {
                    NavigationLink(value: item.ref) { row(item) }
                        .buttonStyle(.plain)
                }
                if index < week.items.count - 1 { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
    }

    /// Cardio fitness and heart-rate recovery, on their own page.
    private var fitnessRow: some View {
        NavigationLink(value: TrainView.Route.fitness) {
            Panel(flush: true) {
                HStack(spacing: 12) {
                    Image(systemName: "heart.text.square").font(Theme.font(18)).foregroundStyle(Theme.heart).accessibilityHidden(true)
                    RowView(item: RowItem(
                        "Fitness", sub: "Cardio fitness and heart-rate recovery from your Watch",
                        viz: AnyView(Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2))
                    ))
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }

    private func row(_ item: WorkoutsModel.Item) -> some View {
        HStack(spacing: 12) {
            WorkoutSymbol(activity: item.ref.activity)
            RowView(item: RowItem(item.name, sub: item.sub, value: item.strain.map { Format.number($0, digits: 1) } ?? "—",
                                  unit: item.treadmill == nil || item.strain != nil ? "strain" : nil))
            Image(systemName: "chevron.right").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.text2)
        }
        .contentShape(Rectangle())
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
