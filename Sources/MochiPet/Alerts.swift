import AppKit
import MochiCore
import UserNotifications

/// Notifications for sessions that start waiting, each with the cat's picture and an optional tap on the glass.
final class Alerts: NSObject, UNUserNotificationCenterDelegate {
    /// Called on the main thread with the ID of the session whose notification was clicked.
    var onOpen: ((String) -> Void)?
    /// The user declined notifications when asked, or turned claude-cat off in System Settings > Notifications.
    private(set) var denied = false
    private var shown: Set<String> = []
    /// nil when run as a bare program, as with `swift run`: `UNUserNotificationCenter.current()` raises an exception in a program that has no app bundle.
    private let center = Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()

    func start() {
        guard center != nil else { return }
        installSound()
        center?.delegate = self
        // Left over from the last run. Sessions still waiting are announced again.
        center?.removeAllDeliveredNotifications()
        center?.requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in self?.checkPermission() }
    }

    private static let soundName = "claude-cat-tap.wav"
    /// Copies the tap to ~/Library/Sounds. macOS is documented to find a notification's sound inside the app, but macOS 27.2 plays
    /// the default sound instead (https://developer.apple.com/forums/thread/839906). It does find sounds in this folder.
    /// If the first copy fails, notifications come with the default sound. If a later one fails, they keep the old tap.
    private func installSound() {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Sounds"), copy = folder.appendingPathComponent(Self.soundName)
        guard let source = Bundle.main.url(forResource: "tap", withExtension: "wav"), let tap = try? Data(contentsOf: source), (try? Data(contentsOf: copy)) != tap else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? tap.write(to: copy, options: .atomic)
    }

    func checkPermission() {
        center?.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.denied = settings.authorizationStatus == .denied }
        }
    }

    func show(_ session: Session, detail: String, sound: Bool) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = session.name; content.body = detail
        // The notification's own sound, so a Focus silences it along with the banner.
        if sound { content.sound = UNNotificationSound(named: UNNotificationSoundName(Self.soundName)) }
        // macOS moves the file into its own store, so each notification needs a new one.
        let picture = FileManager.default.temporaryDirectory.appendingPathComponent("claude-cat-\(UUID().uuidString).png")
        saveAlertPicture(to: picture)
        if let cat = try? UNNotificationAttachment(identifier: "cat", url: picture) { content.attachments = [cat] }
        shown.insert(session.id)
        center.add(UNNotificationRequest(identifier: session.id, content: content, trigger: nil))
    }

    /// Takes away the notifications of sessions that have been opened or answered.
    func keep(only unseen: Set<String>) {
        let old = shown.subtracting(unseen)
        guard !old.isEmpty else { return }
        shown.subtract(old)
        center?.removeDeliveredNotifications(withIdentifiers: Array(old))
    }

    /// Without this, macOS hides an app's notifications while that app is active.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let id = response.notification.request.identifier
        DispatchQueue.main.async { [weak self] in self?.onOpen?(id); done() }
    }
}
