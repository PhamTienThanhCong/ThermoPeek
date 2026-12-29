import Foundation
import Testing
@testable import ThermoPeekCore

// These run on the real machine. CI virtual machines have no SMC, so the first two skip themselves there.
private let hasSMC = LiveHardware().connect()

@Test(.enabled(if: hasSMC, "no SMC on this machine"))
func liveMachineReadsPlausibleValues() async throws {
    let sampler = SystemSampler()
    try await Task.sleep(for: .milliseconds(300))
    let snapshot = await sampler.snapshot()
    let cpu = try #require(snapshot.cpu), hottest = try #require(snapshot.cpuHottest)
    #expect((15...115).contains(cpu))
    #expect(hottest >= cpu)
    let load = try #require(snapshot.cpuLoad), memory = try #require(snapshot.memory)
    #expect((0...1).contains(load))
    #expect((0.05...1).contains(memory))
    let keys = snapshot.sensors.map(\.key)
    #expect(Set(keys).count == keys.count)
    let cpuReadings = snapshot.sensors.filter { $0.group == .cpu }.map(\.celsius)
    #expect(abs(cpuReadings.reduce(0, +) / Double(cpuReadings.count) - cpu) < 0.001)
}

/// Sources and fallbacks depend on telling these apart.
@Test(.enabled(if: hasSMC, "no SMC on this machine"))
func realSMCTellsMissingKeysFromABrokenConnection() {
    let hardware = LiveHardware()
    #expect(hardware.read("#KEY") == .disconnected)
    #expect(hardware.connect())
    #expect(hardware.read("ZZZZ") == .missing)
    guard case .value(let count) = hardware.read("#KEY") else {
        Issue.record("could not read #KEY")
        return
    }
    #expect(count > 50)
}

/// Checks the formula and the page size against vm_stat, which prints its own page size.
@Test func memoryAgreesWithVMStat() throws {
    let process = Process(), pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/vm_stat")
    process.standardOutput = pipe
    try process.run()
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    let ours = try #require(HostStats().memoryInUse())

    func number(after label: String) throws -> Double {
        let start = try #require(output.range(of: label)).upperBound
        return try #require(Double(output[start...].drop { !$0.isNumber }.prefix { $0.isNumber }))
    }
    let pages = try number(after: "Anonymous pages:") - number(after: "Pages purgeable:")
        + number(after: "Pages wired down:") + number(after: "Pages occupied by compressor:")
    let theirs = try pages * number(after: "page size of") / Double(ProcessInfo.processInfo.physicalMemory)
    #expect(abs(ours - theirs) < 0.05, "ours \(ours), vm_stat \(theirs)")
}
