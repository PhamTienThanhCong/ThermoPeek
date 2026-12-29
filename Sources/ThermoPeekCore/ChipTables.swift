import Foundation

// Which SMC keys are the CPU cores and the GPU. Apple documents none of this and changes it with
// every chip, so the tables come from published measurements.
//
// Sources (key names and measurements only, no code):
//  [S] exelban/stats, MIT, Modules/Sensors/values.swift at a7891516ee (2026-12-26).
//  [D] Raw `smc list` dumps attached by Mac owners to exelban/stats issues: #700 (M1 Pro, M1 Max),
//      #1703 (M2 Pro, M3, M3 Max), #2249 (M4 Pro).
//  [T] Load tests on a MacBook Air M4 (Mac16,12) while writing this file.
//  [F] Measurements by the owner of a MacBookPro17,1 in vorssaint/vorssaint-utils#3477, on the
//      layout that a Macmini9,1 owner dumped in #1353 of the same project.
//
// M1 to M4 expose each core spot as three keys in a row, for example Tp00 Tp01 Tp02: the middle one
// minus a fixed offset (7 °C on M4), the reading, and a slowly falling peak. GPU keys come in pairs:
// minus an offset, then the reading. [D] shows the same pattern on M1 Max, M2 Pro, M3 Max and M4 Pro,
// and [T] confirms it on M4. Tables therefore hold only the middle key, or the second of a pair.
// The letters shift between base and Pro/Max chips, so a wrong table quietly reads 10 °C off.

/// The chip as far as sensor layout is concerned.
enum Chip: Equatable, Sendable {
    /// `scaled` is true for Pro, Max and Ultra.
    case m(generation: Int, scaled: Bool)
    case a18Pro
    case intel
    case unknown

    /// `brand` is `machdep.cpu.brand_string`, such as "Apple M4 Pro".
    init(brand: String) {
        let words = brand.split(separator: " ")
        if brand.contains("Intel") {
            self = .intel
        } else if brand.contains("A18 Pro") {
            self = .a18Pro
        } else if words.count >= 2, words[0] == "Apple", words[1].first == "M", let generation = Int(words[1].dropFirst()) {
            self = .m(generation: generation, scaled: words.count > 2)
        } else {
            self = .unknown
        }
    }
}

/// One way to read a group of sensors. The first source that gives plausible values wins.
enum SensorSource: Hashable, Sendable {
    /// Known keys. Skipped when the Mac has none of `core`: with only `extra` keys left, a table for
    /// the wrong chip would report the cool efficiency cores as the whole CPU.
    case keys(_ name: String, core: [String], extra: [String] = [])
    /// Every key starting with one of these.
    case prefixes([String])
    /// HID services whose name starts with one of these.
    case hid([String])
}

extension Chip {
    /// What a sleeping cluster reports on Apple chips: exactly 40 in [D] for M3 Max and M4 Pro. Others
    /// report 0 to 10, which the plausible range already rejects. Intel sensors really do read 40.0.
    var parkedCelsius: Double? { self == .intel ? nil : 40 }

    func sources(for group: SensorReading.Group) -> [SensorSource] {
        switch group {
        case .cpu: return cpuTables + cpuFallbacks
        case .gpu: return gpuTables + (self == .intel ? [] : [.prefixes(["Tg"])])
        case .ssd: return [
            .keys("SSD", core: ["TH0x"]), .keys("SSD", core: ["TH0a", "TH0b"]),
            .keys("SSD", core: ["TH0A", "TH0B", "TH0C"]), .hid(["NAND CH"]),
        ]
        case .battery: return [
            .keys("Battery", core: ["TB0T"]), .keys("Battery", core: ["TB1T", "TB2T"]), .hid(["gas gauge battery"]),
        ]
        case .other: return []
        }
    }

    private var cpuFallbacks: [SensorSource] {
        // On Intel "Tp" is a power supply and there are no HID temperatures.
        if self == .intel { return [] }
        return [
            .prefixes(["Tp", "Te"]),
            .prefixes(["Tf0", "Tf4"]), // Tf1 and Tf2 follow the GPU [S].
            .hid(["pACC MTR Temp", "eACC MTR Temp"]), // named core sensors, on some M1 only
            .hid(["PMU tdie", "PMU2 tdie"]), // power manager; well below the cores under load
        ]
    }

