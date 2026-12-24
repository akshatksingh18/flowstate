import Foundation

/// What the problem reports list and Today's note say. Pure.
enum ProblemWords {
    static let footer = "Apple hands these to FlowState on this iPhone after the next launch. They stay here, the newest "
        + "\(ProblemLog.keep) within \(ProblemLog.days) days, and leave only if you share one."
    static let empty = "No crashes or freezes reported. Apple hands any to FlowState after the next launch."

    /// "Closed unexpectedly"; "Stopped responding for 4 s".
    static func title(_ report: ProblemReport) -> String {
        switch report.kind {
        case .crash: return "Closed unexpectedly"
        case .hang: return "Stopped responding" + (report.hangSeconds.map { " for \(Int($0.rounded())) s" } ?? "")
        }
    }

    /// "Dec 6, 21:14 · build 56 · on the Lifts tab".
    static func sub(_ report: ProblemReport, calendar: Calendar = .current) -> String {
        var parts = [when(report.at, calendar: calendar)]
        if let build = report.build { parts.append("build \(build)") }
        if report.kind == .crash { parts.append(place(report)) }
        return parts.joined(separator: " · ")
    }

    /// "on the Lifts tab", "in the background".
    static func place(_ report: ProblemReport) -> String {
        report.tab.map { "on the \($0) tab" } ?? "in the background"
    }

    /// What the crash was, in words, then Apple's names: "A Swift check failed (a missing value or an
    /// index out of range) · EXC_BREAKPOINT, SIGTRAP".
    static func cause(_ report: ProblemReport) -> String? {
        guard report.kind == .crash else { return nil }
        let names = [report.exception.flatMap(exceptionName), report.signal.flatMap(signalName)].compactMap { $0 }
        let words: String? = report.reason.map { "iOS ended it: \(plain($0))" }
            ?? report.exception.flatMap(exceptionWords)
            ?? (report.signal == 9 ? "iOS ended it" : nil)
        let line = [words, names.isEmpty ? nil : names.joined(separator: ", ")].compactMap { $0 }.joined(separator: " · ")
        return line.isEmpty ? nil : line
    }

    /// iOS writes some reasons as a code inside a system object: the known ones in words, else the code alone.
    private static func plain(_ reason: String) -> String {
        let codes = [("8badf00d", "it took too long to respond"), ("dead10cc", "it held a file while in the background"),
                     ("c00010ff", "the iPhone was too hot"), ("baadca11", "it didn't report a call")]
        let lower = reason.lowercased()
        if let known = codes.first(where: { lower.contains($0.0) }) { return known.1 }
        guard reason.contains("<") || reason.count > 80 else { return reason }
        let code = reason.range(of: "0x[0-9a-fA-F]+", options: .regularExpression).map { " (code \(reason[$0]))" } ?? ""
        return "no plain reason given" + code
    }

    /// Today's note: "FlowState closed unexpectedly last night".
    static func noteTitle(_ report: ProblemReport, now: Date, calendar: Calendar = .current) -> String {
        let day = Day(report.at, calendar: calendar), today = Day(now, calendar: calendar)
        let when: String
        if day == today {
            when = "earlier today"
        } else if day == today.adding(days: -1, calendar: calendar) {
            when = calendar.component(.hour, from: report.at) >= 18 ? "last night" : "yesterday"
        } else {
            when = "on \(Format.shortDate(day, calendar: calendar))"
        }
        return "FlowState closed unexpectedly \(when)"
    }

    /// "21:14, on the Lifts tab. What you had saved is kept. The report is in Settings, under Problem reports."
    static func noteSub(_ report: ProblemReport, calendar: Calendar = .current) -> String {
        "\(Format.clock(report.at, calendar: calendar)), \(place(report)). What you had saved is kept. "
            + "The report is in Settings, under Problem reports."
    }

    /// Settings' row: "2 in the last 90 days" or "None".
    static func count(_ reports: [ProblemReport]) -> String {
        reports.isEmpty ? "None" : "\(reports.count) in the last \(ProblemLog.days) days"
    }

    private static func when(_ date: Date, calendar: Calendar) -> String {
        "\(Format.shortDate(Day(date, calendar: calendar), calendar: calendar)), \(Format.clock(date, calendar: calendar))"
    }

    private static func exceptionName(_ type: Int) -> String? {
        [1: "EXC_BAD_ACCESS", 2: "EXC_BAD_INSTRUCTION", 3: "EXC_ARITHMETIC", 6: "EXC_BREAKPOINT", 10: "EXC_CRASH",
         11: "EXC_RESOURCE", 12: "EXC_GUARD"][type]
    }

    private static func exceptionWords(_ type: Int) -> String? {
        [1: "It used memory it shouldn't have",
         3: "A sum that can't be done",
         6: "A Swift check failed (a missing value or an index out of range)",
         10: "It stopped itself",
         11: "It used too much of the phone"][type]
    }

    private static func signalName(_ signal: Int) -> String? {
        [4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 9: "SIGKILL", 10: "SIGBUS", 11: "SIGSEGV"][signal]
    }
}
