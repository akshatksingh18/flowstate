import SwiftUI

/// A sheet's Save, Add or Export in the toolbar, dimmed while it can't be used: the page's own text colour
/// otherwise hides that.
struct SheetButton: View {
    let title: String
    var disabled = false
    let action: () -> Void

    init(_ title: String, disabled: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.disabled = disabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title).foregroundStyle(disabled ? AnyShapeStyle(Theme.text2.opacity(0.5)) : AnyShapeStyle(.foreground))
        }
        .disabled(disabled)
    }
}
