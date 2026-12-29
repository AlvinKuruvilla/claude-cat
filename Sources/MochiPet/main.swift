import AppKit
import MochiCore
import ServiceManagement

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

if let i = CommandLine.arguments.firstIndex(of: "--pictures"), i + 1 < CommandLine.arguments.count {
    savePictures(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--icon"), i + 1 < CommandLine.arguments.count {
    saveIcon(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
    exit(0)
}

// Made-up sessions for testing live in MOCHI_SESSIONS_DIR; the app's records can sit in its "app" folder.
let home = FileManager.default.homeDirectoryForCurrentUser
let test = ProcessInfo.processInfo.environment["MOCHI_SESSIONS_DIR"].map { URL(fileURLWithPath: $0) }
let sessionsFolder = test ?? home.appendingPathComponent(".claude/sessions")
let appFolder = test?.appendingPathComponent("app") ?? home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")

// Hosts typed into "SSH Hosts…". Made-up sessions stay on their own.
let hosts = SSHHosts()
if test == nil { hosts.set(UserDefaults.standard.string(forKey: PetController.hostsKey) ?? "") }

let antigravity = test == nil ? AntigravityReader { !NSRunningApplication.runningApplications(withBundleIdentifier: AntigravityReader.appID).isEmpty } : nil

// Prints what Mochi sees right now, to compare with Claude's sidebar.
if CommandLine.arguments.contains("--list") {
    let giveUp = Date().addingTimeInterval(15)
    repeat { hosts.update(); RunLoop.current.run(until: Date().addingTimeInterval(0.1)) } while !hosts.settled() && Date() < giveUp
    let others = [hosts.sessions(), antigravity?.read()].compactMap { $0 }
    for (host, why) in hosts.trouble() { print("no answer", "\(host): \(why)") }
    hosts.stop()
    guard let sessions = SessionReader(folder: sessionsFolder, appFolder: appFolder).read(others: others.isEmpty ? nil : others.flatMap { $0 }) else { print("Can't read Claude sessions"); exit(1) }
    for s in sessions.sorted(by: { $0.name < $1.name }) { print(s.needsYou ? "NEEDS YOU" : s.status == .busy ? "working  " : "idle     ", s.name + (s.app == .antigravity ? " (Antigravity)" : s.host.map { " (\($0))" } ?? "")) }
    exit(0)
}

// Same switch as "Open at Login" in the right-click menu: --login on, --login off, or --login to check.
if let i = CommandLine.arguments.firstIndex(of: "--login") {
    let service = SMAppService.mainApp
    do {
        switch CommandLine.arguments.dropFirst(i + 1).first {
        case "on": try service.register()
        case "off": try service.unregister()
        default: break
        }
    } catch { print("Couldn't change it: \(error.localizedDescription)") }
    switch service.status {
    case .enabled: print("Open at Login is on")
    case .requiresApproval: print("Open at Login needs your approval in System Settings > General > Login Items")
    default: print("Open at Login is off")
    }
    exit(0)
}

let controller = PetController(folder: sessionsFolder, appFolder: appFolder, hosts: hosts, antigravity: antigravity)
app.delegate = controller
app.run()
