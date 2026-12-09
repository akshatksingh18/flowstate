import SwiftUI

/// Diagnostics' section listing FlowState's overnight RMSSD beside Apple's (iOS 27) for the last
/// nights, with their median difference once enough nights have both.
struct RMSSDComparisonSection: View {
    let history: [DailyInputs]

    private static let hasAppleRMSSD: Bool = {
        if #available(iOS 27, *) { return true }
        return false
    }()

    var body: some View {
        let comparison = RMSSDComparison(history: history)
        Section("Overnight RMSSD, ours and Apple's") {
            if !Self.hasAppleRMSSD {
                Text("Apple's RMSSD needs iOS 27 on the phone and watchOS 27 on the Watch.")
                    .foregroundStyle(.secondary)
            }
            Text(comparison.summary).font(.caption)
            if comparison.nights.isEmpty {
                Text("No stored nights yet").foregroundStyle(.secondary)
            }
            ForEach(comparison.nights, id: \.day) { night in
                LabeledContent(night.day.key, value: Self.text(night))
                    .font(.caption.monospaced())
            }
        }
    }

    /// Ours, Apple's and Apple's minus ours, in ms; a dash where one is missing.
    private static func text(_ night: RMSSDComparison.Night) -> String {
        func value(_ number: Double?, _ format: String) -> String {
            number.map { String(format: format, $0) } ?? "–"
        }
        return "ours \(value(night.own, "%.0f")), Apple \(value(night.apple, "%.0f")), Δ \(value(night.difference, "%+.0f")) ms"
    }
}
