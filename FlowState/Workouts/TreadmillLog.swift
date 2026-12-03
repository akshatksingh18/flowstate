import Foundation
import SwiftData

/// The treadmill log's operations: the one session in progress and finished history. A session stays
/// in FlowState; the Watch records its own workout if one is started there.
@MainActor
struct TreadmillLog {
    enum Failure: Error, Equatable {
        case sessionAlreadyActive
    }

    let context: ModelContext

    private var store: RecordStore<TreadmillSession> { RecordStore(context: context) }

    /// Every session, oldest first.
    func all() throws -> [TreadmillSession] {
        try store.all()
    }

    /// The session in progress, if any; there is at most one.
    func active() throws -> TreadmillSession? {
        try store.all().last { $0.isActive }
    }

    @discardableResult
    func start(at date: Date = .now, mode: TreadmillSession.Mode = .walk) throws -> TreadmillSession {
        guard try active() == nil else { throw Failure.sessionAlreadyActive }
        let session = TreadmillSession.start(at: date, mode: mode)
        try store.save(session)
        return session
    }

    func save(_ session: TreadmillSession) throws {
        try store.save(session)
    }

    /// Finishes the session; one under a minute is deleted rather than kept.
    func finish(_ session: TreadmillSession, at date: Date = .now) throws {
        var session = session
        session.endedAt = max(date, session.startedAt)
        if date.timeIntervalSince(session.startedAt) < 60 {
            try store.delete(session.id)
        } else {
            try store.save(session)
        }
    }

    func delete(_ id: UUID) throws {
        try store.delete(id)
    }
}
