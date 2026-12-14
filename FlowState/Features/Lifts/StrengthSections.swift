import SwiftUI

/// Sets per muscle this week, as bars with a white mark at the usual week; with 4 lifted weeks, a
/// switch to the mean week over the last 12, most first (`MuscleSpan`).
struct MuscleSection: View {
    let week: MuscleWeek
    let span: MuscleSpan?

    @State private var longer = false

    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .subheadline) private var nameWidth: CGFloat = 92
    @ScaledMetric(relativeTo: .subheadline) private var digitWidth: CGFloat = 9.3

    /// The 12 weeks are shown when picked, or when this week has nothing yet.
    private var shownSpan: MuscleSpan? {
        guard let span, longer || week.rows.isEmpty else { return nil }
        return span
    }

    private var rows: [MuscleWeek.Row] { shownSpan?.rows ?? week.rows }
    private var largest: Double { shownSpan?.largest ?? week.largest }

    var body: some View {
        Section {
            if span != nil, !week.rows.isEmpty {
                Picker("Shown", selection: $longer) {
                    Text("This week").tag(false)
                    Text("\(MuscleSpan.weeks) weeks").tag(true)
                }
                .pickerStyle(.segmented)
            }
            ForEach(rows) { row in
                line(row)
            }
        } header: {
            HStack {
                Text("Sets per muscle")
                Spacer(minLength: 8)
                Text(shownSpan.map { "a week, mean of \($0.weeksLifted) lifted weeks" } ?? "this week").font(.caption)
            }
        } footer: {
            Text(shownSpan.map(LiftText.muscleSpanNote) ?? LiftText.muscleNote(week)).foregroundStyle(Theme.text2)
        }
        .listRowBackground(Theme.surface)
    }

    /// Room for the longest value, so every bar is as long as the others.
    private var valueWidth: CGFloat {
        digitWidth * CGFloat(rows.map { LiftText.muscleSets($0).count }.max() ?? 0)
    }

    private func line(_ row: MuscleWeek.Row) -> some View {
        let value = LiftText.muscleSets(row)
        let usual = row.usual.map { ", \(LiftText.half($0)) in a usual week" } ?? ""
        return Group {
            if textSize >= .accessibility1 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(LiftText.muscle(row.muscle)).font(Theme.font(15))
                        if let usual = LiftText.muscleUsual(row) { Text(usual).font(Theme.font(12)).foregroundStyle(Theme.text2) }
                        Spacer(minLength: 8)
                        Text(value).font(Theme.number(15))
                    }
                    bar(row)
                }
            } else {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(LiftText.muscle(row.muscle)).font(Theme.font(15))
                        if let usual = LiftText.muscleUsual(row) { Text(usual).font(Theme.font(12)).foregroundStyle(Theme.text2) }
                    }
                    .frame(width: nameWidth, alignment: .leading)
                    bar(row)
                    Text(value).font(Theme.number(15)).frame(minWidth: valueWidth, alignment: .trailing)
                }
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(LiftText.muscle(row.muscle)): \(LiftText.half(row.sets)) sets \(shownSpan == nil ? "this week" : "a week")\(usual)")
    }

    private func bar(_ row: MuscleWeek.Row) -> some View {
        let full = max(largest, 1)
        return GeometryReader { box in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(Theme.accent).frame(width: box.size.width * row.sets / full)
                if let usual = row.usual {
                    Rectangle().fill(Theme.text).frame(width: 2)
                        .offset(x: max(0, box.size.width * usual / full - 2))
                }
            }
        }
        .frame(height: 8)
    }
}

/// How each exercise's estimate moved over eight weeks.
struct StrengthSection: View {
    let trends: [StrengthTrend]

    var body: some View {
        Section {
            ForEach(trends) { trend in
                RowView(item: item(trend))
            }
        } header: {
            HStack {
                Text("Strength")
                Spacer(minLength: 8)
                Text("8 weeks, estimates").font(.caption)
            }
        } footer: {
            Text("Estimated from sets of 10 reps or fewer, warm-ups left out. A real one-rep test varies by about 4% on its own.")
                .foregroundStyle(Theme.text2)
        }
        .listRowBackground(Theme.surface)
    }

    private func item(_ trend: StrengthTrend) -> RowItem {
        let value = trend.oneRepMax.map { Format.number($0) } ?? LiftText.set(trend.best, mode: trend.exercise.loadMode)
        return RowItem(trend.exercise.name, sub: LiftText.strength(trend), value: value,
                       unit: trend.oneRepMax == nil ? nil : trend.exercise.unit.rawValue)
    }
}
