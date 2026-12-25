import XCTest
@testable import MochiCore

final class FaceTests: XCTestCase {
    /// originals.json was read back from the final rendered sheet of faces, not from the code that builds them.
    func testFacesMatchTheOriginals() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "originals", withExtension: "json"))
        let originals = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: url))
        XCTAssertEqual(originals.count, 14) // 6 faces, 4 of which blink with 2 extra frames
        for (name, rows) in originals {
            let part = name.split(separator: ".")
            XCTAssertEqual(Face.named(String(part[0]), lid: part.count > 1 ? Face.Lid(rawValue: String(part[1])) : nil).rows(), rows, name)
        }
    }
    func testEveryFaceCanBeDrawn() {
        XCTAssertEqual(Face.names.count, 21)
        for name in Face.names { for lid in [nil, Face.Lid.half, .shut] {
            let rows = Face.named(name, lid: lid).rows()
            XCTAssertEqual(rows.count, 32); XCTAssertTrue(rows.allSatisfy { $0.count == 48 }); XCTAssertTrue(rows.contains { $0.contains("#") || $0.contains("o") }, name)
        } }
    }
}

/// design.json holds the poses of the published design sheet, written out by the sheet's own code.
final class LoopTests: XCTestCase {
    struct Design: Decodable { struct Moment: Decodable { let t: Double, face: String, n: [Double], bits: [String] }; let faces: [String: String], poses: [String: [Moment]] }

    /// Same run-length form the sheet uses for its faces.
    func paths(_ rows: [String]) -> String {
        var out: [Character: String] = [:]
        for (y, row) in rows.map(Array.init).enumerated() {
            var x = 0
            while x < 48 { var n = 1; while x + n < 48, row[x + n] == row[x] { n += 1 }; out[row[x], default: ""] += "M\(x) \(y)h\(n)v1h-\(n)z"; x += n }
        }
        return "#oby".map { out[$0] ?? "" }.joined(separator: "|")
    }
    func testLoopsMatchTheDesignSheet() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "design", withExtension: "json"))
        let design = try JSONDecoder().decode(Design.self, from: Data(contentsOf: url))
        XCTAssertEqual(Set(design.poses.keys), Set(Loop.allCases.map(\.rawValue)))
        var drawn: [Face: String] = [:], checked = 0
        for loop in Loop.allCases { for m in design.poses[loop.rawValue]! {
            let p = loop.pose(at: m.t), at = "\(loop) at \(m.t)"
            if drawn[p.face] == nil { drawn[p.face] = paths(p.face.rows()) }
            XCTAssertEqual(drawn[p.face], design.faces[m.face], "face, " + at)
            var n = [p.up, p.tilt, p.pivotX, p.pivotY, p.wide, p.tall, p.leftEar, p.rightEar, p.left.x, p.left.y, p.left.angle, p.left.scale,
                     p.right.x, p.right.y, p.right.angle, p.right.scale, p.laptop, p.pawsStay ? 1 : 0, p.book ? 1 : 0, p.beans ? 1 : 0, p.page]
            for prop in [p.mug, p.sign] { if let prop { n += [prop.x, prop.y, prop.angle] } }
            XCTAssertEqual(n.count, m.n.count, at)
            for (i, (a, b)) in zip(n, m.n).enumerated() { XCTAssertEqual(a, b, accuracy: 0.002, "number \(i), " + at) }
            XCTAssertEqual(p.bits.count, m.bits.count, at)
            for (a, b) in zip(p.bits, m.bits) {
                let f = b.split(separator: " ").map(String.init)
                XCTAssertEqual(a.name, f[0]); XCTAssertEqual(String(a.ink), f[4], at)
                for (v, s) in zip([a.x, a.y, a.cell], f[1...3]) { XCTAssertEqual(v, Double(s)!, accuracy: 0.002, a.name + ", " + at) }
            }
            checked += 1
        } }
        XCTAssertEqual(checked, 17 * 90)
    }
}

final class ReaderTests: XCTestCase {
    var folder: URL!
    var running: [Int32: Double] = [:]
    var stamp: Double = 1_000
    lazy var reader = SessionReader(folder: folder) { [unowned self] in self.running[$0] }

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    func put(_ pid: Int32, _ fields: [String: Any], alive: Bool = true) throws {
        var d: [String: Any] = ["pid": Int(pid), "sessionId": "s\(pid)", "startedAt": 1_000_000, "name": "S\(pid)", "kind": "interactive"]
        d.merge(fields) { $1 }
        try JSONSerialization.data(withJSONObject: d).write(to: folder.appendingPathComponent("\(pid).json"))
        running[pid] = alive ? 999 : nil
    }

