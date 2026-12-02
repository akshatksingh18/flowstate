import SwiftUI

/// A weigh-in typed in place: the last weight with − and +, the number open to typing, and Save,
/// with the last weigh-in or what is wrong with the number underneath.
struct WeightStepper: View {
    let weight: MorningWeight
    /// Whether the line underneath names the last weigh-in; it still says when the number can't be saved.
    var showsLast = true
    /// Saves the number in the stepper's unit.
    let save: (Double) -> Void

    @FocusState private var typing: Bool
    @State private var text: String

    init(weight: MorningWeight, showsLast: Bool = true, save: @escaping (Double) -> Void) {
        self.weight = weight
        self.showsLast = showsLast
        self.save = save
        _text = State(initialValue: FoodForm.text(weight.start))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SideBySide(spacing: 12, from: .xxLarge) {
                HStack(spacing: 0) {
                    StepButton(symbol: "minus", name: "Less 0.1") { nudge(-0.1) }
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        TextField("Weight", text: $text)
                            .keyboardType(.decimalPad)
                            .focused($typing)
                            .font(Theme.number(24, weight: .bold))
                            .multilineTextAlignment(.trailing)
                            .fixedSize()
                            .accessibilityLabel("Weight in \(weight.unit.rawValue)")
                        Text(weight.unit.rawValue).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { typing = true }
                    StepButton(symbol: "plus", name: "More 0.1") { nudge(0.1) }
                }
                .frame(maxWidth: .infinity)
                Button {
                    typing = false
                    if let kept { save(kept) }
                } label: {
                    Text("Save").font(Theme.font(16, weight: .semibold))
                        .padding(.horizontal, 22)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Theme.accent))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.black)
                .disabled(kept == nil)
                .opacity(kept == nil ? 0.5 : 1)
            }
            if showsLast || kept == nil {
                Text(note).font(Theme.font(13)).foregroundStyle(kept == nil ? Theme.red : Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .dynamicTypeSize(...TextSize.largestInTables)
        .onChange(of: weight) { text = FoodForm.text(weight.start) }
    }

    /// The typed number, nil unless it is a plausible weight.
    private var kept: Double? {
        guard let value = FoodForm.number(text), (try? BodyLog.kilograms(value, weight.unit)) != nil else { return nil }
        return value
    }

    private var note: String {
        guard kept != nil else { return "Type your weight in \(weight.unit.rawValue)." }
        let day = Format.dayTitle(weight.last.day, today: Day(DemoMode.now))
        return "\(day) \(BodyModel.weight(weight.last.kilograms, weight.unit)) \(weight.unit.rawValue)"
    }

    private func nudge(_ step: Double) {
        text = FoodForm.text(MorningWeight.stepped(FoodForm.number(text) ?? weight.start, by: step))
        Haptics.tick()
    }
}
