import Foundation
import Testing
@testable import ThermoPeekCore

struct SamplerTests {
    private let clock = FakeClock()

    private func sampler(_ hardware: FakeHardware, _ brand: String = "Apple M4") -> SystemSampler {
        SystemSampler(hardware: hardware, chip: Chip(brand: brand), now: { [clock] in clock.date })
    }

    private static let m4: [String: Double] = [
        "Tp00": 43, "Tp01": 50, "Tp02": 70, "Tp05": 60, "Te05": 43,
        "Tg0G": 40, "Tg0H": 45, "Tg0L": 47, "TH0x": 36, "TB0T": 29, "FNum": 0,
    ]

    @Test func averagesOnlyTheKeysInTheTable() async {
        let snapshot = await sampler(FakeHardware(Self.m4)).snapshot()
        #expect(snapshot.cpu == 51) // Tp01, Tp05, Te05; not the offset Tp00 or the peak Tp02
        #expect(snapshot.cpuHottest == 60)
        #expect(snapshot.gpu == 46)
        #expect(snapshot.ssd == 36)
        #expect(snapshot.battery == 29)
        #expect(snapshot.fans.isEmpty)
    }

    @Test func listsTheSensorsInUseInAStableOrder() async {
        let sampler = sampler(FakeHardware(Self.m4))
        let first = await sampler.snapshot(), second = await sampler.snapshot()
        #expect(first.sensors.map(\.key) == ["Tp01", "Tp05", "Te05", "Tg0H", "Tg0L", "TH0x", "TB0T"])
        #expect(first.sensors.map(\.group) == [.cpu, .cpu, .cpu, .gpu, .gpu, .ssd, .battery])
        #expect(first.sensors == second.sensors)
    }

    @Test(arguments: [0, 5, 8.4, 40, -21.9, 127.99, 130, .nan, .infinity])
    func ignoresJunkValues(junk: Double) async {
        let hardware = FakeHardware(Self.m4)
        hardware.set(["Tp09": junk, "Tg0k": junk])
        let snapshot = await sampler(hardware).snapshot()
        #expect(snapshot.cpu == 51)
        #expect(snapshot.gpu == 46)
    }

    @Test func fortyDegreesIsRealOnIntel() async {
        let snapshot = await sampler(FakeHardware(["TC1C": 40, "TC2C": 42]), "Intel(R) Core(TM) i7").snapshot()
        #expect(snapshot.cpu == 41)
    }

    @Test func missingSensorsAreNilNotZero() async {
        let snapshot = await sampler(FakeHardware(["Tp01": 50, "TH0x": 0, "TB0T": 0])).snapshot()
        #expect(snapshot.cpu == 50)
        #expect(snapshot.gpu == nil)
        #expect(snapshot.ssd == nil)
        #expect(snapshot.battery == nil)
    }

    @Test func oneFailingSensorDoesNotDisturbTheOthers() async {
        let hardware = FakeHardware(Self.m4)
        let sampler = sampler(hardware)
        _ = await sampler.snapshot()
        hardware.keys["Te05"] = .unreadable
        let during = await sampler.snapshot()
        #expect(during.cpu == 55)
        #expect(during.gpu == 46)
        #expect(hardware.connects == 1)
        hardware.set(["Te05": 43])
        #expect(await sampler.snapshot().cpu == 51)
    }

    @Test func oneNaNDoesNotRemoveASensorForGood() async {
        let hardware = FakeHardware(Self.m4)
        hardware.set(["Te05": .nan])
        let sampler = sampler(hardware)
        #expect(await sampler.snapshot().cpu == 55)
        hardware.set(["Te05": 43])
        #expect(await sampler.snapshot().cpu == 51)
    }

    @Test func readsOnlyKeysThatExistAfterTheFirstSample() async {
        let hardware = FakeHardware(Self.m4)
        let sampler = sampler(hardware)
        _ = await sampler.snapshot()
        hardware.forgetReads()
        _ = await sampler.snapshot()
        #expect(hardware.reads == ["Tp01", "Tp05", "Te05", "Tg0H", "Tg0L", "TH0x", "TB0T"])
        #expect(hardware.listings == 0) // listing all keys takes 0.3 s
    }

    // MARK: Fallbacks

    @Test func unknownChipSearchesKeysOnce() async {
        let hardware = FakeHardware(["Tp3a": 50, "Te9z": 44, "Tg77": 44, "Ts0P": 99, "Tp4a": 0])
        let sampler = sampler(hardware, "Apple M9")
        let first = await sampler.snapshot()
        #expect(first.cpu == 47)
        #expect(first.gpu == 44)
        _ = await sampler.snapshot()
        #expect(hardware.listings == 1)
    }

    /// Only efficiency cores match: the table is for another chip, and their average would read far too low.
    @Test func tableWithoutPerformanceCoresIsNotTrusted() async {
        let snapshot = await sampler(FakeHardware(["Te05": 43, "Tp9a": 80, "Tp9b": 90])).snapshot()
        #expect(snapshot.cpu == 71)
    }

    @Test func secondM1LayoutIsUsedWhenTheFirstIsAbsent() async {
        let hardware = FakeHardware(["Tp2a": 39, "Tp2b": 48, "Tp2z": 61, "Tp3a": 41, "Te0a": 37])
        #expect(await sampler(hardware, "Apple M1").snapshot().cpu == 39)
    }

    @Test func idleM3MaxGPUUsesTheLiveKeys() async {
        let snapshot = await sampler(FakeHardware(["Tg01": 8, "Tg05": 5, "Tf14": 34, "Tf18": 36]), "Apple M3 Max").snapshot()
        #expect(snapshot.gpu == 35)
    }

