import SwiftUI

/// Today's scores: Recovery's last 7 days over your usual band, with a line for the day's heart
/// alerts from Apple Watch, then Strain and Sleep with smaller lines. Each opens its page.
struct ScoreCharts: View {
    let scores: [ScoreSummary]
    let weeks: [ScoreWeek]
    let footer: String?
    var day: Day = Day(.now)
    /// The day's alerts from Apple Watch; nil or empty shows no line.
    var alerts: [HeartAlert]? = nil

    @State private var explaining = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let recovery = scores.first(where: { $0.kind == .recovery }) {
                Panel {
                    NavigationLink(value: ScoreSummary.Kind.recovery) {
                        RecoveryWeek(score: recovery, week: week(.recovery))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens Recovery")
                    if let line = HeartAlertWords.line(alerts, day: day) {
                        Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 12)
                        HeartAlertLine(title: line.title, sub: line.sub) { explaining = true }
                    }
                }
                .sheet(isPresented: $explaining) {
                    NavigationStack {
                        HeartAlertView(day: day, alerts: alerts ?? []) { explaining = false }
                    }
                    .presentationDetents([.medium, .large])
                }
            }
            Panel(footer: footer, flush: true) {
                let others = scores.filter { $0.kind != .recovery }
                ForEach(Array(others.enumerated()), id: \.element.kind) { index, score in
                    if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                    NavigationLink(value: score.kind) {
                        ScoreWeekRow(score: score, week: week(score.kind))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens \(score.kind.rawValue)")
                }
            }
        }
        .dynamicTypeSize(...TextSize.largestInTables)
    }

    private func week(_ kind: ScoreSummary.Kind) -> ScoreWeek? {
        weeks.first { $0.kind == kind }
    }

    /// "Recovery, 64, High, in your usual", for VoiceOver.
    static func spoken(_ score: ScoreSummary, _ week: ScoreWeek?) -> String {
        var parts = [score.kind.rawValue, [score.text, score.unit].filter { !$0.isEmpty }.joined(separator: " "), ScoreSummary.spoken(score.sub)]
        if score.isReady, let place = week?.place { parts.append(UsualRange.words(place)) }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// Recovery's card: the score and its band, then its week.
private struct RecoveryWeek: View {
    let score: ScoreSummary
    let week: ScoreWeek?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(score.kind.rawValue).font(Theme.font(13)).foregroundStyle(Theme.text2)
            SideBySide(alignment: .firstTextBaseline, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    MotionNumber(text: score.text).font(Theme.number(44, weight: .medium))
                    if !score.unit.isEmpty { Text(score.unit).font(Theme.font(14)).foregroundStyle(Theme.text2) }
                }
                Text(score.sub)
                    .font(Theme.font(14, weight: score.isReady ? .semibold : .regular))
                    .foregroundStyle(score.isReady ? Theme.color(score.tone) : Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let week, week.values.count >= 2 {
                HStack(spacing: 16) {
                    Label { Text("Last 7 days") } icon: { Capsule().fill(Theme.recovery).frame(width: 14, height: 2) }
                    if week.usual != nil {
                        Label { Text("Your usual range") } icon: { RoundedRectangle(cornerRadius: 2).fill(Theme.text.opacity(0.16)).frame(width: 14, height: 8) }
                    }
                }
                .labelStyle(KeyLabel())
                .font(Theme.font(12))
                .foregroundStyle(Theme.text2)
                .accessibilityHidden(true)
                WeekChart(values: week.values, usual: week.usual, color: Theme.recovery, first: week.first, last: week.last)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ScoreCharts.spoken(score, week))
    }
}

/// Strain or Sleep: the label and detail (the detail drops below when both don't fit), the value, and a
/// small week line.
private struct ScoreWeekRow: View {
    let score: ScoreSummary
    let week: ScoreWeek?

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Text(score.kind.rawValue)
                        Text(score.sub).foregroundStyle(Theme.text2.opacity(0.8))
                    }
                    .lineLimit(1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(score.kind.rawValue)
                        Text(score.sub).foregroundStyle(Theme.text2.opacity(0.8))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .font(Theme.font(13))
                .foregroundStyle(Theme.text2)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    MotionNumber(text: score.text).font(Theme.number(30, weight: .medium))
                    if !score.unit.isEmpty { Text(score.unit).font(Theme.font(13)).foregroundStyle(Theme.text2) }
                }
            }
            Spacer(minLength: 8)
            if let week, week.values.count >= 2 {
                WeekSpark(values: week.values, usual: week.usual, color: Theme.quiet, first: week.first, last: week.last)
            }
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ScoreCharts.spoken(score, week))
    }
}

/// A chart key: a small swatch, then its words.
private struct KeyLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}
