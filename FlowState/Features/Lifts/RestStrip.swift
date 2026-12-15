import SwiftUI

/// The rest counting down above the tab bar: the time, its buttons, and the one optional question
/// about the set just logged. Tapping the chosen answer again takes it back. Once the rest runs
/// out it turns yellow and counts up how long it ran over, until the next set is logged or Done
/// is tapped (`LiftPlan.restOver`).
struct RestStrip: View {
    struct Question {
        let number: Int
        let answer: Int?
        let choose: (Int?) -> Void
    }

    let left: TimeInterval
    /// Seconds past the rest's end, once it has run out.
    let over: TimeInterval?
    let length: Int
    let question: Question?
    let move: (TimeInterval) -> Void
    let skip: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if let over {
                overTime(over)
            } else {
                countdown
            }
            ProgressView(value: over != nil ? 1 : length > 0 ? min(1, left / Double(length)) : 0)
                .tint(over == nil ? Theme.accent : Theme.yellow)
                .accessibilityHidden(true)
            if let question { ask(question) }
        }
        .padding(12)
        .background(PanelSurface())
    }

    private var countdown: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Rest").font(.caption).foregroundStyle(Theme.text2)
                Text(LiftText.rest(Int(left.rounded(.up)))).font(Theme.number(24, weight: .bold))
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            BarButton(title: "−15 s") { move(-LiftPlan.restStep) }
                .accessibilityLabel("Rest 15 seconds less")
            BarButton(title: "+15 s") { move(LiftPlan.restStep) }
                .accessibilityLabel("Rest 15 seconds more")
            BarButton(title: "Skip") { skip() }
                .accessibilityLabel("Skip the rest")
        }
    }

    /// "Rest over by +0:25", with the planned rest under it.
    private func overTime(_ over: TimeInterval) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Rest over by").font(.caption).foregroundStyle(Theme.yellow)
                Text(LiftText.over(Int(over))).font(Theme.number(24, weight: .bold)).foregroundStyle(Theme.yellow)
                Text("Rest was \(LiftText.rest(length)) · ends when you log the next set")
                    .font(.caption).foregroundStyle(Theme.text2).lineLimit(2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Rest over by \(LiftText.spoken(Int(over))); rest was \(LiftText.spoken(length))")
            Spacer(minLength: 8)
            BarButton(title: "Done") { skip() }
                .accessibilityLabel("End the rest")
        }
    }

    private func ask(_ question: Question) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Set \(question.number): how many more reps could you have done?")
                .font(Theme.font(13)).foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(0...LiftSet.mostRepsLeft, id: \.self) { reps in
                    choice(reps, question)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func choice(_ reps: Int, _ question: Question) -> some View {
        let chosen = question.answer == reps
        let most = reps == LiftSet.mostRepsLeft
        let word = reps == 0 ? "none" : (most ? "easy" : "more")
        return Button { question.choose(chosen ? nil : reps) } label: {
            VStack(spacing: 0) {
                Text(most ? "\(reps)+" : "\(reps)").font(Theme.number(16, weight: .semibold))
                Text(word).font(.caption2).foregroundStyle(chosen ? Theme.page : Theme.text2)
            }
            .foregroundStyle(chosen ? Theme.page : Theme.text)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(chosen ? Theme.accent : Theme.track))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set \(question.number), \(LiftText.left(reps))")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// A rounded button of the bars above the tab bar and the keyboard.
struct BarButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(Theme.font(15, weight: .semibold)).lineLimit(1)
                .padding(.horizontal, 10)
                .frame(minWidth: 48, minHeight: 44)
                .background(Capsule().fill(Theme.track))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }
}
