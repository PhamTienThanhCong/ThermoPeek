import Foundation

/// Everything the user can see in the panel and pin to the menu bar.
public enum Metric: String, CaseIterable, Codable, Sendable, Identifiable {
    case cpu, gpu, ssd, battery, fan, cpuLoad, memory

    public var id: String { rawValue }

    public enum Kind: Sendable { case temperature, percent, rpm }

    public var kind: Kind {
        switch self {
        case .cpu, .gpu, .ssd, .battery: return .temperature
        case .cpuLoad, .memory: return .percent
        case .fan: return .rpm
        }
    }
}

/// macOS's own judgement of how much it is holding the machine back.
public enum ThermalPressure: Int, Sendable, Codable, Comparable {
    case nominal, fair, serious, critical
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// One raw sensor, for the "all sensors" list and `--sensors` bug reports.
public struct SensorReading: Sendable, Equatable, Identifiable {
    public enum Group: String, Sendable, CaseIterable { case cpu, gpu, ssd, battery, other }
    public var id: String { key }
    public let key: String
    public let group: Group
    /// Always Celsius.
    public let celsius: Double

    public init(key: String, group: Group, celsius: Double) {
        self.key = key
        self.group = group
        self.celsius = celsius
    }
}

/// One moment of the machine. A nil value means "this Mac does not report it": hide it, never show 0.
public struct Snapshot: Sendable, Equatable {
    public var date: Date
    /// Average across CPU core sensors, Celsius.
    public var cpu: Double?
    /// Hottest single CPU core sensor, Celsius.
    public var cpuHottest: Double?
    public var gpu: Double?
    public var ssd: Double?
    public var battery: Double?
    /// 0...1 across all cores.
    public var cpuLoad: Double?
    /// 0...1 of physical memory in use.
    public var memory: Double?
    /// One entry per fan, RPM. Empty on fanless Macs. A stopped fan is 0.
    public var fans: [Double]
    public var pressure: ThermalPressure
    public var sensors: [SensorReading]

    public init(
        date: Date = Date(), cpu: Double? = nil, cpuHottest: Double? = nil, gpu: Double? = nil,
        ssd: Double? = nil, battery: Double? = nil, cpuLoad: Double? = nil, memory: Double? = nil,
        fans: [Double] = [], pressure: ThermalPressure = .nominal, sensors: [SensorReading] = []
    ) {
        self.date = date
        self.cpu = cpu
        self.cpuHottest = cpuHottest
        self.gpu = gpu
        self.ssd = ssd
        self.battery = battery
        self.cpuLoad = cpuLoad
        self.memory = memory
        self.fans = fans
        self.pressure = pressure
        self.sensors = sensors
    }

    /// Celsius, 0...1, or RPM depending on `metric.kind`.
    public func value(for metric: Metric) -> Double? {
        switch metric {
        case .cpu: return cpu
        case .gpu: return gpu
        case .ssd: return ssd
        case .battery: return battery
        case .cpuLoad: return cpuLoad
        case .memory: return memory
        case .fan: return fans.max()
        }
    }
}

public protocol SnapshotProviding: Sendable {
    /// Called every 1–5 s off the main thread. Must be cheap and must never throw or crash.
    func snapshot() async -> Snapshot
}

/// Plain-language level that drives colour and wording.
public enum HeatLevel: Int, Sendable, Comparable, CaseIterable {
    case cool, warm, hot, critical
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// Chip thresholds: under 60 cool, under 80 warm, under 95 hot. Batteries suffer far earlier.
    /// Uses whole degrees, so that the word agrees with the number on screen: 79.6 shows as 80 and is hot.
    public init(celsius: Double, metric: Metric = .cpu) {
        let limits: (Double, Double, Double)
        switch metric {
        case .battery: limits = (35, 40, 45)
        case .ssd: limits = (50, 65, 75)
        default: limits = (60, 80, 95)
        }
        let shown = celsius.rounded()
        self = shown < limits.0 ? .cool : shown < limits.1 ? .warm : shown < limits.2 ? .hot : .critical
    }
}

public enum TemperatureUnit: String, CaseIterable, Codable, Sendable {
    case celsius, fahrenheit

    public func convert(_ celsius: Double) -> Double {
        self == .celsius ? celsius : celsius * 9 / 5 + 32
    }
}
