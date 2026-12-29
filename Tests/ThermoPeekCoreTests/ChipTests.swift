import Testing
@testable import ThermoPeekCore

struct ChipTests {
    @Test(arguments: [
        ("Apple M1", .m(generation: 1, scaled: false)),
        ("Apple M1 Ultra", .m(generation: 1, scaled: true)),
        ("Apple M2 Pro", .m(generation: 2, scaled: true)),
        ("Apple M3", .m(generation: 3, scaled: false)),
        ("Apple M3 Max", .m(generation: 3, scaled: true)),
        ("Apple M4", .m(generation: 4, scaled: false)),
        ("Apple M4 Pro", .m(generation: 4, scaled: true)),
        ("Apple M5", .m(generation: 5, scaled: false)),
        ("Apple M10", .m(generation: 10, scaled: false)), // not an M1
        ("Apple A18 Pro", .a18Pro),
        ("Intel(R) Core(TM) i7-9750H CPU @ 2.60GHz", .intel),
        ("Intel(R) Xeon(R) W-2140B CPU @ 3.20GHz", .intel),
        ("Apple processor", .unknown), // virtual machine
        ("", .unknown),
    ] as [(String, Chip)])
    func recognises(brand: String, chip: Chip) {
        #expect(Chip(brand: brand) == chip)
    }

    @Test(arguments: [
        ("Apple M1", "M1"), ("Apple M1 Max", "M1"), ("Apple M2", "M2"), ("Apple M2 Ultra", "M2"),
        ("Apple M3", "M3"), ("Apple M3 Pro", "M3 Pro/Max"), ("Apple M4", "M4"), ("Apple M4 Max", "M4 Pro/Max"),
        ("Apple M5 Pro", "M5"), ("Apple M6", "M6"), ("Apple A18 Pro", "A18 Pro"), ("Intel(R) Core(TM) i5", "Intel cores"),
    ])
    func picksTheCPUTable(brand: String, table: String) {
        guard case .keys(let name, _, _)? = Chip(brand: brand).sources(for: .cpu).first else {
            Issue.record("no table for \(brand)")
            return
        }
        #expect(name == table)
    }

    @Test func unknownAppleChipsStartWithKeySearch() {
        #expect(Chip(brand: "Apple M9 Pro").sources(for: .cpu).first == .prefixes(["Tp", "Te"]))
        #expect(Chip(brand: "Apple M9 Pro").sources(for: .gpu).first == .prefixes(["Tg"]))
    }

    @Test func intelNeverSearchesAppleKeys() {
        // Tp0P is a power supply on Intel.
        for group in SensorReader.groups {
            #expect(!Chip.intel.sources(for: group).contains { if case .prefixes = $0 { return true } else { return false } })
        }
    }

    /// The first or third key of a group of three is an offset or a peak, not the core.
    @Test func m4TablesHoldOnlyMiddleKeys() {
        // Tp*/Te* keys of the Mac16,12 this was written on, and of an M4 Pro (exelban/stats#2249).
        let base = ["Tp00 Tp01 Tp02", "Tp04 Tp05 Tp06", "Tp08 Tp09 Tp0A", "Tp0C Tp0D Tp0E", "Tp0U Tp0V Tp0W",
                    "Tp0X Tp0Y Tp0Z", "Tp0a Tp0b Tp0c", "Tp0d Tp0e Tp0f",
                    "Te04 Te05 Te06", "Te08 Te09 Te0A", "Te0G Te0H Te0I", "Te0R Te0S Te0T"]
        let pro = ["Tp00 Tp01 Tp02", "Tp04 Tp05 Tp06", "Tp08 Tp09 Tp0A", "Tp0C Tp0D Tp0E", "Tp0G Tp0H Tp0I",
                   "Tp0K Tp0L Tp0M", "Tp0O Tp0P Tp0Q", "Tp0S Tp0T Tp0U", "Tp0W Tp0X Tp0Y", "Tp0a Tp0b Tp0c",
                   "Tp0d Tp0e Tp0f", "Tp0g Tp0i Tp0k", "Tp1i Tp1j Tp1k", "Tp1m Tp1n Tp1o", "Tp1q Tp1t Tp1u",
                   "Tp1v Tp1w Tp1x", "Tp1y Tp1z Tp20", "Tp21 Tp22 Tp23", "Tp24 Tp25 Tp26", "Tp27 Tp28 Tp29",
                   "Tp2A Tp2B Tp2C", "Tp2D Tp2E Tp2G", "Tp2I Tp2J Tp2K", "Tp2L Tp2M Tp2N",
                   "Te04 Te05 Te06", "Te0R Te0S Te0T"]
        for (brand, groups) in [("Apple M4", base), ("Apple M4 Pro", pro)] {
            guard case .keys(_, let core, let extra)? = Chip(brand: brand).sources(for: .cpu).first else {
                Issue.record("no table")
                return
            }
            #expect(Set(core + extra) == Set(groups.map { String($0.split(separator: " ")[1]) }))
        }
    }

    @Test func tablesHaveNoMistypedOrRepeatedKeys() {
        let chips: [Chip] = (1...6).flatMap { [.m(generation: $0, scaled: false), .m(generation: $0, scaled: true)] } + [.a18Pro, .intel]
        for chip in chips {
            for source in SensorReader.groups.flatMap({ chip.sources(for: $0) }) {
                guard case .keys(_, let core, let extra) = source else { continue }
                let keys = core + extra
                #expect(!core.isEmpty)
                #expect(Set(keys).count == keys.count, "repeated key in \(source)")
                #expect(keys.allSatisfy { FourCharCode.pack($0) != nil && $0.first == "T" }, "bad key in \(source)")
            }
        }
    }
}
