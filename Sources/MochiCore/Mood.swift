import Foundation

public enum Mood: Equatable {
    case needsYou(Session, more: Int)
    /// You've seen every open question but not answered yet.
    case stillWaiting
    case done(Session)
    case working
    case sleeping
    case confused
}

/// Follows sessions over time and decides what Mochi should show.
public final class MoodTracker {
    public static let doneShowsFor: TimeInterval = 8
    /// A session can go quiet for a moment between steps, so "done" has to hold this long.
    static let settleTime: TimeInterval = 2
    static let keepFinishedFor: TimeInterval = 600

    public private(set) var waiting: [Session] = []
    public private(set) var working: [Session] = []
    public private(set) var finished: [Session] = []
    public private(set) var mood: Mood = .sleeping
    /// Sessions that began waiting in the latest update and haven't been looked at. Each wait is listed once.
    public private(set) var newlyWaiting: [Session] = []
    /// Every session still waiting for a first look, including those on an SSH host that isn't answering.
    public var unseen: Set<String> { Set(waitingSince.keys).subtracting(looked) }

    private var announced: Set<String> = []
    private var last: [String: Session.Status] = [:]
    private var waitingSince: [String: Date] = [:]
    private var looked: Set<String> = []
    private var wentQuiet: [String: Date] = [:]
    private var finishedAt: [String: Date] = [:]
    private var announceUntil: [String: Date] = [:]

    public init() {}

    /// inFront: the app the user is looking at. Its finished sessions aren't announced, and the one on screen counts as seen.
    /// outOfReach: sessions on an SSH host that isn't answering. They aren't shown, but what they were doing is remembered.
    @discardableResult
    public func update(_ sessions: [Session]?, outOfReach: Set<String> = [], now: Date = Date(), inFront: Session.App? = nil) -> Mood {
        guard let sessions else { mood = .confused; newlyWaiting = []; return mood }
        let open = Set(sessions.map(\.id)).union(outOfReach)
        for s in sessions {
            if s.needsYou {
                if waitingSince[s.id] == nil { waitingSince[s.id] = now }
                forget(s.id)
                // A permission request blocks Claude, so it stays open. A question can rest once it has been seen.
                if s.status == .waiting { looked.remove(s.id) }
                else if s.opened || (s.app == inFront && s.onScreen) { looked.insert(s.id) }
            } else {
                waitingSince[s.id] = nil
                looked.remove(s.id)
                if s.status == .busy { forget(s.id) }
                else if last[s.id] == .busy { wentQuiet[s.id] = now }
                if let quiet = wentQuiet[s.id], now.timeIntervalSince(quiet) >= Self.settleTime {
                    wentQuiet[s.id] = nil
                    finishedAt[s.id] = now
                    if s.app != inFront { announceUntil[s.id] = now.addingTimeInterval(Self.doneShowsFor) }
                }
            }
            last[s.id] = s.status
        }
        last = last.filter { open.contains($0.key) }
        waitingSince = waitingSince.filter { open.contains($0.key) }
        looked.formIntersection(open)
        wentQuiet = wentQuiet.filter { open.contains($0.key) }
        finishedAt = finishedAt.filter { open.contains($0.key) && now.timeIntervalSince($0.value) < Self.keepFinishedFor }
        announceUntil = announceUntil.filter { open.contains($0.key) && $0.value > now }

        let byID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        waiting = waitingSince.sorted { ($0.value, $0.key) < ($1.value, $1.key) }.compactMap { byID[$0.key] }
        working = sessions.filter { $0.status == .busy }.sorted { $0.name < $1.name }
        finished = finishedAt.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.compactMap { byID[$0.key] }

        // Compared with waitingSince, not waiting: a session on a host that drops out leaves waiting, and would be announced again when the host is back.
        announced.formIntersection(waitingSince.keys)
        newlyWaiting = waiting.filter { !looked.contains($0.id) && !announced.contains($0.id) }
        announced.formUnion(newlyWaiting.map(\.id))

        if let first = waiting.first(where: { !looked.contains($0.id) }) { mood = .needsYou(first, more: waiting.count - 1) }
        else if let s = finished.first(where: { announceUntil[$0.id] != nil }) { mood = .done(s) }
        else if !waiting.isEmpty { mood = .stillWaiting }
        else { mood = working.isEmpty ? .sleeping : .working }
        return mood
    }

    /// The user opened this session, so it no longer counts as news.
    public func seen(_ id: String) { forget(id); if waitingSince[id] != nil { looked.insert(id) } }

    private func forget(_ id: String) { wentQuiet[id] = nil; finishedAt[id] = nil; announceUntil[id] = nil }
}
