import SwiftUI

/// The reps an exercise aims for, or a timed one's seconds, in the add and edit forms.
struct RepRangePicker: View {
    @Binding var range: RepRange?
    var mode: LoadMode = .total

    var body: some View {
        Picker(mode == .timed ? "Seconds per set" : "Reps per set", selection: $range) {
            Text("No aim").tag(RepRange?.none)
            ForEach(RepRange.choices(including: range, mode: mode), id: \.self) { choice in
                Text("\(choice.low) to \(choice.high)").tag(RepRange?.some(choice))
            }
        }
    }
}

/// Whether an exercise's left and right sides are logged on their own, in the add and edit forms.
struct EachSideToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Log left and right")
                Text("For one arm or leg at a time").font(.caption).foregroundStyle(Theme.text2)
            }
        }
        .tint(Theme.train)
    }
}

/// What an exercise works: the guess from its name, or the choice made here, one muscle a line.
struct MuscleFields: View {
    let name: String
    @Binding var muscles: MuscleWork?

    private var current: MuscleWork? { muscles ?? MuscleWork.guess(name) }

    var body: some View {
        DisclosureGroup {
            ForEach(Muscle.allCases) { muscle in
                Picker(LiftText.muscle(muscle), selection: role(of: muscle)) {
                    Text("Not worked").tag(MuscleWork.Role.none)
                    Text("Helps").tag(MuscleWork.Role.helps)
                    Text("Main").tag(MuscleWork.Role.main)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text("Muscles")
                Text(summary).font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var summary: String {
        guard let current else { return "Not chosen, so its sets aren't counted per muscle" }
        let text = LiftText.muscles(current)
        return muscles == nil ? "\(text) (from the name)" : text
    }

    private func role(of muscle: Muscle) -> Binding<MuscleWork.Role> {
        Binding(get: { current?.role(muscle) ?? .none },
                set: { muscles = (current ?? MuscleWork(main: [])).with(muscle, $0) })
    }
}
