import Foundation

/// Time all cores together have spent in each state since boot, in 1/100 s.
struct CPUTicks: Equatable {
    var user: UInt32 = 0, system: UInt32 = 0, idle: UInt32 = 0, nice: UInt32 = 0
}

/// Turns the growing tick counters into a load between two calls.
struct CPULoadMeter {
    /// Below this many ticks the result would be mostly rounding error.
    private static let minimumTicks: UInt64 = 10
    private var previous: CPUTicks?
    private var last: Double?

    /// Returns nil until there are two samples to compare.
    mutating func update(_ now: CPUTicks) -> Double? {
        guard let before = previous else {
            previous = now
            return nil
        }
        // The counters are 32 bits and wrap after about 50 days on 10 cores. Wrapping subtraction handles that.
        let busy = [now.user &- before.user, now.system &- before.system, now.nice &- before.nice]
        let idle = now.idle &- before.idle
        guard (busy + [idle]).allSatisfy({ $0 < .max / 2 }) else { // went backwards: start over
            previous = now
            return last
        }
        let busyTicks = busy.reduce(UInt64(0)) { $0 + UInt64($1) }
        let total = busyTicks + UInt64(idle)
        guard total >= Self.minimumTicks else { return last }
        previous = now
        last = Double(busyTicks) / Double(total)
        return last
    }
}

/// Load and memory counters from the kernel.
struct HostStats {
    // mach_host_self() adds a port reference on every call, so ask once.
    private let host = mach_host_self()

    /// Not host_statistics(): macOS limits how often that returns fresh numbers and otherwise repeats old
    /// ones for up to a second, which left the first snapshots without a load.
    func cpuTicks() -> CPUTicks? {
        var cores: natural_t = 0
        var count: mach_msg_type_number_t = 0
        var array: processor_info_array_t?
        let result = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cores, &array, &count)
        guard result == KERN_SUCCESS, let array else { return nil }
        defer {
            let bytes = vm_size_t(count) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: array)), bytes)
        }
        var total = CPUTicks()
        for core in 0..<Int(cores) {
            func ticks(_ state: Int32) -> UInt32 { UInt32(bitPattern: array[core * Int(CPU_STATE_MAX) + Int(state)]) }
            total.user &+= ticks(CPU_STATE_USER)
            total.system &+= ticks(CPU_STATE_SYSTEM)
            total.idle &+= ticks(CPU_STATE_IDLE)
            total.nice &+= ticks(CPU_STATE_NICE)
        }
        return total
    }

    /// 0...1 of physical memory, counted like "Memory Used" in Activity Monitor: app + wired + compressed.
    func memoryInUse() -> Double? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let app = Double(info.internal_page_count) - Double(info.purgeable_count)
        let pages = app + Double(info.wire_count) + Double(info.compressor_page_count)
        let used = pages * Double(vm_kernel_page_size) / Double(ProcessInfo.processInfo.physicalMemory)
        return min(max(used, 0), 1)
    }
}

func sysctlString(_ name: String) -> String? {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
    var bytes = [UInt8](repeating: 0, count: size)
    guard sysctlbyname(name, &bytes, &size, nil, 0) == 0 else { return nil }
    return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
}