    func testReadsWaitingSessionAndItsLink() throws {
        try put(1, ["status": "waiting", "waitingFor": "input needed", "hostSessionId": "local_ab-12"])
        let s = try XCTUnwrap(reader.read()?.first)
        XCTAssertEqual(s.status, .waiting)
        XCTAssertEqual(s.link?.absoluteString, "claude://claude.ai/epitaxy/local_ab-12")
    }
    func testOddAppIDGivesNoLink() throws {
        try put(1, ["status": "idle", "hostSessionId": "local_1/../../evil?x=1"])
        XCTAssertNil(try XCTUnwrap(reader.read()?.first).link)
    }
    func testClosedSessionsAndReusedNumbersAreIgnored() throws {
        try put(1, ["status": "waiting"], alive: false)
        try put(2, ["status": "waiting"]); running[2] = 5000
        XCTAssertEqual(reader.read(), [])
    }
    func testKeyFilesAreNeverSessions() throws {
        try Data("secret".utf8).write(to: folder.appendingPathComponent("7.abc.key")); running[7] = 999
        XCTAssertEqual(reader.read(), [])
    }
    func testHalfWrittenFileKeepsLastCopyThenGivesUp() throws {
        try put(1, ["status": "waiting"])
        let t = Date()
        XCTAssertEqual(reader.read(now: t)?.count, 1)
        try Data("{\"pid\":".utf8).write(to: folder.appendingPathComponent("1.json"))
        XCTAssertEqual(reader.read(now: t + 1)?.first?.status, .waiting)
        XCTAssertNil(reader.read(now: t + 20))
        try put(1, ["status": "idle"])
        XCTAssertEqual(reader.read(now: t + 21)?.first?.status, .idle)
    }
    func testUnknownStatusOrMissingFolderIsNotSilent() throws {
        try put(1, ["status": "needs_human"])
        XCTAssertNil(reader.read())
        XCTAssertNil(SessionReader(folder: folder.appendingPathComponent("nope")).read())
    }
    func testSparesAndStartingSessionsAreSkipped() throws {
        try put(1, ["status": "idle", "spare": true]); try put(2, [:]); try put(3, ["status": "idle", "kind": "daemon-worker"])
        XCTAssertEqual(reader.read(), [])
    }
    // The app's own record of a session, two folders down, as the Claude app keeps it.
    func putRecord(_ id: String, wrapUp: [String: Any]?, turnEnded: Double = 100, focused: Double = 50) throws {
        let dir = folder.appendingPathComponent("app/account/org")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var d: [String: Any] = ["title": "x", "lastTurnEdgeAt": turnEnded, "lastFocusedAt": focused]
        d["turnWrapUp"] = wrapUp
        let file = dir.appendingPathComponent(id + ".json")
        try JSONSerialization.data(withJSONObject: d).write(to: file)
        stamp += 1 // two writes in one test must not share a modification time
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: stamp)], ofItemAtPath: file.path)
    }
    func appReader() -> SessionReader {
        SessionReader(folder: folder, appFolder: folder.appendingPathComponent("app")) { [unowned self] in self.running[$0] }
    }
    func testQuestionAtTheEndOfATurnNeedsYou() throws {
        let reader = appReader()
        try put(1, ["status": "idle", "hostSessionId": "local_aa"])
        XCTAssertEqual(reader.read()?.first?.needsYou, false, "no record yet")
        try putRecord("local_aa", wrapUp: ["description": "d", "needsUser": "Pick one?", "asksUser": true])
        XCTAssertEqual(reader.read()?.first?.needsYou, true)
        try put(1, ["status": "busy", "hostSessionId": "local_aa"])
        XCTAssertEqual(reader.read()?.first?.needsYou, false, "answered, so it is working again")
        try put(1, ["status": "idle", "hostSessionId": "local_aa"])
        try putRecord("local_aa", wrapUp: ["description": "d"])
        XCTAssertEqual(reader.read()?.first?.needsYou, false, "finished with nothing to ask")
    }
    func testKnowsWhetherTheQuestionWasLookedAt() throws {
        let reader = appReader()
        try put(1, ["status": "idle", "hostSessionId": "local_aa"]); try put(2, ["status": "idle", "hostSessionId": "local_bb"])
        try putRecord("local_aa", wrapUp: ["needsUser": "?"], turnEnded: 100, focused: 200)
        try putRecord("local_bb", wrapUp: ["needsUser": "?"], turnEnded: 400, focused: 300)
        let s = try XCTUnwrap(reader.read()).sorted { $0.pid < $1.pid }
        XCTAssertEqual(s.map(\.opened), [true, false])
        XCTAssertEqual(s.map(\.onScreen), [false, true])
    }
    func testRealProcessStart() {
        let mine = SessionReader.systemProcessStart(getpid())
        XCTAssertNotNil(mine); XCTAssertLessThan(abs(Date().timeIntervalSince1970 - (mine ?? 0)), 3600)
        XCTAssertNil(SessionReader.systemProcessStart(99_999_999))
    }
}

