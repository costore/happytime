import Darwin
import Foundation

struct SessionRecord<Selection: Codable>: Codable {
    var session: PlaySession?
    var selection: Selection?
}

struct SessionStore<Selection: Codable> {
    typealias Record = SessionRecord<Selection>
    let directory: URL

    private var url: URL { directory.appendingPathComponent("play.json") }

    func read() throws -> Record {
        try withLock { try load() }
    }

    /// The app and the monitor can change the shared state concurrently. Commit
    /// the grant before adjusting shields, under the same cross-process lock.
    @discardableResult
    func update(_ edit: (inout Record) throws -> Void, apply: (Record) -> Void = { _ in }) throws -> Record {
        try withLock {
            var state = try load()
            try edit(&state)
            try save(state)
            apply(state)
            return state
        }
    }

    @discardableResult
    func refresh(at now: Date, from source: UUID? = nil, apply: (Record) -> Void) throws -> Record {
        try withLock {
            var state = try load()
            guard var session = state.session else {
                if source == nil { apply(state) }
                return state
            }
            if let source, source != session.id { return state }
            if session.expireIfDue(at: now, from: source) {
                state.session = session
                try save(state)
            }
            if source == nil || session.isLocked { apply(state) }
            return state
        }
    }

    private func load() throws -> Record {
        do {
            return try JSONDecoder().decode(Record.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            return Record()
        }
    }

    private func save(_ record: Record) throws {
        let data = try JSONEncoder().encode(record)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }

    private func withLock<T>(_ work: () throws -> T) throws -> T {
        let descriptor = open(directory.appendingPathComponent("play.lock").path, O_CREAT | O_RDWR, 0o600)
        guard descriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else { throw CocoaError(.fileLocking) }
        defer { flock(descriptor, LOCK_UN) }
        return try work()
    }
}
