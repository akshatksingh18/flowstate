import SwiftUI

/// A number that counts up from zero when it first shows and rolls to a new value when it changes
/// (another day chosen). Text that isn't a plain number ("—", "3/14") shows as it is. With Reduce
/// Motion on it never moves.
struct MotionNumber: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0

    var body: some View {
        Group {
            if !reduceMotion, let number = CountedNumber(text) {
                CountingText(number: number, progress: progress)
            } else {
                Text(text)
            }
        }
        .contentTransition(.numericText())
        .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: text)
        .onAppear {
            guard progress < 1 else { return }
            if reduceMotion { progress = 1 } else { withAnimation(.easeOut(duration: 0.6)) { progress = 1 } }
        }
        .accessibilityLabel(text)
    }
}

/// A plain number as text: its sign, value, decimals and grouping, so a count shows the same way.
struct CountedNumber: Equatable {
    let text: String
    let sign: String
    let value: Double
    let digits: Int
    let grouped: Bool

    /// Nil for text that isn't a plain number: "—", "3/14", "7h 24m".
    init?(_ text: String) {
        var body = Substring(text)
        var sign = ""
        if let first = body.first, first == "-" || first == "−" || first == "+" {
            sign = String(first)
            body = body.dropFirst()
        }
        guard !body.isEmpty, body.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "," || $0 == ".") }),
              body.first?.isNumber == true, body.filter({ $0 == "." }).count <= 1 else { return nil }
        let plain = body.replacingOccurrences(of: ",", with: "")
        guard let value = Double(plain) else { return nil }
        self.text = text
        self.sign = sign
        self.value = value
        digits = plain.split(separator: ".", omittingEmptySubsequences: false).dropFirst().first?.count ?? 0
        grouped = body.contains(",")
    }

    /// The number at `share` of its value, written like the original; the original itself at 1.
    func text(at share: Double) -> String {
        guard share < 1 else { return text }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        formatter.usesGroupingSeparator = grouped
        formatter.groupingSeparator = ","
        formatter.groupingSize = 3
        formatter.decimalSeparator = "."
        return sign + (formatter.string(from: NSNumber(value: value * max(0, share))) ?? text)
    }
}

/// The number at `progress` of the way up, redrawn as the progress animates.
private struct CountingText: View, Animatable {
    let number: CountedNumber
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Text(number.text(at: progress))
    }
}
