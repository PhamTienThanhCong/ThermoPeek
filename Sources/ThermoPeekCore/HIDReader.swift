import CSensors

/// One listing of the HID temperature services. It can go stale during sleep.
protocol HIDSession: AnyObject {
    var names: [String] { get }
    func celsius(at index: Int) -> Double?
}

final class LiveHIDSession: HIDSession {
    private let sensors: OpaquePointer
    let names: [String]

    init?() {
        guard let sensors = cs_hid_open() else { return nil }
        self.sensors = sensors
        names = (0..<cs_hid_count(sensors)).map { String(cString: cs_hid_name(sensors, $0)) }
    }

    deinit { cs_hid_close(sensors) }

    func celsius(at index: Int) -> Double? {
        var celsius = 0.0
        return cs_hid_celsius(sensors, Int32(index), &celsius) ? celsius : nil
    }
}

/// Opens a session on first use, because most Macs never need one, and replaces it once it stops answering.
final class HIDReader {
    private let open: () -> HIDSession?
    private var session: HIDSession?

    init(open: @escaping () -> HIDSession?) { self.open = open }

    func temperatures(prefixes: [String]) -> [(name: String, celsius: Double)] {
        if session == nil { session = open() }
        guard let session else { return [] }
        let matches = session.names.enumerated().filter { _, name in prefixes.contains(where: name.hasPrefix) }
        let found = matches.compactMap { index, name in session.celsius(at: index).map { (name: name, celsius: $0) } }
        if found.isEmpty, !matches.isEmpty { self.session = nil } // open a fresh one next time
        return found
    }
}
