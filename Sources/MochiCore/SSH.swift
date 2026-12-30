import Foundation

/// What the script on an SSH host sends back: every status file of a running session, over and over.
struct RemoteFeed {
    /// tooMuch: this can't be status files, so stop listening.
    enum Update: Equatable { case sessions([Session]), noFolder, unreadable, tooMuch }

    /// Runs on the host in plain sh, reading only. Like the reader on this Mac, it opens "<pid>.json" and nothing else.
    /// awk names, for each session, the nearest process above it that is a session too.
    /// It stops by itself: once the connection is gone, printing fails.
    static let script = """
    while :; do
      echo 'claude-cat begin' || exit
      if cd "$HOME/.claude/sessions" 2>/dev/null; then
        s=
        for f in *.json; do
          p=${f%.json}
          case $p in ''|*[!0-9]*) continue;; esac
          kill -0 "$p" 2>/dev/null || continue
          s="$s $p"
          t=$(ps -o etime= -p "$p" 2>/dev/null | tr -d ' ')
          printf '%s %s ' "$p" "${t:--}" || exit
          tr -d '\\r\\n' <"$f"
          echo
        done
        ps -Ao pid=,ppid= 2>/dev/null | awk -v s="$s" '
          BEGIN { n = split(s, a, " "); for (i = 1; i <= n; i++) w[a[i]] = 1 }
          { up[$1] = $2 }
          END {
            printf "claude-cat parents"
            for (i = 1; i <= n; i++) { p = up[a[i]]; for (k = 0; k < 40 && p > 1; k++) { if (p in w) { printf " %s:%s", a[i], p; break } p = up[p] } }
            print ""
          }' 2>/dev/null
        echo "claude-cat end $(date +%s)" || exit
      else
        echo 'claude-cat no-folder' || exit
      fi
      sleep 2
    done

    """

    private var files: StatusFiles
    private var rest = Data()
    private var batch: [(pid: String, age: Double?, data: Data)]? // nil until the first begin, so a chatty login script is skipped

    private var parents: [String: Int32] = [:]

    init(host: String) { files = StatusFiles(host: host) }

    /// A new connection starts from a clean line.
    mutating func restart() { rest = Data(); batch = nil }

    /// Takes whatever has arrived and gives the newest complete look at the host, if there is one.
    mutating func add(_ data: Data, now: Date) -> Update? {
        rest.append(data)
        var latest: Update?
        while let end = rest.firstIndex(of: 10) {
            if let update = line(rest[rest.startIndex..<end], now: now) { latest = update }
            rest = Data(rest[(end + 1)...])
        }
        return rest.count > 1_000_000 || (batch?.count ?? 0) > 1_000 ? .tooMuch : latest
    }

    private mutating func line(_ line: Data, now: Date) -> Update? {
        if line.starts(with: Data("claude-cat ".utf8)) {
            let word = String(decoding: line, as: UTF8.self).split(separator: " ")
            if word.count > 1, word[1] == "parents" {
                for pair in word.dropFirst(2).map({ $0.split(separator: ":") }) where pair.count == 2 { parents[String(pair[0])] = Int32(pair[1]) }
                return nil
            }
            defer { batch = word.dropFirst().first == "begin" ? [] : nil; parents = [:] }
            if word.count == 2, word[1] == "no-folder" { return .noFolder }
            guard word.count == 3, word[1] == "end", let clock = Double(word[2]), let batch else { return nil }
            // Ages are turned into times by the host's own clock, the one its files were written by.
            let found = files.read(batch.map { .init(name: $0.pid, processStarted: $0.age.map { clock - $0 } ?? 0, data: $0.data, parent: parents[$0.pid]) }, now: now)
            return found.map { .sessions($0) } ?? .unreadable
        }
        let part = line.split(separator: 32, maxSplits: 2, omittingEmptySubsequences: false)
        if part.count == 3 { batch?.append((String(decoding: part[0], as: UTF8.self), Self.seconds(String(decoding: part[1], as: UTF8.self)), Data(part[2]))) }
        return nil
    }

