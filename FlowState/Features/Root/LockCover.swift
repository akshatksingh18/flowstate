import SwiftUI

/// What covers the app while it is locked, and in the app switcher while the lock is on.
struct LockCover: View {
    let lock: AppLock

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "faceid").font(.system(size: 56, weight: .light)).foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                if lock.isLocked {
                    Text("FlowState is locked").font(Theme.font(21, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    Text("Locks when you have been away for 1 minute.").font(Theme.font(14)).foregroundStyle(Theme.text2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button { Task { await lock.unlock() } } label: {
                        Text("Unlock with Face ID").font(Theme.font(16, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 8)
                            .frame(maxWidth: 280, minHeight: 48)
                            .background(Capsule().fill(Theme.accent))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.black)
                    .disabled(lock.isAsking)
                    .padding(.top, 10)
                } else {
                    Text("FlowState").font(Theme.font(21, weight: .semibold))
                }
            }
            .padding(.horizontal, 32)
        }
        .foregroundStyle(Theme.text)
    }
}
