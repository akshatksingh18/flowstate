import SwiftUI

/// A round − or + for stepping a number; holding it repeats.
struct StepButton: View {
    let symbol: String
    let name: String
    let step: () -> Void

    var body: some View {
        Button(action: step) {
            Image(systemName: symbol).font(Theme.font(16, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.track))
                .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Theme.accent)
        .accessibilityLabel(name)
        .buttonRepeatBehavior(.enabled)
    }
}
