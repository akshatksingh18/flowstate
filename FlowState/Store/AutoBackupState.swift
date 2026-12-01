import Foundation

/// What the automatic backup remembers on this phone, and its rules. Pure.
struct AutoBackupState: Codable, Equatable {
    /// "iCloud Drive", "On My iPhone", or the folder's name.
    var place: String
    /// Reaches the chosen folder again after a relaunch.
    var bookmark: Data
    var last: Date?
    var bytes: Int?
    /// What the store held at the last backup.
    var mark: String?
    /// Why the last attempt failed; nil after one that worked.
    var failure: String?

    /// The newest files kept in the folder.
    static let keeps = 5
    private static let prefix = "FlowState-auto-"
    private static let suffix = ".fsbackup"

    init(place: String, bookmark: Data, last: Date? = nil, bytes: Int? = nil, mark: String? = nil, failure: String? = nil) {
        self.place = place
        self.bookmark = bookmark
        self.last = last
        self.bytes = bytes
        self.mark = mark
        self.failure = failure
    }

    /// At most once a day and only after a change; a failed attempt is tried at every opening.
    func isDue(mark: String, now: Date, calendar: Calendar = .current) -> Bool {
        if failure != nil { return true }
        guard let last else { return true }
        return Day(last, calendar: calendar) != Day(now, calendar: calendar) && mark != self.mark
    }

    /// Named apart from exports made by hand, so those are never deleted.
    static func fileName(_ day: Day) -> String { "\(prefix)\(day.key)\(suffix)" }

    /// The folder's automatic backups past the newest `keeps`.
    static func excess(_ names: [String]) -> [String] {
        Array(names.filter { $0.hasPrefix(prefix) && $0.hasSuffix(suffix) }.sorted(by: >).dropFirst(keeps))
    }

    /// Where a picked folder is, in the words Files uses.
    static func place(path: String) -> String {
        if path.contains("com~apple~CloudDocs") || path.contains("/Mobile Documents/") { return "iCloud Drive" }
        if path.contains("/File Provider Storage") { return "On My iPhone" }
        return (path as NSString).lastPathComponent
    }
}
