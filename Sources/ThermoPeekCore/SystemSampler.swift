import Foundation

/// Reads the real machine.
public actor SystemSampler: SnapshotProviding {
    private let hardware: Hardware
    private let reader: SensorReader
    private let now: @Sendable () -> Date
    private var load = CPULoadMeter()

    public init() {
        self.init(hardware: LiveHardware(), chip: Chip(brand: sysctlString("machdep.cpu.brand_string") ?? ""))
    }

    init(hardware: Hardware, chip: Chip, now: @escaping @Sendable () -> Date = { Date() }) {
        self.hardware = hardware
        self.now = now
        reader = SensorReader(hardware: hardware, chip: chip)
        // Load needs two samples. Taking the first one here lets the first snapshot have a value.
        if let ticks = hardware.cpuTicks() { _ = load.update(ticks) }
    }

    public func snapshot() async -> Snapshot {
        let date = now()
        let sample = reader.sample(at: date)
        func average(_ group: SensorReading.Group) -> Double? {
            guard let values = sample.readings[group], !values.isEmpty else { return nil }
            return values.map(\.celsius).reduce(0, +) / Double(values.count)
        }
        return Snapshot(
            date: date,
            cpu: average(.cpu),
            cpuHottest: sample.readings[.cpu]?.map(\.celsius).max(),
            gpu: average(.gpu),
            ssd: average(.ssd),
            battery: average(.battery),
            cpuLoad: hardware.cpuTicks().flatMap { load.update($0) },
            memory: hardware.memoryInUse(),
            fans: sample.fans,
            pressure: hardware.pressure(),
            sensors: SensorReader.groups.flatMap { sample.readings[$0] ?? [] }
        )
    }
}
