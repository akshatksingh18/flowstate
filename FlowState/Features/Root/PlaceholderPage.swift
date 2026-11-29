import SwiftUI

/// A tab whose screens come in a later phase.
struct PlaceholderPage: View {
    let tab: AppTab
    let note: String

    var body: some View {
        NavigationStack {
            ScrollView {
                Panel {
                    Text(note).font(.system(size: 15)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Theme.gutter)
            }
            .flowPage()
            .navigationTitle(tab.rawValue)
        }
    }
}
