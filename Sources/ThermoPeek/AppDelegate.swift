import AppKit
import ThermoPeekCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel(settings: AppSettings(defaults: UserDefaults.standard))
    private lazy var statusItem = StatusItemController(model: model)
    private lazy var monitor = Monitor(model: model, provider: SystemSampler())
    /// On the very first launch the panel opens once by itself, to show where the app lives.
    private var introduces = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        introduces = !model.settings.hasLaunched
        model.settings.hasLaunched = true
        monitor.onUpdate = { [weak self] in self?.update() }
        model.notifier.onOpen = { [weak self] in self?.statusItem.showPanel() }
        SingleInstance.onSecondLaunch = { [weak self] in self?.statusItem.showPanel() }
        monitor.start()
    }

    private func update() {
        statusItem.update()
        if introduces, model.snapshot != nil {
            introduces = false
            statusItem.showPanel()
        }
    }

    /// Opening the app again from Finder is how people look for an icon hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem.showPanel()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if !introduces { statusItem.focusChanged() }
    }

    func applicationDidResignActive(_ notification: Notification) { statusItem.focusChanged() }
}
