import SwiftUI

/// The Trends tab: a group, one of its metrics over 7 days to a year against what is usual for
/// you, and the group's other metrics below.
struct TrendsView: View {
    private enum Page: Hashable { case chart }

    private struct Reload: Equatable {
        let revision: Int
        let writes: Int
        let days: Int
    }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    @State private var model: TrendsModel?
    @State private var group: TrendsModel.Group = .heart
    @State private var metric: TrendsModel.Metric = .hrv
    @State private var range: TrendsModel.Range = .month
    /// The day a finger rests on.
    @State private var selected: Day?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if data.preferences.gentle {
                        Text("Trends").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
                        FindAnswersLink(data: data, sync: sync)
                        NotesLink(data: data)
                        if let sleep = model?.comparison(.sleep) {
                            Panel("Sleep this past week") { Text(sleep.average).font(Theme.display(32)) }
                        }
                        if let moods = MoodDays.make(history: ScoreHistory(sync.history), today: Day(.now)) { MoodPanel(moods: moods) }
                    } else if let model { content(model) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .tabPage()
            .scrolledTitle("Trends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { QuickLog(data: data, sync: sync) } }
            .navigationDestination(for: Page.self) { _ in chartPage }
            .demoPage("paired-replay") {
                DayReplay(data: data, sync: sync, initial: Day(.now).adding(days: -1), comparing: Day(.now).adding(days: -8))
            }
            .demoPage("chart") { chartPage }
            .demoPage("find-answers") { FindAnswersView(data: data, sync: sync) }
            .navigationDestination(for: MonthReviewRoute.self) { MonthReviewView(sync: sync, data: data, month: $0.month) }
            .demoPage("month-review") { MonthReviewView(sync: sync, data: data, month: Day(DemoMode.now).adding(days: -Day(DemoMode.now).day)) }
            .navigationDestination(for: YearReviewRoute.self) { YearReviewView(sync: sync, data: data, year: $0.year) }
            .demoPage("year-review") { YearReviewView(sync: sync, data: data, year: YearReview.offered(today: Day(DemoMode.now))) }
            .navigationDestination(for: TagsRoute.self) { _ in TagsView(sync: sync, data: data) }
            .demoPage("tags") { TagsView(sync: sync, data: data) }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
        }
        .task(id: Reload(revision: sync.revision, writes: data.revision, days: range.modelDays)) { await load() }
    }

