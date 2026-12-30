import AppKit
import Testing
@testable import ThermoPeek

@MainActor
@Suite struct MenuTrackerTests {
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    @Test func clicksInAMenuAreRecognised() {
        let menus = MenuTracker(), center = NotificationCenter.default
        #expect(!menus.wasOpen(at: now))

        center.post(name: NSMenu.didBeginTrackingNotification, object: NSMenu())
        let click = now
        #expect(menus.wasOpen(at: click))

        center.post(name: NSMenu.didEndTrackingNotification, object: NSMenu())
        #expect(menus.wasOpen(at: click), "the news of the click may come late")
        #expect(!menus.isOpen)
        #expect(!menus.wasOpen(at: now + 0.001), "the next click counts again")
    }
}
