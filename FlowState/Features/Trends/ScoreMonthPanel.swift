import SwiftUI

/// A month of Recovery, Sleep or Strain as a calendar on Trends: Recovery in its band colours,
/// Sleep and Strain shaded by value. A tap reads a day; the arrows change month, and a finished
/// month links to its review.
struct ScoreMonthPanel: View {
    let history: [DailyInputs]
    let profile: Profile
    let sleepTarget: TimeInterval
    let weekday: Int

    @State private var kind: ScoreSummary.Kind = .recovery
    @State private var month = Day(.now)
    @State private var model: ScoreMonth?
    @State private var chosen: Day?

    private struct Load: Equatable {
        let kind: ScoreSummary.Kind
        let month: Day
        let days: Int
    }

    var body: some View {
        let today = Day(.now)
        Panel(model?.grid.title ?? "This month", footer: model?.summary) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Picker("Score", selection: $kind) {
                        ForEach([ScoreSummary.Kind.recovery, .sleep, .strain], id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Button { step(-1) } label: { Image(systemName: "chevron.left").frame(minWidth: 40) }
                        .accessibilityLabel("Earlier month")
                    Button { step(1) } label: { Image(systemName: "chevron.right").frame(minWidth: 40) }
                        .disabled(month.year == today.year && month.month == today.month)
                        .accessibilityLabel("Later month")
                }
                .buttonStyle(TapArea())
                .foregroundStyle(Theme.text2)
                if let model { calendar(model) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 200) }
                Text(reading).font(Theme.font(13)).foregroundStyle(Theme.text2)
                if Self.isFinished(month, today: today), let title = model?.grid.title {
                    NavigationLink(value: MonthReviewRoute(month: month)) {
                        HStack {
                            Text("Read \(title)").font(Theme.font(15, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.text2)
                        }
                    }
                    .buttonStyle(TapArea())
                }
            }
        }
        .task(id: Load(kind: kind, month: month, days: history.count)) {
            let (kind, month, inputs, profile, target, weekday) = (kind, month, history, profile, sleepTarget, weekday)
            let made = await Task.detached(priority: .userInitiated) {
                ScoreMonth.make(containing: month, kind: kind, history: inputs, profile: profile, sleepTarget: target,
                                weekday: weekday, today: today)
            }.value
            if !Task.isCancelled { model = made }
        }
    }

    private var reading: String {
        guard let chosen else { return "Tap a day to read it." }
        let value = model?.values[chosen].map { Format.number($0, digits: kind == .strain ? 1 : 0) }
        return "\(Format.shortDate(chosen)) · \(kind.rawValue) \(value ?? "none")"
    }

    /// A month before this one: only those get a review.
    static func isFinished(_ month: Day, today: Day) -> Bool {
        month.year < today.year || (month.year == today.year && month.month < today.month)
    }

    private func step(_ months: Int) {
        let calendar = Calendar.current
        guard let moved = calendar.date(byAdding: .month, value: months, to: Day(year: month.year, month: month.month, day: 1).start()) else { return }
        month = Day(moved)
        chosen = nil
    }

    private func calendar(_ model: ScoreMonth) -> some View {
        // Not a lazy grid: that one first guesses its height and the text below covers the last week.
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow {
                ForEach(model.grid.letters.indices, id: \.self) { index in
                    Text(model.grid.letters[index]).font(Theme.font(11)).foregroundStyle(Theme.text2).frame(maxWidth: .infinity)
                }
            }
            ForEach(model.grid.weeks.indices, id: \.self) { week in
                GridRow {
                    ForEach(model.grid.weeks[week].indices, id: \.self) { index in
                        if let cell = model.grid.weeks[week][index] { dayCell(cell, model: model) } else { Color.clear.frame(height: 40) }
                    }
                }
            }
        }
        .dynamicTypeSize(...TextSize.largestInCharts)
    }

    private func dayCell(_ day: Day, model: ScoreMonth) -> some View {
        let value = model.values[day]
        let color: Color = switch model.kind {
        case .recovery: model.bands[day].map { Theme.color(.band($0)) } ?? Theme.text2
        case .sleep: Theme.sleep
        case .strain: Theme.strain
        }
        let strength = model.kind == .recovery ? 0.18 : 0.06 + 0.3 * min(1, (value ?? 0) / model.top)
        return Button { chosen = chosen == day ? nil : day } label: {
            VStack(spacing: 0) {
                Text("\(day.day)").font(Theme.font(10)).foregroundStyle(Theme.text2)
                Text(value.map { Format.number($0, digits: model.kind == .strain ? 1 : 0) } ?? " ")
                    .font(Theme.fixedNumber(13, weight: .semibold))
                    .foregroundStyle(Theme.text)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 8).fill(value == nil ? Color.clear : color.opacity(strength)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(chosen == day ? Theme.text : value == nil ? Theme.line : color.opacity(0.45),
                                                               lineWidth: chosen == day ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: chosen == day)
        .accessibilityLabel("\(Format.shortDate(day)), \(value.map { "\(model.kind.rawValue) \(Format.number($0, digits: model.kind == .strain ? 1 : 0))" } ?? "no score")")
    }
}
