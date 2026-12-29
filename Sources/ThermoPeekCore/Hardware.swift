import CSensors
import Foundation

enum SMCReading: Equatable {
    case value(Double)
    /// The Mac has no such key, or it is not a number.
    case missing
    /// The SMC refused this key for now.
    case unreadable
    /// The connection itself is broken.
    case disconnected
}

/// Everything the sampler needs from the machine. Tests replace it to simulate failures.
protocol Hardware: AnyObject {
    /// Opens the SMC, or reopens it if it was open. Returns false when there is none.
    func connect() -> Bool
    func read(_ key: String) -> SMCReading
    /// Every SMC key name. Takes about 0.3 s, and is empty on failure.
    func allKeys() -> [String]
    /// Services whose name starts with one of `prefixes`. Costs about 1 ms per service.
    func hidTemperatures(prefixes: [String]) -> [(name: String, celsius: Double)]
    func cpuTicks() -> CPUTicks?
    func memoryInUse() -> Double?
    func pressure() -> ThermalPressure
}

final class LiveHardware: Hardware {
    private var connection: UInt32 = 0
    private var infos: [String: (key: UInt32, size: UInt32, type: String)] = [:]
    private let hid = HIDReader(open: LiveHIDSession.init)
    private let host = HostStats()

    deinit { cs_smc_close(connection) }

    func connect() -> Bool {
        cs_smc_close(connection)
        connection = cs_smc_open()
        return connection != 0
    }

    func read(_ key: String) -> SMCReading {
        if infos[key] == nil {
            guard let code = FourCharCode.pack(key) else { return .missing }
            var info = CSKeyInfo()
            let status = cs_smc_key_info(connection, code, &info)
            guard status == .OK else { return Self.failure(status) }
            infos[key] = (code, info.size, FourCharCode.unpack(info.type))
        }
        guard let info = infos[key], (1...32).contains(info.size) else { return .missing }
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = cs_smc_read(connection, info.key, info.size, &bytes)
        guard status == .OK else { return Self.failure(status) }
        return SMCValue.decode(type: info.type, bytes: Array(bytes.prefix(Int(info.size)))).map(SMCReading.value) ?? .missing
    }

    private static func failure(_ status: CSStatus) -> SMCReading {
        switch status {
        case .missing: return .missing
        case .disconnected: return .disconnected
        case .OK, .unreadable: return .unreadable
        }
    }

    func allKeys() -> [String] {
        guard case .value(let count) = read("#KEY") else { return [] }
        var names: [String] = []
        for index in 0..<UInt32(min(count, 10_000)) {
            var key: UInt32 = 0
            switch cs_smc_key_at_index(connection, index, &key) {
            case .OK: names.append(FourCharCode.unpack(key))
            case .disconnected: return []
            case .missing, .unreadable: continue
            }
        }
        return names
    }

    func hidTemperatures(prefixes: [String]) -> [(name: String, celsius: Double)] { hid.temperatures(prefixes: prefixes) }
    func cpuTicks() -> CPUTicks? { host.cpuTicks() }
    func memoryInUse() -> Double? { host.memoryInUse() }

    func pressure() -> ThermalPressure {
        switch ProcessInfo.processInfo.thermalState {
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        case .nominal: return .nominal
        @unknown default: return .nominal
        }
    }
}