    /// Last year in January, this year so far after.
    private var yearLink: some View {
        let year = YearReview.offered(today: Day(.now))
        return NavigationLink(value: YearReviewRoute(year: year)) {
            Panel(flush: true) {
                HStack(spacing: 12) {
                    Image(systemName: "calendar").font(Theme.font(17)).foregroundStyle(Theme.accent).accessibilityHidden(true)
                    RowView(item: RowItem(
                        year == Day(.now).year ? "\(year) so far" : "Your \(year)",
                        sub: "Recovery by month, running, lifting, sleep and weight",
                        viz: AnyView(Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2))
                    ))
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the year in review")
    }

    private var tagsLink: some View {
        NavigationLink(value: TagsRoute()) {
            Panel(flush: true) {
                HStack(spacing: 12) {
                    Image(systemName: "tag").font(Theme.font(17)).foregroundStyle(Theme.accent).accessibilityHidden(true)
                    RowView(item: RowItem(
                        "Tags", sub: "Your tagged nights against your others, over \(TagEffect.days) days",
                        viz: AnyView(Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2))
                    ))
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens your tags")
    }

    /// The scores behind a metric take time over many days, so the model is made off the main thread.
    private func load() async {
        let today = Day(.now)
        let days = range.modelDays
        let records = data.trends(on: today, days: days)
        var history = sync.history
        if days > TrendsModel.Range.quarter.rawValue { history = await sync.longHistory(days + ScoreHistory.span) }
        let inputs = history
        let profile = sync.profile
        let preferences = data.preferences
        let sleepTarget = preferences.sleepTarget
        let unit = preferences.massUnit
        let units = preferences.units
        let made = await Task.detached(priority: .userInitiated) {
            TrendsModel.make(history: inputs, readings: records.readings, eaten: records.eaten, profile: profile, today: today,
                             days: days, sleepTarget: sleepTarget, unit: unit, units: units)
        }.value
        if !Task.isCancelled { model = made }
    }

    @ViewBuilder
    private func content(_ model: TrendsModel) -> some View {
        let quiet = data.preferences.quiet
        let metrics: [TrendsModel.Metric] = quiet ? [.sleep, .steps, .protein] : [.sleep, .steps, .recovery, .protein, .weight, .strain]
        let changes = metrics.compactMap { model.comparison($0) }
        HStack {
            Text("Trends").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
            Spacer()
            NavigationLink("Review") { WeekView(sync: sync, data: data) }.buttonStyle(TapArea())
        }
        FindAnswersLink(data: data, sync: sync)
        WeeklyInsight(model: model, quiet: quiet, data: data, sync: sync)
        SideBySide(spacing: 14, from: .xxLarge) {
            NotesLink(data: data)
            SideGap()
            NavigationLink { DayReplay(data: data, sync: sync, initial: model.today) } label: {
                Label("Replay a day", systemImage: "book")
            }
            .buttonStyle(TapArea())
        }
        DetailSection("Explore patterns", symbol: "point.3.connected.trianglepath.dotted") {
            NightObservation(data: data, sync: sync)
            SourceNote(sync: sync)
        }
        if !changes.isEmpty {
            DetailSection("All weekly averages", symbol: "chart.bar") {
                ForEach(changes, id: \.metric) { change in comparison(change, today: model.today) }
            }
        }
        Button {
            if let first = changes.first { select(first.metric) }
            path.append(Page.chart)
        } label: {
            Label("Explore all metrics", systemImage: "chart.xyaxis.line")
                .font(Theme.font(16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(Theme.page)
                .background(Capsule().fill(Theme.accent))
        }.buttonStyle(.plain)
        Text("Look back").font(Theme.font(22, weight: .semibold)).accessibilityAddTraits(.isHeader)
        if !quiet {
        ScoreMonthPanel(history: sync.history, profile: sync.profile, sleepTarget: data.preferences.sleepTarget,
                        weekday: data.preferences.weekday)
        yearLink
        }
        if let moods = MoodDays.make(history: ScoreHistory(sync.history), today: model.today) { MoodPanel(moods: moods) }
        tagsLink
    }

    private func comparison(_ item: TrendsModel.Comparison, today: Day) -> some View {
        let color = Self.color(item.metric)
        let name = item.metric == .weight ? "Weight trend" : item.metric.rawValue
        return Button {
            select(item.metric)
            path.append(Page.chart)
        } label: {
            SideBySide(spacing: 12, from: .xxLarge) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(Theme.font(14, weight: .medium)).foregroundStyle(color)
                    Text(item.average).font(Theme.number(23, weight: .medium))
                }
                Spacer(minLength: 0)
                if item.values.count >= 2 {
                    WeekSpark(values: item.values, usual: nil, color: color, first: today.adding(days: -7),
                              last: today.adding(days: -1), width: 80, height: 32)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .trailing, spacing: 4) {
                    if let change = item.change { Text(change).font(Theme.number(15, weight: .medium)) }
                    Text("\(item.values.count) of 7 days").font(Theme.font(12)).foregroundStyle(Theme.text2)
                }
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the chart")
    }

    private func select(_ item: TrendsModel.Metric) {
        group = TrendsModel.Group.allCases.first { $0.metrics.contains(item) } ?? .heart
        pick(item)
    }

    private var chartPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                metricMenu
                Picker("Range", selection: $range) {
                    ForEach(TrendsModel.Range.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: range) { selected = nil }
                if let model, model.days >= range.modelDays {
                    shown(model)
                    others(model)
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                }
                HowLink(how: .trends)
            }.padding(Theme.gutter)
        }
        .tabPage()
        .navigationTitle("Metrics")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func shown(_ model: TrendsModel) -> some View {
        let summary = model.summary(metric, range)
        Panel(footer: model.footer(summary)) {
            SourceLink {
                let offset = metric.isDailyTotal ? 1 : 0
                return NumberSource(title: metric.rawValue, kind: metric.source.kind,
                                    explanation: metric.source.detail + (offset == 1 ? " Today is still in progress and is excluded." : ""),
                                    coverage: SourceCoverage(end: model.today.adding(days: -offset),
                                                             days: range.rawValue - offset, values: summary.values.map(\.day)))
            }
            if summary.values.isEmpty {
                Text(model.empty(metric, range)).font(Theme.font(14)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                headline(model, summary)
                UsualChart(values: summary.values, usual: summary.usual, color: Self.color(metric),
                           first: model.first(range), last: model.today, selected: $selected)
                    .padding(.top, 10)
            }
        }
    }

    private func headline(_ model: TrendsModel, _ summary: TrendsModel.Summary) -> some View {
        let day = selected ?? summary.values.last?.day ?? model.today
        let value = summary.values.first { $0.day == day }?.value
        let title = Format.dayTitle(day, today: model.today)
        return ChartHeadline(
            label: selected == nil ? (day == model.today ? "Latest" : "Latest, \(title)") : title,
            value: value.map { TrendsModel.text(metric, $0) }, unit: model.units[metric] ?? "",
            words: value.flatMap { model.words(metric, $0) }
        )
    }

    @ViewBuilder
    private func others(_ model: TrendsModel) -> some View {
        let others = group.metrics.filter { $0 != metric }
        if !others.isEmpty {
            Panel("Related metrics", flush: true) {
                ForEach(others.indices, id: \.self) { index in
                    if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                    Button { pick(others[index]) } label: {
                        HStack {
                            row(model, others[index])
                            Image(systemName: "arrow.up.arrow.down").font(.caption).foregroundStyle(Theme.text2)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows this metric in the chart")
                }
            }
        }
    }

    private func row(_ model: TrendsModel, _ other: TrendsModel.Metric) -> some View {
        let latest = model.series[other]?.last
        let usual = model.usual[other]
        let unit = model.units[other] ?? ""
        let words = latest.flatMap { latest in usual.map { UsualRange.words($0.place(latest.value)) } }
        let viz = latest.flatMap { latest in
            usual.map { AnyView(UsualTrack(usual: $0, value: latest.value, color: Self.color(other))) }
        }
        let sub: String? = latest == nil ? "Nothing yet" : words.map { $0.prefix(1).uppercased() + String($0.dropFirst()) }
        return RowView(item: RowItem(
            other.rawValue, sub: sub,
            value: latest.map { TrendsModel.text(other, $0.value) } ?? "—", unit: latest == nil || unit.isEmpty ? nil : unit, viz: viz
        ))
    }

    private var metricMenu: some View {
        Menu {
            ForEach(TrendsModel.Group.allCases, id: \.self) { category in
                Section(category.rawValue) {
                    ForEach(category.metrics, id: \.self) { item in
                        Button {
                            group = category
                            pick(item)
                        } label: {
                            if item == metric { Label(item.rawValue, systemImage: "checkmark") }
                            else { Text(item.rawValue) }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "chart.xyaxis.line").foregroundStyle(Self.color(metric))
                Text(metric.rawValue).font(Theme.font(19, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .background(PanelSurface())
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Choose metric")
        .accessibilityValue(metric.rawValue)
    }

    private func pick(_ item: TrendsModel.Metric) {
        metric = item
        selected = nil
    }

    private static func color(_ metric: TrendsModel.Metric) -> Color {
        Theme.color(TrendsModel.tone(metric))
    }
}