    /// Reads how long a process has run, as ps writes it: [[days-]hours:]minutes:seconds.
    static func seconds(_ etime: String) -> Double? {
        let halves = etime.split(separator: "-", omittingEmptySubsequences: false)
        guard halves.count <= 2, let clock = halves.last, let days = halves.count == 2 ? Double(halves[0]) : 0 else { return nil }
        let parts = clock.split(separator: ":", omittingEmptySubsequences: false).map { Double($0) }
        guard (2...3).contains(parts.count), !parts.contains(nil) else { return nil }
        return days * 86_400 + parts.compactMap { $0 }.reduce(0) { $0 * 60 + $1 }
    }
}

/// One SSH host, watched over a single quiet connection that is reopened when it drops.
final class SSHHost {
    /// A dropped connection is hidden for this long, since most come straight back.
    static let grace: TimeInterval = 30

    let name: String
    private let ssh: URL
    private var feed: RemoteFeed
    private var process: Process?
    private var output = Inbox(), errors = Inbox()
    private var exited = false
    private var wait: TimeInterval = 5, retryAt = Date.distantPast
    private var known: [Session] = [], lastAnswer: Date?, note: String?, problem: String?

    init(name: String, ssh: URL) { self.name = name; self.ssh = ssh; feed = RemoteFeed(host: name) }
    deinit { stop() }

    /// Never asks anything: a host that wants a password or a new key accepted just fails, and says so in the menu.
    static func arguments(for name: String) -> [String] {
        let options = ["BatchMode=yes", "ConnectTimeout=10", "ServerAliveInterval=15", "ServerAliveCountMax=2", "ControlMaster=no",
                       "ClearAllForwardings=yes", "PermitLocalCommand=no", "RemoteCommand=none"]
        return ["-T", "-a", "-x"] + options.flatMap { ["-o", $0] } + [name, "sh"]
    }

    func update(now: Date) {
        guard let process else { if now >= retryAt { start(now) }; return }
        switch feed.add(output.take(), now: now) {
        case .sessions(let s)?: known = s; lastAnswer = now; note = nil; problem = nil; wait = 5
        case .noFolder?: known = []; lastAnswer = now; note = "Claude Code hasn't been used there"; problem = nil; wait = 5
        case .unreadable?: problem = "can't read its sessions"
        case .tooMuch?: fail("sent something unexpected", now); return
        case nil: break
        }
        // The end of its output is the surer sign: isRunning has been seen to stay true with several hosts.
        guard output.ended || !process.isRunning else { return }
        // One more round, so the reason ssh gave has arrived.
        guard exited else { exited = true; return }
        let said = String(decoding: errors.take(), as: UTF8.self).split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        fail(said.last { !$0.isEmpty } ?? "the connection closed", now)
    }

    /// Starts over now if the host has gone quiet, such as after the Mac wakes up.
    func retry(now: Date) {
        if let lastAnswer, now.timeIntervalSince(lastAnswer) < 10 { return }
        stop(); wait = 5; retryAt = .distantPast
    }

    func stop() {
        output.close(); errors.close()
        if let process, process.isRunning { process.terminate() }
        process = nil
    }

    func answering(_ now: Date) -> Bool { lastAnswer.map { now.timeIntervalSince($0) < Self.grace } ?? false }
    func sessions(_ now: Date) -> [Session] { answering(now) ? known : [] }
    func outOfReach(_ now: Date) -> [String] { answering(now) ? [] : known.map(\.id) }
    /// Why its sessions aren't showing, or nil if they are or it is still connecting for the first time.
    func trouble(_ now: Date) -> String? { answering(now) ? note : problem ?? (lastAnswer == nil ? nil : "not answering") }

    private func start(_ now: Date) {
        let p = Process(), input = Pipe()
        p.executableURL = ssh
        p.arguments = Self.arguments(for: name)
        // Written before ssh starts: it fits in the pipe, and writing to an ssh that has already quit would end this app too.
        input.fileHandleForWriting.write(Data(RemoteFeed.script.utf8))
        input.fileHandleForWriting.closeFile()
        output = Inbox(); errors = Inbox(); exited = false; feed.restart()
        p.standardInput = input; p.standardOutput = output.pipe; p.standardError = errors.pipe
        do { try p.run(); process = p } catch { fail(error.localizedDescription, now) }
    }

