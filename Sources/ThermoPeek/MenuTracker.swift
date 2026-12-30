import AppKit

/// Knows whether one of our own menus was open at a given moment. The list of languages reaches past the
/// edges of the panel, and choosing something there is not a click outside.
@MainActor
final class MenuTracker: NSObject {
    private(set) var isOpen = false
    private var closedAt: TimeInterval = 0

    override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(opened), name: NSMenu.didBeginTrackingNotification, object: nil)
        center.addObserver(self, selector: #selector(closed), name: NSMenu.didEndTrackingNotification, object: nil)
    }

    @objc private func opened() { isOpen = true }

    @objc private func closed() {
        isOpen = false
        closedAt = ProcessInfo.processInfo.systemUptime
    }

    /// `time` is an event's timestamp. News of a click can arrive after the menu it hit has closed.
    func wasOpen(at time: TimeInterval) -> Bool { isOpen || time <= closedAt }
}
