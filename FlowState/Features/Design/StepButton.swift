import SwiftUI

/// A round − or + for stepping a number; holding it repeats.
struct StepButton: View {
    let symbol: String
    let name: String
    let step: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: step) {
            Image(systemName: symbol).font(Theme.font(16, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.track))
                .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Theme.accent)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(name)
        .buttonRepeatBehavior(.enabled)
    }
}
