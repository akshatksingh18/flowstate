import SwiftUI

/// This week's goal check-in on the Food page: the suggested goal, Use and Not now, or On track
/// with OK, and how it is worked out.
struct CheckInPanel: View {
    let words: CheckInWords
    let how: HowItWorks
    let use: () -> Void
    let dismiss: () -> Void

    @State private var explains = false

    var body: some View {
        Panel("Weekly check-in", trailing: words.use == nil ? nil : "food goal") {
            VStack(alignment: .leading, spacing: 4) {
                if words.use != nil {
                    Text(words.value).font(Theme.number(34, weight: .bold))
                }
                Text(words.say).font(Theme.font(16, weight: .semibold))
                Text(words.detail).font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                if let title = words.use {
                    Button(action: use) { Text(title).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).foregroundStyle(Theme.page)
                        .tint(Theme.accent)
                }
                Button(action: dismiss) { Text(words.use == nil ? "OK" : "Not now").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .padding(.top, 10)
            Button { explains = true } label: {
                HStack {
                    Text("How this is worked out").font(Theme.font(15))
                    Spacer()
                    Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $explains) { HowSheet(how: how) }
        .task { if DemoMode.page == "check-in-how" { explains = true } }
    }
}
