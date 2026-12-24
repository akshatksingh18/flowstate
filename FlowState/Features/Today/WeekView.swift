import SwiftUI

/// The week: last week in review, streaks and goals, rest mode, and records and milestones; opens
/// from Today's week row.
struct WeekView: View {
    let sync: HealthSync
    let data: ScreenData

    @State private var model: StreaksModel?
    @State private var weeks: TrendsModel?
    @State private var review: WeekReview?
    @State private var brief: [RecordAnswers.Answer] = []
    @State private var toast: UndoToast?
    @State private var observation: RecordAnswers.Observation?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let model {
                    if !brief.isEmpty {
                        Panel("Last week") {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(brief.indices, id: \.self) { index in AnswerRow(answer: brief[index]) }
                                if let observation {
                                    Divider()
                                    Text(observation.detail).font(.subheadline)
                                    SideBySide(spacing: 12, from: .xxLarge) {
                                        ScheduleButton(data: data, title: "Adjust " + observation.title, focusDay: observation.weekday)
                                        Button("Dismiss") {
                                            data.setPreferences { $0.dismissedReviewWeek = Day(DemoMode.now).weekStart(weekday: $0.weekday) }
                                        }.font(.subheadline)
                                    }
                                } else {
                                    ScheduleButton(data: data, title: "Adjust this week")
                                }
                            }
                        }
                    }
                    if !data.preferences.quiet, let review {
                        DetailSection("Full review", symbol: "list.bullet") { reviewPanel(review) }
                    }
                    if let weeks, !data.preferences.quiet {
                        DetailSection("Compare weekdays", symbol: "chart.bar") {
                            WeeklyInsight(model: weeks, quiet: false, data: data, sync: sync)
                        }
                    }
                    if !data.preferences.quiet { streaks(model.streaks) }
                    restPanel
                    if !data.preferences.quiet, !model.milestones.isEmpty { milestones(model.milestones) }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .tabPage()
        .undoToast($toast)
        .navigationTitle("Your week")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: [sync.revision, data.revision]) {
            let lifts = data.lifts()
            let today = Day(DemoMode.now)
            let preferences = data.preferences
            let answers = RecordAnswers(now: DemoMode.now, preferences: preferences, lifts: lifts.finished,
                                  inputs: sync.history, treadmill: data.treadmillSessions())
            brief = answers.brief
            observation = answers.observation
            let rest = preferences.rest(through: today)
            model = StreaksModel.make(
                history: sync.history, foodDays: data.foodDays(), finishedLifts: lifts.finished, splitCount: lifts.splits.count,
                today: today, weekday: preferences.weekday, rest: rest, units: preferences.units
            )
            let days = 21
            let records = data.trends(on: today, days: days)
            let trends = TrendsModel.make(history: sync.history, readings: records.readings, eaten: records.eaten, profile: sync.profile,
                                          today: today, days: days, sleepTarget: preferences.sleepTarget, unit: preferences.massUnit,
                                          units: preferences.units)
            let end = today.weekStart(weekday: preferences.weekday)
            weeks = TrendsModel(today: end, days: 14, units: trends.units, series: trends.series)
            review = WeekReview.make(trends: trends, history: sync.history, finished: lifts.finished, treadmill: data.treadmillSessions(),
                                     splits: lifts.splits, rest: rest, today: today, weekday: preferences.weekday, units: preferences.units)
        }
    }

    private func reviewPanel(_ review: WeekReview) -> some View {
        RowsPanel("Last week · \(review.title)", footer: review.next, items: review.rows.map { row in
            RowItem(row.label, sub: row.sub, value: row.value)
        })
    }

    /// Rest or sick days: streaks pause and the days are marked, with Undo.
    private var restPanel: some View {
        let preferences = data.preferences
        let since = preferences.restingSince.map { "On since \(Format.weekday($0)) · streaks paused" }
            ?? (preferences.isResting ? "Today only" : nil)
        return Panel("Rest or sick days", footer: "Turn it on for days off training and logging. Streaks pause instead of breaking, and last week's review counts the days.") {
            Toggle(isOn: Binding(get: { preferences.isResting }, set: setResting)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rest mode").font(Theme.font(16))
                    Text(since ?? "Off").font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
            }
            .tint(Theme.accent)
        }
    }

    private func setResting(_ on: Bool) {
        let before = data.preferences
        guard data.setPreferences({ $0.setResting(on, today: Day(DemoMode.now)) }) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        toast = UndoToast(text: on ? "Rest mode on" : "Rest mode off") { [data] in
            data.setPreferences { $0 = before }
        }
    }

    private func streaks(_ streaks: [StreaksModel.Streak]) -> some View {
        let colors = [Theme.food, Theme.sleep, Theme.strain]
        return RowsPanel("Streaks and goals", items: streaks.indices.map { index in
            RowItem(streaks[index].label, sub: streaks[index].sub, value: streaks[index].value,
                    viz: AnyView(MeterBar(fraction: streaks[index].fraction, color: colors[index % colors.count])))
        })
    }

    private func milestones(_ milestones: [StreaksModel.Milestone]) -> some View {
        Panel("Records and milestones", footer: "A full ring is reached; a grey one shows how close you are.") {
            // At most six rings, so a plain grid.
            Grid(horizontalSpacing: 8, verticalSpacing: 14) {
                ForEach(Array(stride(from: 0, to: milestones.count, by: 3)), id: \.self) { start in
                    GridRow(alignment: .top) {
                        ForEach(start..<min(start + 3, milestones.count), id: \.self) { index in
                            cell(milestones[index])
                        }
                    }
                }
            }
            .dynamicTypeSize(...TextSize.largestInTables)
        }
    }

    private func cell(_ milestone: StreaksModel.Milestone) -> some View {
        VStack(spacing: 5) {
            ScoreRing(fraction: milestone.fraction, color: milestone.reached ? Theme.accent : Theme.text2, size: 58,
                      text: milestone.value)
            Text(milestone.label).font(Theme.font(12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            Text(milestone.sub).font(Theme.font(11)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
