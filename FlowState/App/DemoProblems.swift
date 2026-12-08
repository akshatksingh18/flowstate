import Foundation

extension DemoData {
    /// Synthetic problem reports for the demo's list and Today's note: a crash last night on the
    /// Lifts tab, and a short freeze four days earlier.
    static func problems(now: Date, calendar: Calendar = .current) -> [ProblemReport] {
        let today = calendar.startOfDay(for: now)
        return [
            ProblemReport(id: UUID(), kind: .crash, at: today.addingTimeInterval(-(2 * 3_600 + 46 * 60)), build: "56", tab: "Lifts",
                          exception: 6, signal: 5, reason: nil, hangSeconds: nil),
            ProblemReport(id: UUID(), kind: .hang, at: today.addingTimeInterval(-(4 * 86_400 - 7 * 3_600 - 41 * 60)), build: "55", tab: nil,
                          exception: nil, signal: nil, reason: nil, hangSeconds: 4.2)
        ]
    }
}
