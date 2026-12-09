import Foundation

/// FlowState's overnight RMSSD beside Apple's own (iOS 27), night by night, so the two can be
/// compared on real nights before deciding whether Apple's could replace ours. Diagnostics only:
/// Recovery, baselines and every score keep reading ours.
struct RMSSDComparison: Equatable {
    struct Night: Equatable {
        let day: Day
        /// ms, ours from the Watch's beat-to-beat series
        let own: Double?
        /// ms, Apple's
        let apple: Double?

        /// ms, Apple's minus ours; nil unless both exist.
        var difference: Double? {
            guard let own, let apple else { return nil }
            return apple - own
        }
    }

    /// Nights listed.
    static let span = 14
    /// Nights with both values before a median difference is given.
    static let minimumPaired = 5

    /// Newest first, at most `span`.
    let nights: [Night]
    /// Nights in `nights` with both values.
    let pairedCount: Int
    /// ms, the median of Apple's minus ours; nil under `minimumPaired` nights with both.
    let medianDifference: Double?
    /// Percent of ours, the median of (Apple's − ours) / ours; nil when `medianDifference` is.
    let medianPercent: Double?

    init(_ nights: [Night]) {
        self.nights = Array(nights.sorted { $0.day > $1.day }.prefix(Self.span))
        let paired = self.nights.filter { $0.difference != nil }
        pairedCount = paired.count
        guard paired.count >= Self.minimumPaired else {
            medianDifference = nil
            medianPercent = nil
            return
        }
        medianDifference = Statistics.median(paired.compactMap(\.difference))
        medianPercent = Statistics.median(paired.compactMap { night in
            guard let own = night.own, own > 0, let difference = night.difference else { return nil }
            return difference / own * 100
        })
    }

    /// The stored days that had a main sleep.
    init(history: [DailyInputs]) {
        self.init(history.filter { $0.sleep != nil }.map {
            Night(day: $0.day, own: $0.overnightRMSSD, apple: $0.appleOvernightRMSSD)
        })
    }

    /// One line: the median difference, or how many nights with both it is waiting for.
    var summary: String {
        guard let medianDifference else {
            return "Median difference after \(Self.minimumPaired) nights with both; \(pairedCount) so far"
        }
        let percent = medianPercent.map { String(format: ", %+.0f%%", $0) } ?? ""
        return String(format: "Apple's minus ours: median %+.1f ms", medianDifference) + percent + " over \(pairedCount) nights"
    }
}
