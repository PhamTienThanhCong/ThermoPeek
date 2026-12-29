import Foundation

/// Plain-text dump for `ThermoPeek --sensors`, meant to be pasted into a bug report.
/// Holds no serial number, user name or computer name.
public enum SensorReport {
    public static func text() async -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let build = sysctlString("kern.osversion") ?? "?"
        return text(
            hardware: LiveHardware(),
            brand: sysctlString("machdep.cpu.brand_string") ?? "unknown",
            model: sysctlString("hw.model") ?? "unknown",
            system: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion) (\(build))"
        )
    }

    static func text(hardware: Hardware, brand: String, model: String, system: String) -> String {
        let reader = SensorReader(hardware: hardware, chip: Chip(brand: brand))
        let sample = reader.sample(at: Date())
        var lines = ["ThermoPeek sensor report", "Chip: \(brand)", "Model: \(model)", "macOS: \(system)", "", "In use"]

        for group in SensorReader.groups {
            let readings = sample.readings[group] ?? []
            guard let source = reader.used[group], !readings.isEmpty else {
                lines.append("\(group.rawValue): nothing plausible")
                continue
            }
            let mean = readings.map(\.celsius).reduce(0, +) / Double(readings.count)
            lines.append("\(group.rawValue): \(number(mean)) from \(describe(source))")
            lines.append("    " + readings.map { "\($0.key)=\(number($0.celsius))" }.joined(separator: " "))
        }
        lines.append("fans: " + (sample.fans.isEmpty ? "none" : sample.fans.map(number).joined(separator: " ")))

        let keys = hardware.allKeys()
        lines += ["", "SMC: \(keys.isEmpty ? "not available" : "\(keys.count) keys")"]
        for prefix in ["T", "F"] {
            let values = keys.filter { $0.hasPrefix(prefix) }.compactMap { key -> String? in
                guard case .value(let value) = hardware.read(key) else { return nil }
                return "\(key)=\(number(value))"
            }
            lines += wrapped(values)
        }
        let hid = hardware.hidTemperatures(prefixes: [""]).map { "\($0.name)=\(number($0.celsius))" }.sorted()
        lines += ["", "HID: \(hid.count) sensors"] + hid
        return lines.joined(separator: "\n") + "\n"
    }

    private static func describe(_ source: SensorSource) -> String {
        switch source {
        case .keys(let name, _, _): return "table \"\(name)\""
        case .prefixes(let prefixes): return "fallback, all keys starting with \(prefixes.joined(separator: ", "))"
        case .hid(let prefixes): return "fallback, HID sensors starting with \(prefixes.joined(separator: ", "))"
        }
    }

    private static func wrapped(_ values: [String]) -> [String] {
        stride(from: 0, to: values.count, by: 8).map { values[$0..<min($0 + 8, values.count)].joined(separator: " ") }
    }

    private static func number(_ value: Double) -> String { String(format: "%.1f", value) }
}
