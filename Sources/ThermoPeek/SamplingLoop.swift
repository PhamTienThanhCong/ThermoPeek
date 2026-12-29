import Foundation
import ThermoPeekCore

/// Takes a snapshot at a steady pace away from the main thread and hands it to the main actor.
@MainActor
final class SamplingLoop {
    private let provider: any SnapshotProviding
    private let interval: Duration
    private let deliver: @MainActor (Snapshot) -> Void
    private var task: Task<Void, Never>?

    init(provider: any SnapshotProviding, interval: Duration = .seconds(2), deliver: @escaping @MainActor (Snapshot) -> Void) {
        self.provider = provider
        self.interval = interval
        self.deliver = deliver
    }

    /// Does nothing when already running.
    func start() {
        guard task == nil else { return }
        task = Task.detached(priority: .utility) { [provider, interval, deliver] in
            while !Task.isCancelled {
                let snapshot = await provider.snapshot()
                if Task.isCancelled { return }
                await deliver(snapshot)
                // The tolerance lets macOS group wake-ups, which saves battery.
                try? await Task.sleep(for: interval, tolerance: interval / 10)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
