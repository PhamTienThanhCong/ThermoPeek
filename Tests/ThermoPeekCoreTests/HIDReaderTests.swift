import Testing
@testable import ThermoPeekCore

private final class FakeHIDSession: HIDSession {
    let names = ["PMU tdie1", "PMU tdie2", "NAND CH0 temp"]
    var values: [Double?] = [50, 52, 37]
    func celsius(at index: Int) -> Double? { values[index] }
}

struct HIDReaderTests {
    @Test func reopensAfterTheSessionGoesStale() {
        var opened: [FakeHIDSession] = []
        let reader = HIDReader {
            opened.append(FakeHIDSession())
            return opened.last
        }
        #expect(opened.isEmpty) // opening takes 10 ms and most Macs never need it
        #expect(reader.temperatures(prefixes: ["PMU tdie"]).map(\.celsius) == [50, 52])
        opened[0].values = [nil, nil, nil] // what a dead session looks like
        #expect(reader.temperatures(prefixes: ["PMU tdie"]).isEmpty)
        #expect(reader.temperatures(prefixes: ["PMU tdie"]).map(\.celsius) == [50, 52])
        #expect(opened.count == 2)
    }

    @Test func keepsAWorkingSession() {
        var opened = 0
        let session = FakeHIDSession()
        let reader = HIDReader {
            opened += 1
            return session
        }
        session.values[0] = nil // one silent sensor
        #expect(reader.temperatures(prefixes: ["PMU tdie"]).map(\.name) == ["PMU tdie2"])
        #expect(reader.temperatures(prefixes: ["gas gauge"]).isEmpty) // no such sensor on this Mac
        #expect(reader.temperatures(prefixes: ["NAND"]).map(\.celsius) == [37])
        #expect(opened == 1)
    }

    @Test func triesAgainWhenOpeningFails() {
        var attempts = 0
        let reader = HIDReader {
            attempts += 1
            return attempts > 1 ? FakeHIDSession() : nil
        }
        #expect(reader.temperatures(prefixes: ["NAND"]).isEmpty)
        #expect(reader.temperatures(prefixes: ["NAND"]).count == 1)
    }
}