    private func fail(_ why: String, _ now: Date) {
        stop()
        problem = why
        retryAt = now.addingTimeInterval(wait)
        wait = min(wait * 2, 300)
    }

    /// Holds what a pipe delivers until the next update.
    private final class Inbox {
        let pipe = Pipe()
        private let lock = NSLock()
        private var data = Data(), over = false

        init() {
            pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let new = handle.availableData
                if new.isEmpty { handle.readabilityHandler = nil }
                guard let self else { return }
                self.lock.lock(); defer { self.lock.unlock() }
                if new.isEmpty { self.over = true }
                else if self.data.count < 4_000_000 { self.data.append(new) }
            }
        }
        func take() -> Data { lock.lock(); defer { lock.unlock() }; defer { data = Data() }; return data }
        var ended: Bool { lock.lock(); defer { lock.unlock() }; return over }
        func close() { pipe.fileHandleForReading.readabilityHandler = nil }
    }
}

/// All the SSH hosts the user listed.
public final class SSHHosts {
    private let ssh: URL
    private var hosts: [SSHHost] = []

    public init(ssh: URL = URL(fileURLWithPath: "/usr/bin/ssh")) { self.ssh = ssh }

    public var names: [String] { hosts.map(\.name) }

    /// Hosts as typed, split by commas or spaces. Nothing that ssh could take for an option gets through.
    public func set(_ typed: String) {
        var seen: Set<String> = []
        let wanted = typed.split { $0 == "," || $0.isWhitespace }.map(String.init).filter { !$0.hasPrefix("-") && seen.insert($0).inserted }
        let kept = Dictionary(uniqueKeysWithValues: hosts.map { ($0.name, $0) })
        for host in hosts where !seen.contains(host.name) { host.stop() }
        hosts = wanted.map { kept[$0] ?? SSHHost(name: $0, ssh: ssh) }
    }

    /// Call this about once a second. It never waits for the network.
    public func update(now: Date = Date()) { hosts.forEach { $0.update(now: now) } }
    public func retry(now: Date = Date()) { hosts.forEach { $0.retry(now: now) } }
    public func stop() { hosts.forEach { $0.stop() } }

    /// nil if there are no hosts.
    public func sessions(now: Date = Date()) -> [Session]? { hosts.isEmpty ? nil : hosts.flatMap { $0.sessions(now) } }
    public func outOfReach(now: Date = Date()) -> Set<String> { Set(hosts.flatMap { $0.outOfReach(now) }) }
    public func trouble(now: Date = Date()) -> [(host: String, why: String)] { hosts.compactMap { h in h.trouble(now).map { (h.name, $0) } } }
    /// Every host has either answered or failed.
    public func settled(now: Date = Date()) -> Bool { hosts.allSatisfy { $0.answering(now) || $0.trouble(now) != nil } }

    /// "me@devbox" and "ssh://me@devbox:22" are both devbox.
    public static func shortName(_ host: String) -> String {
        var s = Substring(host)
        if s.hasPrefix("ssh://") {
            s = s.dropFirst(6)
            if let colon = s.lastIndex(of: ":"), s[colon...].dropFirst().allSatisfy(\.isNumber) { s = s[..<colon] }
        }
        return s.split(separator: "@").last.map(String.init) ?? host
    }

    /// The ssh and mosh programs connected to a host, newest number first, from the output of "ps -xo pid=,command=".
    public static func connections(to host: String, in ps: String) -> [Int32] {
        let wanted = shortName(host).lowercased()
        return ps.split(whereSeparator: \.isNewline).compactMap { line -> Int32? in
            let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard words.count > 2, let pid = Int32(words[0]), ["ssh", "mosh-client"].contains((words[1] as NSString).lastPathComponent),
                  words.dropFirst(2).contains(where: { shortName($0).lowercased() == wanted }) else { return nil }
            return pid
        }.sorted(by: >)
    }
}
