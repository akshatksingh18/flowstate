import Foundation

/// Plain summary statistics; nil when there are too few values.
enum Statistics {
    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// Sample standard deviation; nil with fewer than two values.
    static func standardDeviation(_ values: [Double]) -> Double? {
        guard values.count >= 2, let mean = mean(values) else { return nil }
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count - 1)
        return variance.squareRoot()
    }

    struct Line: Equatable {
        let slope: Double
        /// The slope's standard error.
        let error: Double
    }

    /// The least-squares line through the points; nil with fewer than three or no spread in `xs`.
    static func line(_ xs: [Double], _ ys: [Double]) -> Line? {
        guard xs.count == ys.count, xs.count >= 3, let meanX = mean(xs), let meanY = mean(ys) else { return nil }
        var spread = 0.0, together = 0.0
        for (x, y) in zip(xs, ys) {
            spread += (x - meanX) * (x - meanX)
            together += (x - meanX) * (y - meanY)
        }
        guard spread > 0 else { return nil }
        let slope = together / spread
        var missed = 0.0
        for (x, y) in zip(xs, ys) {
            let miss = y - meanY - slope * (x - meanX)
            missed += miss * miss
        }
        return Line(slope: slope, error: (missed / Double(xs.count - 2) / spread).squareRoot())
    }
}
