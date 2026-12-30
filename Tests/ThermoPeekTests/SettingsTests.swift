import Foundation
import Testing
import ThermoPeekCore
@testable import ThermoPeek

@MainActor
@Suite struct SettingsTests {
    private func expectDefaults(_ settings: AppSettings, _ comment: Comment? = nil) {
        #expect(settings.pins == [.cpu], comment)
        #expect(settings.unit == .celsius, comment)
        #expect(settings.alertEnabled == false, comment)
        #expect(settings.language == .english, comment)
        #expect(settings.hasUsedPin == false, comment)
        #expect(settings.hasLaunched == false, comment)
    }

    @Test func startsWithDefaults() { expectDefaults(AppSettings(defaults: MemoryStore())) }

    @Test func survivesRestart() {
        let store = MemoryStore()
        let settings = AppSettings(defaults: store)
        settings.pins = [.gpu, .fan]
        settings.unit = .fahrenheit
        settings.alertEnabled = true
        settings.language = .vietnamese
        settings.hasUsedPin = true
        settings.hasLaunched = true

        let restarted = AppSettings(defaults: store)
        #expect(restarted.pins == [.gpu, .fan])
        #expect(restarted.unit == .fahrenheit)
        #expect(restarted.alertEnabled)
        #expect(restarted.language == .vietnamese)
        #expect(restarted.hasUsedPin)
        #expect(restarted.hasLaunched)
    }

    @Test func damagedValuesFallBackToDefaults() {
        let damaged: [[String: Any]] = [
            ["pins": "cpu", "unit": 7, "alertEnabled": "yes", "language": ["x"], "hasUsedPin": "no", "hasLaunched": Data()],
            ["pins": ["nope"], "unit": "kelvin", "alertEnabled": [true], "language": "fr"],
            ["pins": [1, 2], "unit": Date(), "alertEnabled": 2, "language": 3],
        ]
        for values in damaged { expectDefaults(AppSettings(defaults: MemoryStore(values)), "\(values)") }
    }

    /// Earlier versions stored these.
    @Test func removedSettingsAreIgnored() {
        expectDefaults(AppSettings(defaults: MemoryStore(["refresh": 5, "alertThreshold": 80.0])))
    }

    @Test func noPinsIsARealChoice() {
        #expect(AppSettings(defaults: MemoryStore(["pins": [String]()])).pins.isEmpty)
    }

    @Test func storedListOfFiveKeepsTheFirstThree() {
        let store = MemoryStore(["pins": ["memory", "gpu", "cpu", "ssd", "fan"]])
        #expect(AppSettings(defaults: store).pins == [.memory, .gpu, .cpu])
    }

    @Test func unknownAndRepeatedPinsDoNotCount() {
        let store = MemoryStore(["pins": ["nope", "fan", "fan", "gpu", "ssd", "cpu"]])
        #expect(AppSettings(defaults: store).pins == [.fan, .gpu, .ssd])
    }
}
