import Foundation

/// A crash or a freeze, as Apple's MetricKit reported it to FlowState on this iPhone.
struct ProblemReport: Codable, Equatable, Identifiable {
    enum Kind: String, Codable {
        case crash, hang
    }

    let id: UUID
    let kind: Kind
    /// When it happened, as near as the report says (the end of its window).
    let at: Date
    /// The app's build number then.
    let build: String?
    /// The tab on screen, or nil when the app was in the background.
    let tab: String?
    /// Mach exception type and Unix signal, for a crash.
    let exception: Int?
    let signal: Int?
    /// iOS's own reason, when it ended the app.
    let reason: String?
    /// For a freeze.
    let hangSeconds: Double?
}

/// Problem reports kept as files in Application Support: an index and each report's full JSON, which
/// leaves the phone only when shared. The newest 20 within 90 days are kept. Not in the backup or the
/// spreadsheet. Also remembers the tab on screen, so a crash can say where it happened, and when
/// Today's note was dismissed.
struct ProblemLog {
    static let keep = 20
    static let days = 90
    static let tabKey = "problemTab"
    static let dismissedKey = "problemNoteDismissed"

    let folder: URL

    /// The app's own: a folder in Application Support.
    static func standard() throws -> ProblemLog {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return ProblemLog(folder: support.appendingPathComponent("ProblemReports", isDirectory: true))
    }

    private var index: URL { folder.appendingPathComponent("reports.json") }

    /// The report's full JSON, as MetricKit gave it.
    func file(_ report: ProblemReport) -> URL {
        folder.appendingPathComponent("\(report.kind.rawValue)-\(report.id.uuidString).json")
    }

    /// Newest first.
    func all() throws -> [ProblemReport] {
        guard FileManager.default.fileExists(atPath: index.path) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([ProblemReport].self, from: Data(contentsOf: index)).sorted { $0.at > $1.at }
    }

    /// Saves new reports and their JSON, then drops what is past 90 days or beyond the newest 20.
    func save(_ reports: [(ProblemReport, Data)], now: Date = .now) throws {
        guard !reports.isEmpty else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (report, json) in reports { try json.write(to: file(report), options: [.atomic, .completeFileProtection]) }
        let cutoff = now.addingTimeInterval(-Double(Self.days) * 86_400)
        let everything = (try all()) + reports.map(\.0)
        let kept = Array(everything.filter { $0.at >= cutoff }.sorted { $0.at > $1.at }.prefix(Self.keep))
        for old in everything where !kept.contains(old) { try? FileManager.default.removeItem(at: file(old)) }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(kept).write(to: index, options: [.atomic, .completeFileProtection])
    }

    /// The tab on screen now, or nil in the background.
    static func recordScreen(_ tab: String?, defaults: UserDefaults = .standard) {
        if let tab { defaults.set(tab, forKey: tabKey) } else { defaults.removeObject(forKey: tabKey) }
    }

    /// The tab on screen when the app last stopped, read before this launch shows any.
    static func lastScreen(defaults: UserDefaults = .standard) -> String? { defaults.string(forKey: tabKey) }

    static func noteDismissed(defaults: UserDefaults = .standard) -> Date? { defaults.object(forKey: dismissedKey) as? Date }

    static func dismissNote(now: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(now, forKey: dismissedKey)
    }

    /// The crash Today's note is about: the newest in the last 7 days, after the note was last dismissed.
    static func noteReport(_ reports: [ProblemReport], dismissed: Date?, now: Date) -> ProblemReport? {
        reports.filter { $0.kind == .crash && $0.at > now.addingTimeInterval(-7 * 86_400) && $0.at > (dismissed ?? .distantPast) }
            .max { $0.at < $1.at }
    }
}