final class MoodTests: XCTestCase {
    let t = Date(timeIntervalSince1970: 1_000)
    func s(_ id: String, _ status: Session.Status) -> Session { Session(id: id, pid: 1, name: id, status: status) }

    func testNothingRunningSleepsAndUnreadableConfuses() {
        let m = MoodTracker()
        XCTAssertEqual(m.update([s("a", .idle)], now: t), .sleeping)
        XCTAssertEqual(m.update(nil, now: t), .confused)
        XCTAssertEqual(m.update([s("a", .busy)], now: t), .working)
    }
    func testLongestWaitComesFirstAndBeatsEverything() {
        let m = MoodTracker()
        m.update([s("b", .waiting), s("a", .busy)], now: t)
        XCTAssertEqual(m.update([s("a", .waiting), s("b", .waiting), s("c", .busy)], now: t + 1), .needsYou(s("b", .waiting), more: 1))
        XCTAssertEqual(m.update([s("a", .waiting), s("b", .busy)], now: t + 2), .needsYou(s("a", .waiting), more: 0))
        XCTAssertEqual(m.update([s("b", .busy)], now: t + 3), .working, "closed mid-wait")
    }
    func asks(_ id: String, opened: Bool = false, onScreen: Bool = false) -> Session {
        Session(id: id, pid: 1, name: id, status: .idle, asks: true, opened: opened, onScreen: onScreen)
    }
    func testQuestionStaysOpenUntilLookedAtThenWaitsQuietly() {
        let m = MoodTracker()
        m.update([s("a", .busy)], now: t)
        XCTAssertEqual(m.update([asks("a")], now: t + 1), .needsYou(asks("a"), more: 0))
        XCTAssertEqual(m.update([asks("a")], now: t + 9_999), .needsYou(asks("a"), more: 0), "not looked at yet")
        XCTAssertTrue(m.finished.isEmpty, "a question is not 'done'")
        m.seen("a")
        XCTAssertEqual(m.update([asks("a"), s("b", .busy)], now: t + 10_000), .stillWaiting)
        XCTAssertEqual(m.waiting.map(\.id), ["a"], "still in the list")
        XCTAssertEqual(m.update([s("a", .busy)], now: t + 10_001), .working)
        XCTAssertEqual(m.update([asks("a")], now: t + 10_002), .needsYou(asks("a"), more: 0), "a new question drops down again")
    }
    func testQuestionAlreadyOnScreenDoesNotDropDown() {
        XCTAssertEqual(MoodTracker().update([asks("a", opened: true)], now: t), .stillWaiting)
        XCTAssertEqual(MoodTracker().update([asks("a", onScreen: true)], now: t, quietDone: true), .stillWaiting)
        XCTAssertEqual(MoodTracker().update([asks("a", onScreen: true)], now: t), .needsYou(asks("a", onScreen: true), more: 0), "Claude is not in front")
    }
    func testPermissionStaysOpenEvenWhenLookedAt() {
        let m = MoodTracker()
        m.update([s("a", .waiting)], now: t); m.seen("a")
        XCTAssertEqual(m.update([s("a", .waiting)], now: t + 1), .needsYou(s("a", .waiting), more: 0))
    }
    func testDoneIsAnnouncedOnceThenStaysInTheList() {
        let m = MoodTracker()
        m.update([s("a", .busy)], now: t)
        XCTAssertEqual(m.update([s("a", .idle)], now: t + 1), .sleeping)
        XCTAssertEqual(m.update([s("a", .idle)], now: t + 3), .done(s("a", .idle)))
        XCTAssertEqual(m.update([s("a", .idle)], now: t + 12), .sleeping)
        XCTAssertEqual(m.finished.map(\.id), ["a"])
        m.seen("a")
        m.update([s("a", .idle)], now: t + 13)
        XCTAssertTrue(m.finished.isEmpty)
    }
    func testShortPauseIsNotDone() {
        let m = MoodTracker()
        m.update([s("a", .busy)], now: t); m.update([s("a", .idle)], now: t + 1); m.update([s("a", .busy)], now: t + 2)
        XCTAssertEqual(m.update([s("a", .busy)], now: t + 5), .working)
    }
    func testQuietDoneOnlyGoesInTheList() {
        let m = MoodTracker()
        m.update([s("a", .busy)], now: t); m.update([s("a", .shell)], now: t + 1)
        XCTAssertEqual(m.update([s("a", .shell)], now: t + 4, quietDone: true), .sleeping)
        XCTAssertEqual(m.finished.count, 1)
    }
    func testAlreadyIdleAtLaunchIsNotNews() {
        let m = MoodTracker()
        XCTAssertEqual(m.update([s("a", .idle)], now: t), .sleeping)
        XCTAssertEqual(m.update([s("a", .idle)], now: t + 9), .sleeping)
        XCTAssertTrue(m.finished.isEmpty)
    }
}

