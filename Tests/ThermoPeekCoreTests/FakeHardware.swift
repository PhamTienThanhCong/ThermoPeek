import Foundation
@testable import ThermoPeekCore

/// A machine whose sensors the test controls.
final class FakeHardware: Hardware {
    var keys: [String: SMCReading] = [:]
    var hid: [(name: String, celsius: Double)] = []
    var ticks: CPUTicks? = CPUTicks()
    var memory: Double? = 0.5
    var thermal = ThermalPressure.nominal
    /// False: there is no SMC at all.
    var hasSMC = true
    /// True until the next `connect()`, like a connection that died during sleep.
    var isStale = false
    private(set) var connects = 0
    private(set) var listings = 0
    private(set) var reads: [String] = []

    init(_ values: [String: Double] = [:]) { set(values) }

    func set(_ values: [String: Double]) {
        for (key, value) in values { keys[key] = .value(value) }
    }

    func connect() -> Bool {
        connects += 1
        if hasSMC { isStale = false }
        return hasSMC
    }

    func read(_ key: String) -> SMCReading {
        reads.append(key)
        return hasSMC && !isStale ? keys[key] ?? .missing : .disconnected
    }

    func allKeys() -> [String] {
        listings += 1
        return hasSMC && !isStale ? keys.keys.sorted() : []
    }

    func hidTemperatures(prefixes: [String]) -> [(name: String, celsius: Double)] {
        hid.filter { sensor in prefixes.contains(where: sensor.name.hasPrefix) }
    }

    func cpuTicks() -> CPUTicks? { ticks }
    func memoryInUse() -> Double? { memory }
    func pressure() -> ThermalPressure { thermal }
    func forgetReads() { reads = [] }
}

/// A clock the test moves by hand.
final class FakeClock: @unchecked Sendable {
    var date = Date(timeIntervalSince1970: 1_000_000)
    func advance(_ seconds: TimeInterval) { date += seconds }
}
