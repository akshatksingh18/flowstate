import Foundation

/// The folder picked for automatic backups: reached by its bookmark, written to and tidied. Runs off
/// the main thread.
enum AutoBackupFolder {
    enum Failure: LocalizedError, Equatable {
        case gone, noPassword

        var errorDescription: String? {
            switch self {
            case .gone: "The backup folder can't be found. Choose it again."
            case .noPassword: "The backup password is no longer on this iPhone. Turn automatic backup off and on again."
            }
        }
    }

    struct Choice: Equatable {
        let place: String
        let bookmark: Data
    }

    /// What iOS's folder picker returned, kept so it can be reached after a relaunch.
    static func choose(_ folder: URL) throws -> Choice {
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        return Choice(place: AutoBackupState.place(path: folder.path), bookmark: try folder.bookmarkData())
    }

    /// Writes one file, deletes the automatic ones past the newest five, and returns a fresh bookmark.
    static func write(_ data: Data, name: String, bookmark: Data) throws -> Data {
        var stale = false
        guard let folder = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale) else { throw Failure.gone }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        var isFolder: ObjCBool = false
        guard !folder.path.contains("/.Trash"), FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder),
              isFolder.boolValue else { throw Failure.gone }
        try coordinate(folder.appendingPathComponent(name), options: .forReplacing) { try data.write(to: $0, options: .atomic) }
        for old in AutoBackupState.excess(try FileManager.default.contentsOfDirectory(atPath: folder.path)) {
            try coordinate(folder.appendingPathComponent(old), options: .forDeleting) { try FileManager.default.removeItem(at: $0) }
        }
        return stale ? try folder.bookmarkData() : bookmark
    }

    /// Lets iCloud Drive and Files see the change.
    private static func coordinate(_ url: URL, options: NSFileCoordinator.WritingOptions, _ work: (URL) throws -> Void) throws {
        var coordinationError: NSError?
        var failure: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: options, error: &coordinationError) { url in
            do { try work(url) } catch { failure = error }
        }
        if let error = coordinationError ?? failure { throw error }
    }
}
