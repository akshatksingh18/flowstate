import SwiftUI

/// One daily overview. Score links are independent of the chart disclosure and Watch alert.
struct ScoreCharts: View {
    let model: TodayModel
    let resting: Bool
    let alerts: [HeartAlert]?

    @State private var explaining = false

    var body: some View {
        Panel {
            if model.hasScores {
                if let recovery = model.scores.first(where: { $0.kind == .recovery }) {
                    link(recovery) { recoverySummary(recovery) }
                }
                divider.padding(.vertical, 16)
                SideBySide(alignment: .top, spacing: 16, from: .xxLarge) {
                    ForEach(model.scores.filter { $0.kind != .recovery }, id: \.kind) { score in
                        link(score) { metric(score) }
                    }
                }
            }
            if let line = HeartAlertWords.line(alerts, day: model.day) {
                if model.hasScores { divider.padding(.vertical, 14) }
                HeartAlertLine(title: line.title, sub: line.sub) { explaining = true }
            }
            if model.hasScores || alerts?.isEmpty == false { divider.padding(.top, 14) }
            DetailSection(model.hasScores ? "Score details" : "Recovery, Strain and Sleep",
                          symbol: "chart.xyaxis.line", expanded: DemoMode.page == "score-details") {
                if model.scores.contains(where: { !$0.isReady }) {
                    ForEach(model.scores.filter { !$0.isReady }, id: \.kind) { score in
                        link(score) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(score.kind.rawValue).font(Theme.font(15, weight: .semibold))
                                    Text(score.sub).font(Theme.font(14)).foregroundStyle(Theme.text2)
                                    if !model.hasScores && !score.unit.isEmpty { Text(score.text + " " + score.unit).font(Theme.number(14)) }
                                }
                                Spacer()
                                chevron
                            }
                            .frame(minHeight: 44)
                        }
                    }
                }
                if model.hasHistory { history }
                if let strain = model.scores.first(where: { $0.kind == .strain && $0.isReady }) {
                    Text("Strain · \(strain.sub)").font(Theme.font(14)).foregroundStyle(Theme.text2)
                }
                if let plan = model.plan { TodayPlanPanel(plan: plan).id("plan") }
                ForEach(model.learning, id: \.label) { item in
                    RowView(item: RowItem(item.label, sub: item.sub, value: "\(item.have)/\(item.need)",
                                          viz: AnyView(MeterBar(fraction: Double(item.have) / Double(max(1, item.need)),
                                                                color: Theme.color(item.tone)))))
                }
            }
            .padding(.bottom, -10)
        }
        .sheet(isPresented: $explaining) {
            NavigationStack {
                HeartAlertView(day: model.day, alerts: alerts ?? []) { explaining = false }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var divider: some View { Rectangle().fill(Theme.line).frame(height: 1) }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(Theme.font(12, weight: .semibold)).foregroundStyle(Theme.text2)
    }

    private func link<Content: View>(_ score: ScoreSummary, @ViewBuilder label: () -> Content) -> some View {
        NavigationLink(value: score.kind) {
            label().frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .multilineTextAlignment(.leading)
        .accessibilityLabel(spokenLabel(score))
        .accessibilityHint("Opens \(score.kind.rawValue)")
    }

    private func spokenLabel(_ score: ScoreSummary) -> String {
        let value = Self.spoken(score, week(score.kind))
        guard score.kind == .recovery, score.isReady else { return value }
        return [value, model.recoveryHeading(resting: resting), model.sentence.detail].compactMap { $0 }.joined(separator: ". ")
    }

    private func recoverySummary(_ score: ScoreSummary) -> some View {
        SideBySide(spacing: 18, from: .xxLarge) {
            if score.isReady {
                ScoreRing(fraction: score.fraction, color: Theme.color(score.tone), size: 108, text: score.text, sub: "of 100")
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Recovery").font(Theme.font(15, weight: .semibold))
                    if score.isReady {
                        Text(score.sub).font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.color(score.tone))
                    }
                    Spacer(minLength: 0)
                    chevron
                }
                if score.isReady {
                    Text(model.recoveryHeading(resting: resting)).font(Theme.font(21, weight: .semibold))
                    if let detail = model.sentence.detail {
                        Text(detail).font(Theme.font(14)).foregroundStyle(Theme.text2)
                    }
                } else {
                    Text(score.unit.isEmpty ? score.sub : "\(score.text) \(score.unit) recorded")
                        .font(Theme.font(15)).foregroundStyle(Theme.text2)
                    if score.fraction > 0 { ProgressView(value: score.fraction).tint(Theme.recovery) }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    private func metric(_ score: ScoreSummary) -> some View {
        let color = score.kind == .sleep ? Theme.sleep : Theme.strain
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: score.kind == .sleep ? "moon.fill" : "waveform.path.ecg").foregroundStyle(color)
                Text(score.kind.rawValue)
                Spacer(minLength: 0)
                chevron
            }
            .font(Theme.font(15, weight: .medium))
            HStack(alignment: .center, spacing: 5) {
                MotionNumber(text: score.text).font(Theme.number(26)).fixedSize()
                if !score.unit.isEmpty { Text(score.unit).font(Theme.font(13)).foregroundStyle(Theme.text2).fixedSize() }
                Spacer(minLength: 0)
                if let week = week(score.kind), week.values.count >= 2 {
                    ViewThatFits(in: .horizontal) {
                        WeekSpark(values: week.values, usual: week.usual, color: color,
                                  first: week.first, last: week.last, width: 54, height: 26)
                        Color.clear.frame(width: 0, height: 0)
                    }
                }
            }
            .lineLimit(1)
            if !score.isReady && score.unit.isEmpty {
                Text(score.sub).font(Theme.font(13)).foregroundStyle(Theme.text2)
            } else if score.kind == .sleep && score.isReady {
                Text(score.sub).font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last 7 days").font(Theme.font(17, weight: .semibold))
            if model.weeks.contains(where: { $0.usual != nil && $0.values.count >= 2 }) {
                Text("Shading shows your usual range.").font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            ForEach(model.weeks.filter { $0.values.count >= 2 }, id: \.kind) { week in
                let color = week.kind == .recovery ? Theme.recovery : week.kind == .sleep ? Theme.sleep : Theme.strain
                Text(week.kind.rawValue).font(Theme.font(14, weight: .medium)).foregroundStyle(color)
                WeekChart(values: week.values, usual: week.usual, color: color, first: week.first, last: week.last, height: 86)
                    .accessibilityHidden(false)
                    .accessibilityLabel(week.kind.rawValue)
                    .accessibilityValue(week.values.map { "\(Format.weekday($0.day)) \(Format.number($0.value, digits: week.kind == .strain ? 1 : 0))" }.joined(separator: ", "))
            }
        }
    }

    private func week(_ kind: ScoreSummary.Kind) -> ScoreWeek? {
        model.weeks.first { $0.kind == kind }
    }

    /// "Recovery, 64, High, in your usual", for VoiceOver.
    static func spoken(_ score: ScoreSummary, _ week: ScoreWeek?) -> String {
        var parts = [score.kind.rawValue, [score.text, score.unit].filter { !$0.isEmpty }.joined(separator: " "), ScoreSummary.spoken(score.sub)]
        if score.isReady, let place = week?.place { parts.append(UsualRange.words(place)) }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
