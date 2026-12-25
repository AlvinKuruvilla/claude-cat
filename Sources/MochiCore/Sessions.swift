import Foundation

/// One open Claude Code session, as Claude Code itself records it in ~/.claude/sessions.
public struct Session: Equatable {
    public enum Status: String { case busy, shell, idle, waiting }

    public let id: String
    public let pid: Int32
    public let name: String
    public let status: Status
    /// Set for sessions in the Claude desktop app; it is what a claude:// link needs.
    public let appSessionID: String?
    /// The last turn ended with a question for the user, though Claude Code itself reports the session as idle.
    public let asks: Bool
    /// The user has opened the session since that turn ended.
    public let opened: Bool
    /// The session the Claude app showed most recently.
    public let onScreen: Bool

    public init(id: String, pid: Int32, name: String, status: Status, appSessionID: String? = nil, asks: Bool = false, opened: Bool = false, onScreen: Bool = false) {
        self.id = id; self.pid = pid; self.name = name; self.status = status; self.appSessionID = appSessionID
        self.asks = asks; self.opened = opened; self.onScreen = onScreen
    }

    public var needsYou: Bool { status == .waiting || (status != .busy && asks) }

    public var link: URL? {
        guard let appSessionID, Self.isAppID(appSessionID) else { return nil }
        return URL(string: "claude://claude.ai/epitaxy/\(appSessionID)")
    }
    static func isAppID(_ id: String) -> Bool { id.range(of: "^local_[0-9a-f-]+$", options: .regularExpression) != nil }
}

/// The Claude app's own record of each session. It knows what Claude Code doesn't: whether a finished turn
/// ended with a question, and when the user last looked. Nothing else is kept from the file.
final class AppRecords {
    struct Record { var asks = false, turnEnded = 0.0, focused = 0.0 }

    private let folder: URL
    private var cache: [String: (file: String, changed: Date, record: Record)] = [:]

    init(folder: URL) { self.folder = folder }

    func record(for id: String) -> Record? {
        let files = FileManager.default
        guard Session.isAppID(id), let file = cache[id]?.file ?? find(id + ".json") else { return nil }
        guard let changed = (try? files.attributesOfItem(atPath: file))?[.modificationDate] as? Date else { cache[id] = nil; return nil }
        if let known = cache[id], known.changed == changed { return known.record }
        guard let data = files.contents(atPath: file),
              let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return cache[id]?.record }
        let wrapUp = d["turnWrapUp"] as? [String: Any]
        let question = wrapUp?["needsUser"] as? String ?? ""
        let r = Record(asks: !question.isEmpty || wrapUp?["asksUser"] as? Bool == true,
                       turnEnded: d["lastTurnEdgeAt"] as? Double ?? 0, focused: d["lastFocusedAt"] as? Double ?? 0)
        cache[id] = (file, changed, r)
        return r
    }

    /// Records sit two folders down: account, then organization.
    private func find(_ name: String) -> String? {
        let files = FileManager.default
        for account in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] {
            let outer = folder.appendingPathComponent(account).path
            for org in (try? files.contentsOfDirectory(atPath: outer)) ?? [] {
                let path = "\(outer)/\(org)/\(name)"
                if files.fileExists(atPath: path) { return path }
            }
        }
        return nil
    }
}

/// Reads the status files. In this folder it only ever opens "<pid>.json"; the .key files beside them are private to Claude.
public final class SessionReader {
    private enum Parsed { case session(Session, startedAt: Double), ignored, unknown }

    private let folder: URL
    private let processStart: (Int32) -> Double?
    private let appRecords: AppRecords?
    private var lastGood: [String: Parsed] = [:]
    private var badSince: [String: Date] = [:]

    /// processStart gives when a process started (seconds since 1970), or nil if it isn't running.
    public init(folder: URL, appFolder: URL? = nil, processStart: @escaping (Int32) -> Double? = SessionReader.systemProcessStart) {
        self.folder = folder; self.processStart = processStart; appRecords = appFolder.map(AppRecords.init)
    }

    /// nil means the files can't be understood, which must never look like "nothing is waiting".
    public func read(now: Date = Date()) -> [Session]? {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return nil }
        var sessions: [Session] = [], sawUnknown = false, present: Set<String> = []
        for file in names where file.hasSuffix(".json") {
            guard let pid = Int32(file.dropLast(5)), let started = processStart(pid) else { continue }
            present.insert(file)
            if let fresh = parse(file) { lastGood[file] = fresh; badSince[file] = nil }
            else {
                // Probably caught mid-write, so keep the last good copy for a moment.
                let since = badSince[file] ?? now
                badSince[file] = since
                if now.timeIntervalSince(since) > 10 { sawUnknown = true; continue }
            }
            switch lastGood[file] {
            case .session(let s, let startedAt)?:
                // A process much younger than the file has only inherited the number of a closed session.
                if started <= startedAt + 60 { sessions.append(s) }
            case .unknown?: sawUnknown = true
            case .ignored?, nil: break
            }
        }
        lastGood = lastGood.filter { present.contains($0.key) }
        badSince = badSince.filter { present.contains($0.key) }
        return sawUnknown ? nil : addAppRecords(to: sessions)
    }

    private func addAppRecords(to sessions: [Session]) -> [Session] {
        guard let appRecords else { return sessions }
        let records = sessions.map { $0.appSessionID.flatMap(appRecords.record) }
        let latest = records.compactMap { $0?.focused }.max() ?? 0
        return zip(sessions, records).map { s, r in
            guard let r else { return s }
            return Session(id: s.id, pid: s.pid, name: s.name, status: s.status, appSessionID: s.appSessionID,
                           asks: r.asks, opened: r.focused > r.turnEnded, onScreen: r.focused > 0 && r.focused == latest)
        }
    }

    private func parse(_ file: String) -> Parsed? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(file)),
              let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let pid = d["pid"] as? Int else { return nil }
        let kind = d["kind"] as? String ?? ""
        if d["spare"] as? Bool == true || kind.hasPrefix("daemon") { return .ignored }
        guard let word = d["status"] as? String else { return .ignored } // still starting up
        guard let status = Session.Status(rawValue: word), let id = d["sessionId"] as? String,
              let startedAt = d["startedAt"] as? Double else { return .unknown }
        let folderName = (d["cwd"] as? String).map { ($0 as NSString).lastPathComponent }
        let name = [d["name"] as? String, folderName].compactMap { $0 }.first { !$0.isEmpty } ?? "Claude session"
        return .session(Session(id: id, pid: Int32(pid), name: name, status: status,
                                appSessionID: d["hostSessionId"] as? String), startedAt: startedAt / 1000)
    }

    public static func systemProcessStart(_ pid: Int32) -> Double? {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let t = info.kp_proc.p_un.__p_starttime
        return Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000
    }
}
