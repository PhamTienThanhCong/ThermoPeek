import AppKit
import Observation
import ThermoPeekCore
import UserNotifications

/// The "CPU is very hot" notification and the state of its permission.
@MainActor @Observable
final class Notifier: NSObject {
    enum Permission { case unknown, allowed, denied, unavailable }

    var permission: Permission
    @ObservationIgnored var onOpen: (() -> Void)?

    /// A sample keeps the given permission and never talks to macOS: for pictures and tests.
    @ObservationIgnored private let isSample: Bool

    init(sample: Permission? = nil) {
        permission = sample ?? .unknown
        isSample = sample != nil
        super.init()
        // Needed at launch, so that a click on an old notification reaches us.
        center?.delegate = self
    }

    /// UNUserNotificationCenter raises an exception in a process without a bundle.
    private var center: UNUserNotificationCenter? {
        isSample || Bundle.main.bundleIdentifier == nil ? nil : .current()
    }

    /// Asks the user the first time; afterwards macOS answers with their earlier choice.
    func requestPermission() async {
        _ = try? await center?.requestAuthorization(options: [.alert, .sound])
        // The result only says "not granted", also when the user has not answered at all.
        await refresh()
    }

    /// Never prompts.
    func refresh() async {
        if isSample { return }
        guard let center else { return permission = .unavailable }
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: permission = .unknown
        case .denied: permission = .denied
        default: permission = .allowed
        }
    }

    func cpuIsHot(celsius: Double, settings: AppSettings) {
        guard let center else { return }
        let strings = settings.language.strings
        let content = UNMutableNotificationContent()
        content.title = strings.alertTitle(Display.temperature(celsius, unit: settings.unit, withUnit: true))
        content.body = strings.alertBody
        content.sound = .default
        center.add(UNNotificationRequest(identifier: "cpu-hot", content: content, trigger: nil))
    }

    func openSystemSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        let pane = "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }
}

extension Notifier: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner, .sound] }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run { onOpen?() }
    }
}
