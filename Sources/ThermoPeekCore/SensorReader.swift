import Foundation

/// Reads temperatures and fans through the best source this Mac has, and survives sources that stop
/// working. Not thread safe: owned by one sampler.
final class SensorReader {
    struct Sample {
        var readings: [SensorReading.Group: [SensorReading]] = [:]
        var fans: [Double] = []
    }

    static let groups: [SensorReading.Group] = [.cpu, .gpu, .ssd, .battery]
    /// How long to repeat the last value of a group that went silent. GPUs report nothing for moments
    /// at a time while idle, and the row should not blink.
    static let holdSeconds: TimeInterval = 30

    private let hardware: Hardware
    private let chip: Chip
    private var connected = false
    private var replies = 0
    private var failures = 0
    /// Keys each source really has on this Mac. Filled on first use.
    private var knownKeys: [SensorSource: [String]] = [:]
    private var allKeys: [String] = []
    private var fanKeys: [String]?
    private var held: [SensorReading.Group: (readings: [SensorReading], date: Date)] = [:]
    /// The source each group used last, for bug reports.
    private(set) var used: [SensorReading.Group: SensorSource] = [:]

    init(hardware: Hardware, chip: Chip) {
        self.hardware = hardware
        self.chip = chip
    }

    func sample(at date: Date) -> Sample {
        if !connected { connected = hardware.connect() }
        var sample = readEverything(retrying: false)
        if connectionIsDead { // typical after sleep
            connected = hardware.connect()
            sample = readEverything(retrying: true)
            if connectionIsDead { connected = false }
        }
        for group in Self.groups {
            if let readings = sample.readings[group], !readings.isEmpty {
                held[group] = (readings, date)
            } else if let old = held[group], (0...Self.holdSeconds).contains(date.timeIntervalSince(old.date)) {
                sample.readings[group] = old.readings
            }
        }
        return sample
    }

    private var connectionIsDead: Bool { connected && failures > 0 && replies == 0 }

    private func readEverything(retrying: Bool) -> Sample {
        (replies, failures) = (0, 0)
        var sample = Sample()
        for group in Self.groups {
            sample.readings[group] = read(group, retrying: retrying)
            // Reconnecting first is better than a less accurate source.
            if connectionIsDead, !retrying { return sample }
        }
        sample.fans = readFans()
        return sample
    }

    private func read(_ group: SensorReading.Group, retrying: Bool) -> [SensorReading] {
        used[group] = nil
        for source in chip.sources(for: group) {
            let values: [(name: String, celsius: Double)]
            switch source {
            case .keys(_, let core, let extra):
                values = readKeys(core + extra, source: source, requiringOneOf: core)
            case .prefixes(let prefixes):
                values = readKeys(discover(prefixes), source: source, requiringOneOf: nil)
            case .hid(let prefixes):
                values = averagedByName(hardware.hidTemperatures(prefixes: prefixes))
            }
            let readings = values.filter { isPlausible($0.celsius, group) }
                .map { SensorReading(key: $0.name, group: group, celsius: $0.celsius) }
            if !readings.isEmpty {
                used[group] = source
                return readings
            }
            if connectionIsDead, !retrying { return [] }
        }
        return []
    }

    private func readKeys(
        _ candidates: [String], source: SensorSource, requiringOneOf core: [String]?
    ) -> [(name: String, celsius: Double)] {
        guard connected else { return [] }
        let failuresBefore = failures
        var present: [String] = []
        var values: [(name: String, celsius: Double)] = []
        for key in knownKeys[source] ?? candidates {
            let reading = read(key)
            if reading != .missing { present.append(key) }
            if case .value(let celsius) = reading { values.append((key, celsius)) }
        }
        if let core, !present.contains(where: core.contains) { (present, values) = ([], []) }
        // Remember what exists, unless the connection broke or the key list could not be read.
        if knownKeys[source] == nil, failures == failuresBefore, core != nil || !allKeys.isEmpty {
            knownKeys[source] = present
        }
        return values
    }

    private func read(_ key: String) -> SMCReading {
        let reading = hardware.read(key)
        if reading == .disconnected { failures += 1 } else { replies += 1 }
        return reading
    }

    /// Lists all keys on first use only: most Macs never need it.
    private func discover(_ prefixes: [String]) -> [String] {
        if connected, allKeys.isEmpty { allKeys = hardware.allKeys() }
        return allKeys.filter { key in prefixes.contains(where: key.hasPrefix) }.sorted()
    }

    private func readFans() -> [Double] {
        guard connected else { return [] }
        if fanKeys == nil {
            switch read("FNum") {
            case .value(let count): fanKeys = (0..<Int(min(max(count, 0), 10))).map { "F\($0)Ac" }
            case .missing: fanKeys = []
            case .unreadable, .disconnected: return []
            }
        }
        return (fanKeys ?? []).compactMap { key in
            guard case .value(let rpm) = read(key), (0...20_000).contains(rpm) else { return nil }
            return rpm
        }
    }

    /// Parked clusters report 0 to 10, missing sensors 0, -22 or 127 and more.
    private func isPlausible(_ celsius: Double, _ group: SensorReading.Group) -> Bool {
        switch group {
        case .cpu, .gpu: return celsius > 12 && celsius < 125 && celsius != chip.parkedCelsius
        case .ssd, .battery, .other: return celsius > 0 && celsius < 100
        }
    }

    /// HID has several services with the same name. Names identify rows in the UI, so merge them.
    private func averagedByName(_ values: [(name: String, celsius: Double)]) -> [(name: String, celsius: Double)] {
        Dictionary(grouping: values, by: \.name)
            .map { (name: $0.key, celsius: $0.value.map(\.celsius).reduce(0, +) / Double($0.value.count)) }
            .sorted { $0.name.compare($1.name, options: .numeric) == .orderedAscending }
    }
}
