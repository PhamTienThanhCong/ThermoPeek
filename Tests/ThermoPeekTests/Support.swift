import Foundation
import ThermoPeekCore
@testable import ThermoPeek

/// Stands in for UserDefaults. Values go through a property list, so numbers and booleans come back the
/// way the real one returns them.
final class MemoryStore: SettingsStore {
    private var values: [String: Any] = [:]

    init(_ values: [String: Any] = [:]) {
        for (key, value) in values { set(value, forKey: key) }
    }

    func object(forKey key: String) -> Any? { values[key] }

    func set(_ value: Any?, forKey key: String) {
        values[key] = value.flatMap {
            let data = try? PropertyListSerialization.data(fromPropertyList: [$0], format: .binary, options: 0)
            return data.flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [Any] }?.first
        }
    }
}

/// A Mac that always answers the same and counts how often it was asked.
actor FakeMac: SnapshotProviding {
    private(set) var calls = 0
    func snapshot() async -> Snapshot {
        calls += 1
        return Snapshot(cpu: 50)
    }
}

/// Never talks to macOS and never saves anything.
@MainActor
func makeModel(pins: Set<Metric> = [.cpu], permission: Notifier.Permission = .allowed) -> AppModel {
    let settings = AppSettings(defaults: nil)
    settings.pins = pins
    settings.language = .english
    return AppModel(settings: settings, notifier: Notifier(sample: permission), loginItem: LoginItem(sample: .off))
}

@MainActor
func wait(milliseconds: Int) async { try? await Task.sleep(for: .milliseconds(milliseconds)) }

/// Waits for something that should happen soon, with patience for a busy machine.
@MainActor
func eventually(_ condition: () async -> Bool) async -> Bool {
    for _ in 0..<500 {
        if await condition() { return true }
        await wait(milliseconds: 10)
    }
    return false
}
