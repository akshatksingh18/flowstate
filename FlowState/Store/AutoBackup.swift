import Foundation
import Observation
import SwiftData

/// The encrypted backup the app makes by itself when opened, into a folder picked once. Off until
/// turned on in Settings; its state stays on this phone, outside the store.
@MainActor
@Observable
final class AutoBackup {
    /// Nil while off.
    private(set) var state: AutoBackupState?
    private(set) var isRunning = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let password: PasswordStore
    @ObservationIgnored private let iterations: UInt32
    private nonisolated static let key = "autoBackup"

    init(state: AutoBackupState?, defaults: UserDefaults = .standard, password: PasswordStore = .keychain,
         iterations: UInt32 = BackupCrypto.defaultIterations) {
        self.state = state
        self.defaults = defaults
        self.password = password
        self.iterations = iterations
    }

    nonisolated static func stored(in defaults: UserDefaults) -> AutoBackupState? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(AutoBackupState.self, from: $0) }
    }

    /// Saves the password, then makes the first backup; off again with the reason when that fails.
    func turnOn(_ folder: AutoBackupFolder.Choice, password text: String, _ container: ModelContainer?, now: Date = .now) async -> String? {
        do {
            try password.save(text)
        } catch {
            return Backup.message(error)
        }
        keep(AutoBackupState(place: folder.place, bookmark: folder.bookmark))
        await run(container, always: true, now: now)
        guard let failure = state?.failure else { return nil }
        return turnOff() ?? failure
    }

    /// Stops; the files already made stay. Returns why the password couldn't be removed.
    func turnOff() -> String? {
        keep(nil)
        do {
            try password.delete()
            return nil
        } catch {
            return Backup.message(error)
        }
    }

    /// Moves to another folder and backs up there now; the reason when that fails.
    func move(to folder: AutoBackupFolder.Choice, _ container: ModelContainer?, now: Date = .now) async -> String? {
        guard var moved = state else { return nil }
        moved.place = folder.place
        moved.bookmark = folder.bookmark
        keep(moved)
        await run(container, always: true, now: now)
        return state?.failure
    }

    /// Backs up when it is due, or always. A failure is kept in `state` for Today and Settings.
    func run(_ container: ModelContainer?, always: Bool = false, now: Date = .now, calendar: Calendar = .current) async {
        guard let container, var next = state, !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        do {
            let mark = try Self.mark(container.mainContext)
            guard always || next.isDue(mark: mark, now: now, calendar: calendar) else { return }
            guard let secret = try password.read() else { throw AutoBackupFolder.Failure.noPassword }
            let json = try JSONEncoder().encode(Backup.snapshot(container.mainContext, now: now))
            let name = AutoBackupState.fileName(Day(now, calendar: calendar))
            let bookmark = next.bookmark
            let iterations = self.iterations
            let written = try await Task.detached(priority: .utility) {
                let sealed = try BackupCrypto.seal(json, passphrase: secret, iterations: iterations)
                return (bytes: sealed.count, bookmark: try AutoBackupFolder.write(sealed, name: name, bookmark: bookmark))
            }.value
            next.bookmark = written.bookmark
            next.bytes = written.bytes
            next.last = now
            next.mark = mark
            next.failure = nil
            Backup.recordExport(now, defaults)
        } catch {
            next.failure = Backup.message(error)
        }
        // Turned off or moved while it ran: that stands.
        if state?.place == next.place { keep(next) }
    }

    /// Changes with every write to what the app owns. The daily summaries are left out: they come
    /// from Apple Health and can be read again.
    static func mark(_ context: ModelContext) throws -> String {
        var newest = FetchDescriptor<StoredRecord>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        newest.fetchLimit = 1
        let count = try context.fetchCount(FetchDescriptor<StoredRecord>())
        let updated = try context.fetch(newest).first?.updatedAt.timeIntervalSinceReferenceDate ?? 0
        return "\(count) \(updated)"
    }

    private func keep(_ state: AutoBackupState?) {
        self.state = state
        if let state, let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.key)
        } else {
            defaults.removeObject(forKey: Self.key)
        }
    }
}
