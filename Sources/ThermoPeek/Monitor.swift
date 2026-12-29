import AppKit
import ThermoPeekCore

/// The part of the app that needs no window: sampling, sleep and wake, and the hot-CPU alert.
@MainActor
final class Monitor: NSObject {
    /// Where "Very hot" starts.
    static let alertThreshold = 95.0

    /// Called after every reading and every changed setting.
    var onUpdate: () -> Void = {}

    private let model: AppModel
    private let sendAlert: (Double) -> Void
    private var alertPolicy: AlertPolicy?
    private lazy var sampling = SamplingLoop(provider: provider, interval: interval) { [weak self] in self?.receive($0) }
    private let provider: any SnapshotProviding
    private let interval: Duration
    private let workspace: NotificationCenter

    init(
        model: AppModel, provider: any SnapshotProviding, interval: Duration = .seconds(2),
        workspace: NotificationCenter = NSWorkspace.shared.notificationCenter, sendAlert: ((Double) -> Void)? = nil
    ) {
        self.model = model
        self.provider = provider
        self.interval = interval
        self.workspace = workspace
        self.sendAlert = sendAlert ?? { model.notifier.cpuIsHot(celsius: $0, settings: model.settings) }
    }

    func start() {
        model.settings.onChange = { [weak self] in self?.settingsChanged() }
        settingsChanged()
        if model.settings.alertEnabled { Task { await model.notifier.refresh() } }
        workspace.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
        sampling.start()
    }

    func receive(_ snapshot: Snapshot) {
        model.receive(snapshot)
        alertIfNeeded(snapshot)
        onUpdate()
    }

    private func alertIfNeeded(_ snapshot: Snapshot) {
        guard var policy = alertPolicy else { return }
        if policy.shouldNotify(celsius: snapshot.cpu, at: snapshot.date), let cpu = snapshot.cpu {
            // Without permission nobody would see it. Dropping the updated policy saves the alert for later.
            guard model.notifier.permission == .allowed else {
                return _ = Task { await model.notifier.refresh() }
            }
            sendAlert(cpu)
        }
        alertPolicy = policy
    }

    private func settingsChanged() {
        if model.settings.alertEnabled != (alertPolicy != nil) {
            alertPolicy = model.settings.alertEnabled ? AlertPolicy(threshold: Self.alertThreshold) : nil
        }
        onUpdate()
    }

    @objc private func willSleep() { sampling.stop() }
    @objc private func didWake() { sampling.start() }
}
