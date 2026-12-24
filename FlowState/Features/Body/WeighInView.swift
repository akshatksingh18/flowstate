import SwiftUI

/// The weigh-in sheet: a big number starting at the last weigh-in, a 0.1 fine-tune stepper,
/// kg or lb, and the time. Saving also writes it to Apple Health. With `correcting`, it edits
/// that weigh-in's value instead.
struct WeighInView: View {
    let data: ScreenData
    let last: WeightReading?
    var correcting: WeightReading?
    let onDone: () -> Void

    @State private var text: String
    @State private var unit: MassUnit
    @State private var time = Date.now
    @State private var savedID: UUID?

    init(data: ScreenData, last: WeightReading?, correcting: WeightReading? = nil, onDone: @escaping () -> Void) {
        self.data = data
        self.last = last
        self.correcting = correcting
        self.onDone = onDone
        let start = correcting ?? last
        // A correction keeps the unit it was weighed in; a new weigh-in starts in the chosen unit.
        let unit = correcting?.enteredUnit ?? data.preferences.massUnit ?? last?.enteredUnit ?? .kg
        _unit = State(initialValue: unit)
        _text = State(initialValue: start.map { FoodForm.text(unit.value(fromKilograms: $0.kilograms)) } ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(correcting == nil ? "Weigh-in" : "Correct weigh-in").font(Theme.font(17, weight: .semibold))
                    if savedID == nil { Text(note).font(Theme.font(13)).foregroundStyle(Theme.text2) }
                }
                Spacer(minLength: 0)
                if savedID == nil { Button("Cancel", action: onDone).foregroundStyle(Theme.accent) }
            }

            if let id = savedID {
                Text("Weigh-in saved").font(.headline)
                HStack {
                    Button {
                        if data.deleteWeight(id) { savedID = nil; Haptics.tick() }
                    } label: {
                        Text("Undo weigh-in").frame(minHeight: 44).contentShape(Rectangle())
                    }
                    Spacer()
                    Button(action: onDone) {
                        Text("Done").fontWeight(.semibold).frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                }
            } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                TextField("0.0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(Theme.number(56, weight: .bold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Weight")
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                Picker("Unit", selection: Binding(get: { unit }, set: changeUnit)) {
                    ForEach(MassUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 96)
            }

            HStack {
                Text("Fine-tune").font(Theme.font(15))
                Spacer()
                Button { nudge(-0.1) } label: { Image(systemName: "minus").frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .accessibilityLabel("Less 0.1")
                Text("0.1").font(Theme.number(14, weight: .regular)).foregroundStyle(Theme.text2)
                Button { nudge(0.1) } label: { Image(systemName: "plus").frame(width: 44, height: 44).contentShape(Rectangle()) }
                    .accessibilityLabel("More 0.1")
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.text)

            if correcting == nil {
                DatePicker("Time", selection: $time, in: ...Date.now, displayedComponents: [.date, .hourAndMinute])
                    .font(Theme.font(15))
            }

            if let problem {
                Text(problem).font(.caption).foregroundStyle(Theme.red)
            } else if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red)
            }

            Button(action: save) {
                Text(correcting == nil ? "Save" : "Save change")
                    .font(Theme.font(16, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().fill(Theme.accent))
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .disabled(value == nil || problem != nil)
            .opacity(value == nil || problem != nil ? 0.5 : 1)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(Theme.surface.ignoresSafeArea())
    }

    private var note: String {
        if let correcting {
            return Format.stamp(correcting.measuredAt)
        }
        if data.preferences.quiet { return "The first of each day counts as that day's weight." }
        guard let last else { return "Your first weigh-in. The first of each day counts as that day's weight." }
        return "Starts at your last one, \(BodyModel.weight(last.kilograms, last.enteredUnit)) \(last.enteredUnit.rawValue) · \(Format.dayTitle(last.day, today: Day(.now)))"
    }

    private var value: Double? { FoodForm.number(text) }

    private var problem: String? {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        guard let value else { return "Not a number." }
        return (try? BodyLog.kilograms(value, unit)) == nil ? BodyLog.Failure.implausibleWeight.localizedDescription : nil
    }

    private func nudge(_ step: Double) {
        let current = value ?? last.map { unit.value(fromKilograms: $0.kilograms) } ?? 0
        text = FoodForm.text(max(0, ((current + step) * 10).rounded() / 10))
        Haptics.tick()
    }

    /// Switching unit converts the number, so the weight stays the same.
    private func changeUnit(_ new: MassUnit) {
        if let value { text = FoodForm.text(new.value(fromKilograms: unit.kilograms(value))) }
        unit = new
    }

    private func save() {
        guard let value else { return }
        if savedID != nil { onDone(); return }
        if let correcting {
            if data.correctWeight(correcting, to: value, unit) { Haptics.saved(); onDone() }
        } else if let reading = data.weigh(value, unit, at: time) {
            savedID = reading.id
            Haptics.saved()
        }
    }
}
