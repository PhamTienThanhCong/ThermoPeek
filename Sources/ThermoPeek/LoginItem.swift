import Foundation
import Observation
import ServiceManagement

/// Launch at login. The switch always reflects what macOS says, not what we last asked for.
@MainActor @Observable
final class LoginItem {
    enum State { case off, on, needsApproval, unavailable }

    private(set) var state: State
    private(set) var failed = false

    /// A sample keeps the given state and never asks the system: for pictures and tests.
    @ObservationIgnored private let isSample: Bool

    init(sample: State? = nil) {
        state = sample ?? .off
        isSample = sample != nil
    }

    /// SMAppService only works from a bundled app, not from a bare binary.
    private var service: SMAppService? { Bundle.main.bundleIdentifier == nil ? nil : .mainApp }

    func refresh() {
        failed = false
        readState()
    }

    func set(_ enabled: Bool) {
        guard let service else { return }
        failed = false
        do {
            if enabled { try service.register() } else { try service.unregister() }
            readState()
        } catch {
            readState()
            // Registering throws when macOS wants the user's approval first; that has its own message.
            failed = enabled ? state == .off : state != .off
        }
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }

    private func readState() {
        if isSample { return }
        guard let service else { return state = .unavailable }
        switch service.status {
        case .enabled: state = .on
        case .requiresApproval: state = .needsApproval
        default: state = .off
        }
    }
}
