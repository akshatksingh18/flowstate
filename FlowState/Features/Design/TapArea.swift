import SwiftUI

/// A text button that answers over Apple's 44-point minimum height, not only on its words, and
/// is dimmed while it can't be used (the page's text colour otherwise hides that).
struct TapArea: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.5 : 1)
    }
}
