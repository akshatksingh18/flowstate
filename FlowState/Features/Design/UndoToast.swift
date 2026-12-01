import SwiftUI

/// What one tap just saved, shown at the foot of the page for a few seconds with Undo.
struct UndoToast: Identifiable {
    let id = UUID()
    let text: String
    /// False when it couldn't be taken back; the page then shows why.
    let undo: @MainActor () -> Bool
}

extension View {
    func undoToast(_ toast: Binding<UndoToast?>) -> some View { modifier(UndoToastBar(toast: toast)) }
}

private struct UndoToastBar: ViewModifier {
    @Binding var toast: UndoToast?

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// Longer with VoiceOver, which has to travel to the button, and in demo mode for its screenshot.
    private var seconds: Double { voiceOver || DemoMode.isOn ? 30 : 6 }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast { bar(toast).transition(.move(edge: .bottom).combined(with: .opacity)) }
            }
            .animation(.snappy, value: toast?.id)
            .task(id: toast?.id) {
                guard let shown = toast else { return }
                AccessibilityNotification.Announcement(shown.text).post()
                try? await Task.sleep(for: .seconds(seconds))
                if !Task.isCancelled, toast?.id == shown.id { toast = nil }
            }
    }

    private func bar(_ shown: UndoToast) -> some View {
        HStack(spacing: 12) {
            Text(shown.text).font(Theme.font(15, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Undo") {
                if shown.undo() { Haptics.tick() } else { Haptics.refused() }
                toast = nil
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            .accessibilityHint("Takes back what was just saved")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PanelSurface().shadow(color: .black.opacity(0.5), radius: 12, y: 4))
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 8)
    }
}
