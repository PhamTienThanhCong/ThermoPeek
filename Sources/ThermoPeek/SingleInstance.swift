import Foundation

/// Keeps one copy running. A named message port is atomic, needs no lock file, works for a bare binary
/// too, and lets a second launch ask the first one to open its panel instead of silently doing nothing.
@MainActor
enum SingleInstance {
    static var onSecondLaunch: (() -> Void)?

    private static let name = "io.github.thermopeek.instance" as CFString
    private static var port: CFMessagePort?

    /// False when another copy is already running (and has now been asked to show itself).
    static func claim() -> Bool {
        if let running = CFMessagePortCreateRemote(nil, name) {
            CFMessagePortSendRequest(running, 0, nil, 1, 0, nil, nil)
            return false
        }
        port = CFMessagePortCreateLocal(nil, name, { _, _, _, _ in
            MainActor.assumeIsolated { SingleInstance.onSecondLaunch?() }
            return nil
        }, nil, nil)
        // Lost a race against another copy, or macOS refused the name: only the first is a reason to stop.
        guard let port else { return CFMessagePortCreateRemote(nil, name) == nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMessagePortCreateRunLoopSource(nil, port, 0), .commonModes)
        return true
    }
}
