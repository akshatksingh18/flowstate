import SwiftUI

/// The last line of a page: opens its explanation.
struct HowLink: View {
    let how: HowItWorks

    @State private var isOpen = false

    var body: some View {
        Panel(flush: true) {
            Button { isOpen = true } label: {
                HStack {
                    Text("How this works").font(Theme.font(15))
                    Spacer()
                    Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $isOpen) { HowSheet(how: how) }
        .task { if DemoMode.page == "how" { isOpen = true } }
    }
}

/// One explanation, as a sheet.
struct HowSheet: View {
    let how: HowItWorks

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(how.parts.indices, id: \.self) { index in
                        part(how.parts[index])
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle(how.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func part(_ part: HowItWorks.Part) -> some View {
        Panel(part.title) {
            VStack(alignment: .leading, spacing: 12) {
                Text(part.text).font(Theme.font(15)).fixedSize(horizontal: false, vertical: true)
                ForEach(part.rows.indices, id: \.self) { index in
                    SideBySide(alignment: .firstTextBaseline, spacing: 12) {
                        Text(part.rows[index].label).font(Theme.font(14))
                        SideGap()
                        Text(part.rows[index].value).font(Theme.font(14)).foregroundStyle(Theme.text2)
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