final class DirectorTests: XCTestCase {
    let t = Date(timeIntervalSince1970: 1_000_000)
    func s(_ id: String) -> Session { Session(id: id, pid: 1, name: id, status: .busy) }

    func testWorkingTypesBetweenActivitiesWithoutRepeats() {
        var d = Director(), played: [Loop] = [], starts: [Double] = []
        for i in 0..<6_000 { if d.update(.working, now: t + Double(i) * 0.1) { played.append(d.loop); starts.append(Double(i) * 0.1) } }
        XCTAssertGreaterThan(played.count, 60)
        for (i, l) in played.enumerated() { XCTAssertEqual(l == .type, i % 2 == 0, "\(i)") }
        let activities = played.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
        for i in stride(from: 0, to: activities.count - 5, by: 5) { XCTAssertEqual(Set(activities[i..<i + 5]).count, 5) }
        for (a, b) in zip(starts, starts.dropFirst()) { XCTAssertTrue((4.9...12.2).contains(b - a), "\(b - a)") }
    }
    func testNeedsYouCutsInAndEscalates() {
        var d = Director()
        d.update(.working, now: t)
        XCTAssertTrue(d.update(.needsYou(s("a"), more: 0), touch: .hovering, now: t + 1)); XCTAssertEqual(d.loop, .wave)
        XCTAssertFalse(d.update(.needsYou(s("a"), more: 2), touch: .petted, now: t + 60)); XCTAssertEqual(d.loop, .wave)
        XCTAssertTrue(d.update(.needsYou(s("a"), more: 0), now: t + 61.1)); XCTAssertEqual(d.loop, .tap)
        XCTAssertFalse(d.update(.needsYou(s("a"), more: 0), now: t + 9_999)); XCTAssertEqual(d.loop, .tap)
        d.update(.needsYou(s("b"), more: 0), now: t + 10_000); XCTAssertEqual(d.loop, .wave, "someone new is asking")
        d.update(.stillWaiting, now: t + 10_001); XCTAssertEqual(d.loop, .wait)
    }
    func testIdleNodsOffThenSleepsForGood() {
        var d = Director()
        d.update(.sleeping, now: t); XCTAssertEqual(d.loop, .yawn)
        d.update(.sleeping, now: t + 6); XCTAssertEqual(d.loop, .sleep)
        XCTAssertFalse(d.update(.sleeping, now: t + 90_000))
    }
    func testTouch() {
        var d = Director()
        d.update(.sleeping, touch: .hovering, now: t); XCTAssertEqual(d.loop, .hover)
        d.update(.stillWaiting, touch: .hovering, now: t); XCTAssertEqual(d.loop, .wait)
        d.update(.stillWaiting, touch: .petted, now: t); XCTAssertEqual(d.loop, .pet)
        d.update(.needsYou(s("a"), more: 0), touch: .dragging, now: t); XCTAssertEqual(d.loop, .drag)
        d.update(.confused, touch: .petted, now: t); XCTAssertEqual(d.loop, .confused)
    }
    func testDoneShutsTheLaptopOnlyOnce() {
        var d = Director(pick: { $0 - 1 })
        d.update(.done(s("a")), now: t); XCTAssertEqual(d.loop, .shades)
        for i in 12..<200 { XCTAssertEqual(d.pose(now: t + Double(i) * 0.1).laptop, 0.2, "\(i)") }
    }
}
