import SwiftUI

/// The set to do now: its number, last time's, the weight and reps with − and +, and Log set. Tapping
/// a number types it, and tapping the set's own number makes it a warm-up. Log and drop logs the set
/// and opens a drop set about 20% lighter, with no rest.
struct NextSetBlock<Field: Hashable>: View {
    /// "Set 3", "Warm-up" or "Drop set".
    let title: String
    let isWarmUp: Bool
    let isDrop: Bool
    /// "82.5 × 7"; nil when last time had no such set.
    let last: String?
    let unit: LoadUnit
    let loadMode: LoadMode
    @Binding var load: String
    @Binding var reps: String
    /// What the empty fields show and Log set would log.
    let suggestion: (load: Double, reps: Int)?
    let focus: FocusState<Field?>.Binding
    let loadField: Field
    let repsField: Field
    let toggleWarmUp: () -> Void
    /// Steps the load (true) or the reps, up or down.
    let step: (_ isLoad: Bool, _ up: Bool) -> Void
    let log: () -> Void
    /// Logs the set and opens a drop set after it; nil for a warm-up.
    let logDrop: (() -> Void)?
    /// Logs every planned set left as shown, under its title; nil with fewer than 2 left.
    var logSetsLeft: (title: String, action: () -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button(action: toggleWarmUp) {
                    Text(title).font(Theme.font(15, weight: .semibold)).foregroundStyle(isWarmUp || isDrop ? Theme.yellow : Theme.text)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityHint(isDrop ? "Goes back to a straight set" : isWarmUp ? "Makes it a counted set" : "Makes it a warm-up")
                Spacer(minLength: 0)
                if isDrop {
                    Text("No rest · lighter").font(Theme.font(14)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.7)
                } else if let last {
                    Text("Last time \(last)").font(Theme.font(14)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            Text(LiftText.mode(loadMode) + " · " + unit.rawValue).font(.subheadline).foregroundStyle(Theme.accent)
            SideBySide(spacing: 8, from: .xxLarge) {
                stepper(isLoad: true, text: $load, prompt: suggestion.map { LiftText.load($0.load) }, unit: unit.rawValue,
                        size: LiftText.load(LiftPlan.loadStep(unit)), field: loadField)
                stepper(isLoad: false, text: $reps, prompt: suggestion.map { "\($0.reps)" }, unit: "reps", size: "1", field: repsField)
            }
            VStack(spacing: 4) {
                Button(action: log) {
                    Text(isWarmUp ? "Log warm-up" : isDrop ? "Log drop set" : "Log " + title.lowercased()).font(Theme.font(16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Capsule().fill(Theme.accent))
                        .contentShape(Capsule())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.black)
                .accessibilityLabel(isWarmUp ? "Log warm-up" : "Log \(title.lowercased())")
                if let logDrop {
                    Button(action: logDrop) {
                        Text(isDrop ? "Drop again" : "Log and drop").font(.subheadline)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 48)
                                .contentShape(Capsule())
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Theme.accent)
                    .accessibilityHint("Logs it, then opens a lighter set with no rest")
                }
            }
            if let logSetsLeft {
                Button(action: logSetsLeft.action) {
                    Text(logSetsLeft.title).font(Theme.font(14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Theme.accent)
                .accessibilityHint("Logs each set left at the weight and reps shown, with no rest")
            }
        }
        .padding(.vertical, 8)
    }

    /// An empty field shows what Log set would log, or a grey dash while there is nothing to log yet.
    private func stepper(isLoad: Bool, text: Binding<String>, prompt: String?, unit: String, size: String, field: Field) -> some View {
        HStack(spacing: 0) {
            StepButton(symbol: "minus", name: "\(size) \(size == "1" && !isLoad ? "rep" : unit) less") { step(isLoad, false) }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                TextField(isLoad ? "Load" : "Reps", text: text, prompt: Text(prompt ?? "–").foregroundStyle(prompt == nil ? Theme.text2 : Theme.text))
                    .keyboardType(isLoad ? .decimalPad : .numberPad)
                    .focused(focus, equals: field)
                    .font(Theme.number(20, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    // The page's scale factor would shrink a typed number but not the suggested one.
                    .minimumScaleFactor(1)
                    .fixedSize()
                Text(unit).font(Theme.font(12)).foregroundStyle(Theme.text2)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { focus.wrappedValue = field }
            StepButton(symbol: "plus", name: "\(size) \(size == "1" && !isLoad ? "rep" : unit) more") { step(isLoad, true) }
        }
        .padding(3)
        .background(Capsule().fill(Color.black.opacity(0.35)))
        .frame(maxWidth: .infinity)
    }
}