    private var cpuTables: [SensorSource] {
        switch self {
        case .m(1, _): return [
            .keys("M1", core: ["Tp01", "Tp05", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0X", "Tp0b"], extra: ["Tp09", "Tp0T"]), // [S]
            // Some base M1 have this layout instead. "a" is within 1.6 °C of the named HID core sensors [F].
            .keys("M1 second layout", core: ["Tp2a", "Tp3a", "Tp4a", "Tp5a", "Tp7a", "Tp8a", "Tp9a"], extra: ["Te0a", "Te3a"]),
        ]
        case .m(2, _): return [
            .keys("M2", core: ["Tp01", "Tp05", "Tp09", "Tp0D", "Tp0X", "Tp0b", "Tp0f", "Tp0j"],
                  extra: ["Tp1h", "Tp1l", "Tp1p", "Tp1t"]), // [S]
            .keys("M2 idle", core: ["Te05"]), // all Tp keys can be parked at once, this one stays live [D]
        ]
        // The [S] table for M3 is not used: its Tf keys do not exist on base M3, and M3 Max owners
        // report them 10 °C low (#1703).
        case .m(3, scaled: false): return [
            .keys("M3", core: ["Tp01", "Tp05", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0X", "Tp0b"], extra: ["Te05", "Te0L"]), // #1703
        ]
        case .m(3, scaled: true): return [
            .keys("M3 Pro/Max", core: [ // two clusters of twelve [D]; M3 Pro has the first
                "Tp05", "Tp0D", "Tp0L", "Tp0S", "Tp0V", "Tp0b", "Tp0h", "Tp0n", "Tp17", "Tp1F", "Tp1J", "Tp1R",
                "Tp1h", "Tp1p", "Tp1y", "Tp26", "Tp2A", "Tp2I", "Tp2Q", "Tp2Y", "Tp2s", "Tp30", "Tp34", "Tp3C",
            ], extra: ["Te05", "Te0L", "Te0S"]),
        ]
        case .m(4, scaled: false): return [
            .keys("M4", core: ["Tp01", "Tp05", "Tp09", "Tp0D", "Tp0V", "Tp0Y", "Tp0b", "Tp0e"],
                  extra: ["Te05", "Te09", "Te0H", "Te0S"]), // [S] [T]
        ]
        // Not the [S] table: Tp0Y is a peak key here and most cores would be missing.
        case .m(4, scaled: true): return [
            .keys("M4 Pro/Max", core: [ // two clusters of twelve [D]
                "Tp01", "Tp05", "Tp09", "Tp0D", "Tp0H", "Tp0L", "Tp0P", "Tp0T", "Tp0X", "Tp0b", "Tp0e", "Tp0i",
                "Tp1j", "Tp1n", "Tp1t", "Tp1w", "Tp1z", "Tp22", "Tp25", "Tp28", "Tp2B", "Tp2E", "Tp2J", "Tp2M",
            ], extra: ["Te05", "Te0S"]),
        ]
        case .m(5, _): return [ // single keys from here on, no groups of three
            .keys("M5", core: [
                "Tp00", "Tp04", "Tp08", "Tp0C", "Tp0G", "Tp0K", "Tp0O", "Tp0R", "Tp0U",
                "Tp0X", "Tp0a", "Tp0d", "Tp0g", "Tp0j", "Tp0m", "Tp0p", "Tp0u", "Tp0y",
            ]), // [S]
        ]
        case .m(6, _): return [ // [S], without the three Te keys that #3668 shows are not cores
            .keys("M6", core: [
                "Tp07", "Tp09", "Tp0g", "Tp0j", "Tp05", "Tp0E", "Tp0G", "Tp0I", "Tp0L", "Tp0b", "Tp0d", "Tp0m",
            ], extra: ["Te07", "Te08", "Te09"]),
        ]
        case .a18Pro: return [.keys("A18 Pro", core: ["Tp05", "Tp0D"], extra: ["Te05", "Te0S"])] // [S]
        // Core sensors, then the whole die, then the proximity sensor [S].
        case .intel: return [
            .keys("Intel cores", core: (0...9).map { "TC\($0)C" }), .keys("Intel raw cores", core: (0...9).map { "TC\($0)c" }),
            .keys("Intel Xeon", core: ["TCAC", "TCBC"]), .keys("Intel die", core: ["TC0F"]), .keys("Intel die", core: ["TC0E"]),
            .keys("Intel die", core: ["TC0D"]), .keys("Intel proximity", core: ["TC0P"]),
        ]
        case .m, .unknown: return []
        }
    }

    private var gpuTables: [SensorSource] {
        switch self {
        case .m(1, _): return [.keys("M1", core: ["Tg05", "Tg0D", "Tg0L", "Tg0T"])] // [S]
        case .m(2, _): return [.keys("M2", core: ["Tg0f", "Tg0j"], extra: ["Tg0X", "Tg1h", "Tg1l"])] // [S], extra [D]
        case .m(3, scaled: false): return [.keys("M3", core: ["Tg0D", "Tg0P", "Tg0X", "Tg0b", "Tg0j", "Tg0v"])] // [D]
        case .m(3, scaled: true): return [
            .keys("M3 Pro/Max", core: [
                "Tg01", "Tg05", "Tg0D", "Tg0L", "Tg0z", "Tg17", "Tg1F", "Tg1t",
                "Tg1y", "Tg22", "Tg2A", "Tg2I", "Tg34", "Tg3C", "Tg3K", "Tg3y",
            ]), // [D]
            // Live while the keys above are parked, about as warm as the die around them [S].
            .keys("M3 Pro/Max idle", core: ["Tf14", "Tf18", "Tf19", "Tf1A", "Tf24", "Tf28", "Tf29", "Tf2A"]),
        ]
        case .m(4, scaled: false): return [.keys("M4", core: ["Tg0H", "Tg0L", "Tg0e", "Tg0k"])] // [S] [T]
        case .m(4, scaled: true): return [.keys("M4 Pro/Max", core: ["Tg05", "Tg0S", "Tg0Y", "Tg0k", "Tg0z", "Tg1V", "Tg1l"])] // [D]
        case .m(5, _): return [.keys("M5", core: ["Tg0U", "Tg0X", "Tg0d", "Tg0g", "Tg0j", "Tg1Y", "Tg1c", "Tg1g"])] // [S]
        case .m(6, _): return [.keys("M6", core: [
            "Tg07", "Tg09", "Tg0a", "Tg0b", "Tg0c", "Tg0d", "Tg1c", "Tg1d", "Tg1e", "Tg1f", "Tg1g", "Tg1h",
        ])] // [S]
        case .a18Pro: return [.keys("A18 Pro", core: ["Tg05", "Tg0D", "Tg0L", "Tg0e"])] // [S]
        // A sleeping discrete GPU reads nothing plausible, and the integrated one takes over [S].
        case .intel: return [
            .keys("Discrete GPU", core: ["TGDD", "TG0D"]), .keys("Intel GPU", core: ["TCGC"]),
            .keys("GPU proximity", core: ["TG0P"]),
        ]
        case .m, .unknown: return []
        }
    }
}
