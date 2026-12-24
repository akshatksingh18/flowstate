import SwiftUI

/// A form in a sheet: once something in it changed, pulling the sheet down no longer closes it, so
/// typing isn't lost by accident. Cancel, Back and Save still leave it. Scrolling the form puts the
/// keyboard away, as the number pad has no key for it.
struct KeepsTyping<Value: Equatable>: ViewModifier {
    let value: Value
    @State private var first: Value?

    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.immediately)
            .onAppear { if first == nil { first = value } }
            .interactiveDismissDisabled(Self.isChanged(value, from: first))
    }

    static func isChanged(_ value: Value, from first: Value?) -> Bool {
        first.map { $0 != value } ?? false
    }
}

extension View {
    /// `value` holds everything the form would lose.
    func keepsTyping<Value: Equatable>(_ value: Value) -> some View {
        modifier(KeepsTyping(value: value))
    }
}
