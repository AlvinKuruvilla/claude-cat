import Foundation
import SQLite3

/// Reads Google Antigravity's own summary of its conversations: one row each, with a name and a status.
/// The same database holds a search index of what was said. That is never read.
public final class AntigravityReader {
    public static let appID = "com.google.antigravity"
    public static let standardFile = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".gemini/antigravity/conversation_summaries.db")

    /// One conversation. A parent speaks for the helpers it started, which have rows of their own.
    struct Row { let id: String, parent: String, title: String, folders: String, working: Bool, blocked: Bool }

    private let file: URL
    private let isRunning: () -> Bool
    private var seen: [Stamp?] = [], known: [Session] = [], failingSince: Date?
    private struct Stamp: Equatable { let changed: Date, size: Int }

    /// isRunning: whether the Antigravity app is open. When it isn't, nothing can be working, whatever the file last said.
    public init(file: URL = AntigravityReader.standardFile, isRunning: @escaping () -> Bool) { self.file = file; self.isRunning = isRunning }

    /// Set when the conversations have been unreadable for a while, which must never look like "nothing is waiting".
    public private(set) var trouble = false

    /// nil if Antigravity has never been used on this Mac.
    public func read(now: Date = Date()) -> [Session]? {
        guard FileManager.default.fileExists(atPath: file.path) else { reset(); return nil }
        guard isRunning() else { reset(); return [] }
        // New rows land in the "-wal" file first. Looked at before reading, so a change during the read is caught next time.
        let stamps = [file.path, file.path + "-wal"].map(Self.stamp)
        if stamps == seen, failingSince == nil { return known }
        if let rows = rows() {
            seen = stamps; known = Self.sessions(rows); failingSince = nil; trouble = false
        } else {
            // Probably busy, so keep the last good look for a moment.
            let since = failingSince ?? now
            failingSince = since
            if now.timeIntervalSince(since) > 10 { trouble = true; known = [] }
        }
        return known
    }

    private func reset() { seen = []; known = []; failingSince = nil; trouble = false }

    private static func stamp(_ path: String) -> Stamp? {
        guard let a = try? FileManager.default.attributesOfItem(atPath: path), let changed = a[.modificationDate] as? Date else { return nil }
        return Stamp(changed: changed, size: a[.size] as? Int ?? 0)
    }

    /// nil means the file can't be read or isn't in the form this code knows.
    private func rows() -> [Row]? {
        if let rows = rows(settled: false) { return rows }
        // Antigravity removes the "-wal" file when it has nothing to write, and SQLite won't open the database read-only without it.
        // Everything is in the main file then, so read that alone. If the "-wal" file came back meanwhile, the look may be torn.
        func settled() -> Bool { !FileManager.default.fileExists(atPath: file.path + "-wal") }
        guard settled(), let rows = rows(settled: true), settled() else { return nil }
        return rows
    }

    /// settled: nobody is writing, so SQLite needs no other files and no locks.
    private func rows(settled: Bool) -> [Row]? {
        var db: OpaquePointer?, query: OpaquePointer?
        defer { sqlite3_finalize(query); sqlite3_close(db) }
        let uri = file.absoluteString + (settled ? "?immutable=1" : "")
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK else { return nil }
        sqlite3_busy_timeout(db, 50)
        let sql = """
        SELECT conversation_id, parent_conversation_id, title, workspace_uris, status, not_fully_idle, raw_summary
        FROM conversation_summaries WHERE NOT killed
        """
        guard sqlite3_prepare_v2(db, sql, -1, &query, nil) == SQLITE_OK else { return nil }
        func text(_ column: Int32) -> String { sqlite3_column_text(query, column).map { String(cString: $0) } ?? "" }
        var rows: [Row] = []
        while true {
            switch sqlite3_step(query) {
            case SQLITE_DONE: return rows
            case SQLITE_ROW:
                let working: Bool
                switch text(4) {
                case "CASCADE_RUN_STATUS_RUNNING": working = true
                // Antigravity itself goes by not_fully_idle for these, as helpers can still be at it.
                case "CASCADE_RUN_STATUS_IDLE", "CASCADE_RUN_STATUS_BUSY", "CASCADE_RUN_STATUS_CANCELING", "CASCADE_RUN_STATUS_UNSPECIFIED", "":
                    working = sqlite3_column_int(query, 5) != 0
                default: return nil
                }
                let size = Int(sqlite3_column_bytes(query, 6))
                let summary = sqlite3_column_blob(query, 6).map { Data(bytes: $0, count: size) } ?? Data()
                guard let blocked = Self.hasWaitingSteps(summary) else { return nil }
                rows.append(Row(id: text(0), parent: text(1), title: text(2), folders: text(3), working: working, blocked: blocked))
            default: return nil
            }
        }
    }

    /// The summary is a protobuf message, and its field 8 lists the steps waiting for the user. nil if it isn't protobuf.
    static func hasWaitingSteps(_ message: Data) -> Bool? {
        let bytes = [UInt8](message)
        var i = 0, found = false
        func number() -> UInt64? {
            var value: UInt64 = 0, shift: UInt64 = 0
            while i < bytes.count, shift < 64 {
                let byte = bytes[i]; i += 1
                value |= UInt64(byte & 0x7f) << shift
                if byte & 0x80 == 0 { return value }
                shift += 7
            }
            return nil
        }
        while i < bytes.count {
            guard let key = number(), key >> 3 > 0 else { return nil }
            switch key & 7 {
            case 0: guard number() != nil else { return nil }
            case 1: i += 8
            case 2:
                guard let length = number(), length <= UInt64(bytes.count - i) else { return nil }
                i += Int(length)
                if key >> 3 == 8 { found = true }
            case 5: i += 4
            default: return nil
            }
        }
        return i == bytes.count ? found : nil
    }

    static func sessions(_ rows: [Row]) -> [Session] {
        let parents = Dictionary(rows.map { ($0.id, $0.parent) }, uniquingKeysWith: { a, _ in a })
        /// The conversation the user started, which is the one Antigravity lists. nil if it is gone.
        func top(_ id: String) -> String? {
            var id = id
            for _ in 0..<20 {
                guard let parent = parents[id] else { return nil }
                if parent.isEmpty { return id }
                id = parent
            }
            return nil
        }
        var blocked: Set<String> = [], working: Set<String> = []
        for row in rows where row.blocked || row.working {
            guard let id = top(row.id) else { continue }
            if row.blocked { blocked.insert(id) }
            if row.working { working.insert(id) }
        }
        return rows.filter { $0.parent.isEmpty && !$0.id.isEmpty }.map { row in
            Session(id: row.id, pid: 0, name: row.title.isEmpty ? folderName(row.folders) ?? "New conversation" : row.title,
                    status: blocked.contains(row.id) ? .waiting : working.contains(row.id) ? .busy : .idle, app: .antigravity)
        }
    }

    /// workspace_uris is a JSON list, as in ["file:///Users/me/my-site"].
    private static func folderName(_ uris: String) -> String? {
        let list = (try? JSONSerialization.jsonObject(with: Data(uris.utf8))) as? [String]
        return list?.first.flatMap(URL.init(string:)).map(\.lastPathComponent).flatMap { $0.isEmpty || $0 == "/" ? nil : $0 }
    }
}
