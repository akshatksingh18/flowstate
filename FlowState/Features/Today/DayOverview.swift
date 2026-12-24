import SwiftUI

struct PlanStrip: View {
    @Binding var day: Day
    let preferences: Preferences
    let schedule: () -> Void

    var body: some View {
        let start = day.weekStart(weekday: preferences.weekday)
        let plan = preferences.schedule(on: day)
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { index in
                let date = start.adding(days: index)
                let selected = date == day
                let weekday = WeekPlan.weekday(date)
                let planned = plan.runDays.contains(weekday) || plan.liftDays.contains(weekday)
                Button {
                    if date > Day(.now) { schedule() } else { day = date }
                } label: {
                    VStack(spacing: 4) {
                        Text(WeekPlan.shortName(weekday)).font(Theme.font(12)).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(date.day)").font(Theme.number(16))
                        Circle().frame(width: 4, height: 4).opacity(planned ? 1 : 0)
                    }
                    .padding(.vertical, 8).frame(maxWidth: .infinity)
                    .foregroundStyle(selected ? Theme.page : Theme.text2)
                    .background(selected ? Theme.accent : Color.clear, in: Capsule())
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Format.shortDate(date) + (planned ? ", workout planned" : ""))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct PlanEvent<Content: View>: View {
    let title: String
    let symbol: String
    var color = Theme.accent
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).frame(width: 20).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 7) {
                Text(title.uppercased()).tracking(1.2).font(.caption.weight(.semibold)).foregroundStyle(color)
                content()
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(alignment: .leading) {
            Rectangle().fill(Theme.track).frame(width: 1).padding(.leading, 10).padding(.top, 24)
        }
    }
}

struct SleepGlance: View {
    let asleep: TimeInterval
    let timeline: SleepTimeline?
    let comparison: String?

    var body: some View {
        NavigationLink(value: ScoreSummary.Kind.sleep) {
            SideBySide(spacing: 8, from: .xxLarge) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Format.hoursMinutes(asleep)).font(Theme.display(32))
                    if let comparison { Text(comparison).font(.caption).foregroundStyle(Theme.text2) }
                }
                SideGap()
                if let timeline {
                    GeometryReader { frame in
                        ForEach(timeline.spans.indices, id: \.self) { index in
                            let span = timeline.spans[index]
                            Capsule().fill(Theme.sleep.opacity(span.lane == 2 ? 1 : 0.65))
                                .frame(width: max(1, frame.size.width * CGFloat(span.to - span.from)), height: 6)
                                .offset(x: frame.size.width * CGFloat(span.from), y: CGFloat(span.lane) * 11)
                        }
                    }.frame(width: 112, height: 42).accessibilityHidden(true)
                }
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.text2)
            }
        }.buttonStyle(.plain)
    }
}

/// The day's scores, each on its own small poster.
struct ScoreTiles: View {
    let scores: [ScoreSummary]

    var body: some View {
        SideBySide(spacing: 10, from: .xxLarge) {
            ForEach(scores, id: \.kind) { score in
                NavigationLink(value: score.kind) {
                    Poster(family: Self.family(score.kind), symbol: Self.symbol(score.kind), padding: 13, symbolSize: 54) {
                        Text(score.kind.rawValue).font(Theme.font(13, weight: .semibold))
                        Text(score.text).font(Theme.number(28)).padding(.top, 14)
                        Text(score.sub).font(Theme.font(12)).foregroundStyle(Theme.text2)
                    }
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private static func family(_ kind: ScoreSummary.Kind) -> Family {
        kind == .sleep ? .sleep : kind == .strain ? .train : .today
    }

    private static func symbol(_ kind: ScoreSummary.Kind) -> String {
        kind == .sleep ? "moon.fill" : kind == .strain ? "flame.fill" : "heart.fill"
    }
}

struct RecoveryDial: View {
    let score: ScoreSummary

    var body: some View {
        ZStack {
            arc(1, Theme.track)
            if score.fraction > 0 { arc(score.fraction, Theme.color(score.tone)) }
            DialTicks().stroke(Theme.text2.opacity(0.55), lineWidth: 1.2).padding(13)
            VStack(spacing: 0) {
                Text("Recovery")
                .font(.system(size: 16, weight: .medium)).foregroundStyle(Theme.text2)
                Text(score.text).font(Theme.fixedNumber(76, weight: .medium))
                Text(score.sub).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.color(score.tone))
            }
        }
        .frame(width: 226, height: 226)
        .padding(.top, 6)
        .padding(.bottom, -22)
        .contentShape(Circle())
    }

    private func arc(_ value: Double, _ color: Color) -> some View {
        Circle().trim(from: 0, to: CGFloat(min(1, max(0, value))) * 0.75)
            .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
            .rotationEffect(.degrees(135))
    }
}

private struct DialTicks: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(rect.width, rect.height) / 2
        for i in 0...50 {
            let angle = CGFloat.pi * (0.75 + 1.5 * CGFloat(i) / 50)
            func point(_ r: CGFloat) -> CGPoint {
                CGPoint(x: rect.midX + r * cos(angle), y: rect.midY + r * sin(angle))
            }
            path.move(to: point(radius))
            path.addLine(to: point(radius - (i.isMultiple(of: 5) ? 8 : 3)))
        }
        return path
    }
}
