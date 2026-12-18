import SwiftUI

/// The glance view uses recorded hours and steps even before a score can be made.
struct DayOverview: View {
    let model: TodayModel
    let focus: DayFocus
    let units: Units
    let resting: Bool
    let openHealth: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    private var recovery: ScoreSummary? { model.scores.first { $0.kind == .recovery && $0.isReady } }
    private var strain: ScoreSummary? { model.scores.first { $0.kind == .strain && $0.isReady } }

    var body: some View {
        VStack(spacing: 18) {
            if focus == .connect {
                invitation
            } else {
                Text(model.isToday ? DayFocus.greeting(hour: model.hour) : "Day in review")
                    .font(Theme.font(29, weight: .medium)).accessibilityAddTraits(.isHeader)
                hero
                readings
                if let insight {
                    Text(insight).font(Theme.font(16)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private var hero: some View {
        if let recovery {
            NavigationLink(value: ScoreSummary.Kind.recovery) {
                RecoveryDial(score: recovery)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ScoreCharts.spoken(recovery, model.weeks.first { $0.kind == .recovery }))
            .accessibilityHint("Opens Recovery")
        } else if let asleep = model.asleep {
            NavigationLink(value: ScoreSummary.Kind.sleep) {
                highlight("Time asleep", Format.hoursMinutes(asleep), "moon.stars.fill", Theme.sleep)
            }.buttonStyle(.plain)
        } else if let steps = model.steps {
            Button(action: openHealth) {
                highlight("Steps", Format.number(steps), "figure.walk", Theme.strain)
            }.buttonStyle(.plain)
        } else if let energy = model.food.eaten.energy, model.food.entryCount > 0 {
            highlight("\(units.energyName) logged", units.energyText(energy), "fork.knife", Theme.food)
        } else if !model.done.isEmpty {
            highlight(model.done.count == 1 ? "Workout" : "Workouts", "\(model.done.count)", "figure.run", Theme.strain)
        } else if let strain {
            NavigationLink(value: ScoreSummary.Kind.strain) {
                highlight("Strain of 21", strain.text, "waveform.path.ecg", Theme.strain)
            }.buttonStyle(.plain)
        } else {
            Image(systemName: model.isToday ? "sun.horizon" : "calendar")
                .font(.system(size: 68, weight: .light)).foregroundStyle(Theme.accent)
                .padding(.vertical, 28).accessibilityHidden(true)
        }
    }

    private func highlight(_ label: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(Theme.font(34)).foregroundStyle(color)
            Text(value).font(Theme.number(52, weight: .medium)).minimumScaleFactor(0.65)
            Text(label).font(Theme.font(16)).foregroundStyle(Theme.text2)
        }
        .padding(.vertical, 20)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var readings: some View {
        let hasSleep = recovery != nil && model.asleep != nil
        let hasSteps = model.steps != nil && (recovery != nil || model.asleep != nil)
        let hasStrain = strain != nil && (recovery != nil || model.asleep != nil || model.steps != nil)
        if hasSleep || hasSteps || hasStrain {
            let layout = size >= .xxLarge ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                if hasSleep, let asleep = model.asleep {
                    NavigationLink(value: ScoreSummary.Kind.sleep) {
                        stat("Sleep", Format.hoursMinutes(asleep), "moon.fill", Theme.sleep)
                    }
                }
                if hasSteps, let steps = model.steps {
                    if hasSleep { divider }
                    Button(action: openHealth) { stat("Steps", Format.number(steps), "figure.walk", Theme.accent) }
                }
                if hasStrain, let strain {
                    if hasSteps || hasSleep { divider }
                    NavigationLink(value: ScoreSummary.Kind.strain) {
                        stat("Strain", strain.text, "waveform.path.ecg", Theme.strain)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var divider: some View {
        if size < .xxLarge { Rectangle().fill(Theme.line).frame(width: 1, height: 38) }
    }

    private func stat(_ label: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: symbol).foregroundStyle(color)
                Text(label).foregroundStyle(Theme.text2)
            }.font(Theme.font(14, weight: .medium))
            Text(value).font(Theme.number(21, weight: .medium)).lineLimit(1).minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, minHeight: 48)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var insight: String? {
        if focus == .resume { return "Your session is still running." }
        if focus == .bedtime { return model.bedtime?.title }
        if resting && model.isToday { return "Rest mode is on. Your streaks are paused." }
        if !model.done.isEmpty {
            return model.done.count == 1 ? "\(model.done[0].name) complete" : "\(model.done.count) workouts complete"
        }
        if model.plan?.band == .red { return model.plan?.title }
        if let comparison = model.sleepComparison { return comparison }
        if let plan = model.plan { return plan.title }
        if !model.isToday { return model.sentence.title }
        if let next = model.next, focus == .lift { return next.detail }
        if model.asleep == nil && model.steps == nil && !model.hasScores && model.food.entryCount == 0 {
            return "Start with a meal, a weigh-in or a workout. Your day will fill in as you go."
        }
        if model.food.entryCount > 0, let eaten = model.food.eaten.energy, let goal = model.food.goal?.energy {
            return "\(units.energyText(abs(goal - eaten))) \(units.energyName) \(goal >= eaten ? "left to your goal" : "over your goal")."
        }
        return model.sentence.detail
    }

    private var invitation: some View {
        VStack(spacing: 18) {
            Image(systemName: "heart.text.square.fill")
                .foregroundStyle(Theme.heart).font(.system(size: 84)).accessibilityHidden(true)
            Text("Your day in FlowState").font(Theme.font(28, weight: .semibold))
            Text("See how you slept and how much you’ve moved. You choose what to share from Apple Health.")
                .font(Theme.font(17)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 36)
    }
}

/// A 270° scale. A full scale is 100, the band is always named.
private struct RecoveryDial: View {
    let score: ScoreSummary

    var body: some View {
        ZStack {
            arc(1, Theme.track)
            if score.fraction > 0 { arc(score.fraction, Theme.color(score.tone)) }
            DialTicks().stroke(Theme.text2.opacity(0.55), lineWidth: 1.2).padding(13)
            VStack(spacing: 0) {
                HStack(spacing: 5) {
                    Text("Recovery")
                    Image(systemName: "chevron.right").font(.caption2)
                }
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
