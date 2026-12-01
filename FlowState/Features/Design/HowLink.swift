import SwiftUI

/// The last line of a page: opens its explanation.
struct HowLink: View {
    let how: HowItWorks

    @State private var isOpen = false

    var body: some View {
        Panel(flush: true) {
            Button { isOpen = true } label: {
                HStack {
                    Text("How this works").font(.system(size: 15))
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.text2)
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

private struct HowSheet: View {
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
                Text(part.text).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
                ForEach(part.rows.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(part.rows[index].label).font(.system(size: 14))
                        Spacer(minLength: 8)
                        Text(part.rows[index].value).font(.system(size: 14)).foregroundStyle(Theme.text2)
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
