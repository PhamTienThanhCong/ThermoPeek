import AppKit
import Testing
import ThermoPeekCore
@testable import ThermoPeek

@MainActor
@Suite struct SamplingTests {
    /// True when the Mac is asked again within a fifth of a second, twenty times the pace used here.
    private func isStillAsked(_ mac: FakeMac) async -> Bool {
        // Lets a reading that was already under way finish.
        await wait(milliseconds: 100)
        let calls = await mac.calls
        await wait(milliseconds: 200)
        return await mac.calls != calls
    }

    @Test func stopEndsTheLoop() async {
        let mac = FakeMac()
        let loop = SamplingLoop(provider: mac, interval: .milliseconds(10)) { _ in }
        loop.start()
        #expect(await eventually { await mac.calls > 2 })
        loop.stop()
        #expect(await !isStillAsked(mac))
    }

    @Test func neverRunsTwice() async {
        let mac = FakeMac()
        let loop = SamplingLoop(provider: mac, interval: .seconds(3600)) { _ in }
        for _ in 0..<5 { loop.start() }
        #expect(await eventually { await mac.calls > 0 })
        #expect(await !isStillAsked(mac))
        #expect(await mac.calls == 1)
        loop.stop()
    }

    @Test func pausesDuringSleepAndResumesAfterWake() async {
        let mac = FakeMac(), workspace = NotificationCenter()
        let monitor = Monitor(model: makeModel(), provider: mac, interval: .milliseconds(10), workspace: workspace)
        var updates = 0
        monitor.onUpdate = { updates += 1 }
        monitor.start()
        #expect(await eventually { updates > 2 })

        workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
        #expect(await !isStillAsked(mac))

        let asleep = await mac.calls
        workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
        #expect(await eventually { await mac.calls > asleep + 2 })
        workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    }
}

@MainActor
@Suite struct AlertTests {
    private final class Outbox { var alerts: [Double] = [] }

    private let outbox = Outbox()
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Not sampling: the readings come from `heat`.
    private func makeMonitor(_ model: AppModel) -> Monitor {
        let monitor = Monitor(
            model: model, provider: FakeMac(), interval: .seconds(3600), workspace: NotificationCenter(),
            sendAlert: { [outbox] in outbox.alerts.append($0) })
        monitor.start()
        return monitor
    }

    private func heat(_ monitor: Monitor, to celsius: Double = 98, seconds: ClosedRange<Int>) {
        for second in stride(from: seconds.lowerBound, through: seconds.upperBound, by: 2) {
            monitor.receive(Snapshot(date: start.addingTimeInterval(Double(second)), cpu: celsius))
        }
    }

    @Test func staysQuietUntilTurnedOn() {
        let model = makeModel(), monitor = makeMonitor(model)
        heat(monitor, seconds: 0...30)
        #expect(outbox.alerts.isEmpty)
        model.settings.alertEnabled = true
        heat(monitor, seconds: 32...62)
        #expect(outbox.alerts == [98])
    }

    @Test func turningItOffStopsIt() {
        let model = makeModel(), monitor = makeMonitor(model)
        model.settings.alertEnabled = true
        heat(monitor, seconds: 0...4)
        model.settings.alertEnabled = false
        heat(monitor, seconds: 6...60)
        #expect(outbox.alerts.isEmpty)
    }

    @Test func otherSettingsDoNotRestartTheCountdown() {
        let model = makeModel(), monitor = makeMonitor(model)
        model.settings.alertEnabled = true
        heat(monitor, seconds: 0...30)
        model.settings.unit = .fahrenheit
        heat(monitor, seconds: 32...62)
        #expect(outbox.alerts == [98])
    }

    @Test(arguments: [Notifier.Permission.unknown, .denied])
    func alertWaitsForPermission(permission: Notifier.Permission) {
        let model = makeModel(permission: permission), monitor = makeMonitor(model)
        model.settings.alertEnabled = true
        heat(monitor, seconds: 0...60)
        #expect(outbox.alerts.isEmpty)
        model.notifier.permission = .allowed
        heat(monitor, seconds: 62...92)
        #expect(outbox.alerts == [98])
    }
}