    @Test func parkedM4ProClusterIsLeftOut() async {
        let snapshot = await sampler(FakeHardware(["Tp01": 40, "Tp05": 40, "Tp1j": 52, "Te05": 38]), "Apple M4 Pro").snapshot()
        #expect(snapshot.cpu == 45)
    }

    @Test func hidIsTheLastResort() async {
        let hardware = FakeHardware()
        hardware.hasSMC = false
        hardware.hid = [
            ("PMU tdie10", 50), ("PMU tdie2", 46), ("PMU tdev1", -21.9), ("gas gauge battery", 30),
            ("gas gauge battery", 32), ("NAND CH0 temp", 37),
        ]
        let snapshot = await sampler(hardware).snapshot()
        #expect(snapshot.cpu == 48)
        #expect(snapshot.battery == 31)
        #expect(snapshot.ssd == 37)
        #expect(snapshot.gpu == nil)
        #expect(snapshot.sensors.map(\.key) == ["PMU tdie2", "PMU tdie10", "NAND CH0 temp", "gas gauge battery"])
    }

    @Test func intelPrefersTheDiscreteGPUWhileItIsOn() async {
        let hardware = FakeHardware(["TG0D": 60, "TCGC": 45])
        let sampler = sampler(hardware, "Intel(R) Core(TM) i9")
        #expect(await sampler.snapshot().gpu == 60)
        hardware.set(["TG0D": 0])
        #expect(await sampler.snapshot().gpu == 45)
    }

    // MARK: Recovery

    @Test func reconnectsWithinTheSampleAfterSleep() async {
        let hardware = FakeHardware(Self.m4)
        let sampler = sampler(hardware)
        _ = await sampler.snapshot()
        hardware.isStale = true
        hardware.hid = [("PMU tdie1", 30)]
        #expect(await sampler.snapshot().cpu == 51) // not the cooler HID value
        #expect(hardware.connects == 2)
    }

    @Test func recoversWhenTheSMCComesBackLater() async {
        let hardware = FakeHardware(Self.m4)
        hardware.hasSMC = false
        let sampler = sampler(hardware)
        #expect(await sampler.snapshot().cpu == nil)
        #expect(await sampler.snapshot().cpu == nil)
        hardware.hasSMC = true
        #expect(await sampler.snapshot().cpu == 51)
    }

    @Test func briefSilenceKeepsTheLastValueAndLongSilenceHidesIt() async {
        let hardware = FakeHardware(Self.m4)
        let sampler = sampler(hardware)
        _ = await sampler.snapshot()
        hardware.set(["Tg0H": 0.2, "Tg0L": 0.2, "Tg0G": 0.2]) // idle GPU
        clock.advance(5)
        #expect(await sampler.snapshot().gpu == 46)
        clock.advance(26)
        #expect(await sampler.snapshot().gpu == nil)
        hardware.set(["Tg0H": 50])
        #expect(await sampler.snapshot().gpu == 50)
    }

    @Test func nothingWorksButNothingBreaks() async {
        let hardware = FakeHardware()
        hardware.hasSMC = false
        hardware.ticks = nil
        hardware.memory = nil
        let snapshot = await sampler(hardware, "Apple processor").snapshot()
        #expect(snapshot == Snapshot(date: clock.date))
    }

    // MARK: Fans and host values

    @Test func readsEveryFanIncludingStoppedOnes() async {
        let hardware = FakeHardware(["FNum": 2, "F0Ac": 2150.5, "F1Ac": 0, "F2Ac": 999])
        #expect(await sampler(hardware).snapshot().fans == [2150.5, 0])
    }

    @Test func dropsImpossibleFanSpeeds() async {
        #expect(await sampler(FakeHardware(["FNum": 2, "F0Ac": -1, "F1Ac": 1200])).snapshot().fans == [1200])
        #expect(await sampler(FakeHardware(["FNum": 1])).snapshot().fans.isEmpty)
    }

    @Test func passesOnLoadMemoryAndPressure() async {
        let hardware = FakeHardware()
        hardware.thermal = .serious
        let sampler = sampler(hardware)
        hardware.ticks = CPUTicks(user: 20, system: 5, idle: 75, nice: 0)
        let snapshot = await sampler.snapshot()
        #expect(snapshot.cpuLoad == 0.25)
        #expect(snapshot.memory == 0.5)
        #expect(snapshot.pressure == .serious)
    }
}

struct CPULoadMeterTests {
    @Test func needsTwoSamples() {
        var meter = CPULoadMeter()
        #expect(meter.update(CPUTicks(user: 100, system: 100, idle: 100, nice: 100)) == nil)
        #expect(meter.update(CPUTicks(user: 110, system: 105, idle: 180, nice: 105)) == 0.2)
    }

    @Test func survivesCounterWrap() {
        var meter = CPULoadMeter()
        _ = meter.update(CPUTicks(user: .max - 9, system: 0, idle: .max - 19, nice: 0))
        #expect(meter.update(CPUTicks(user: 15, system: 0, idle: 55, nice: 0)) == 0.25)
    }

    @Test func keepsTheLastValueWhenAskedTooSoonOrCountersGoBack() {
        var meter = CPULoadMeter()
        _ = meter.update(CPUTicks())
        #expect(meter.update(CPUTicks(user: 50, idle: 50)) == 0.5)
        #expect(meter.update(CPUTicks(user: 53, idle: 50)) == 0.5)
        #expect(meter.update(CPUTicks(user: 10, idle: 10)) == 0.5)
        #expect(meter.update(CPUTicks(user: 110, idle: 10)) == 1)
    }
}
