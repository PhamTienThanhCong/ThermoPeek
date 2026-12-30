import Foundation
import Observation
import ThermoPeekCore

/// Where the choices are kept: UserDefaults in the app, memory in the tests.
protocol SettingsStore: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: SettingsStore {}

/// The user's choices. Every stored value is checked on load, so a damaged or outdated one falls back
/// to its default instead of breaking the app.
@MainActor @Observable
final class AppSettings {
    /// A wider menu bar item can vanish behind the notch, and with it the only way to unpin.
    static let maximumPins = 3

    var pins: Set<Metric> { didSet { save(Metric.allCases.filter(pins.contains).map(\.rawValue), .pins) } }
    var unit: TemperatureUnit { didSet { save(unit.rawValue, .unit) } }
    var alertEnabled: Bool { didSet { save(alertEnabled, .alertEnabled) } }
    var language: LanguageChoice { didSet { save(language.rawValue, .language) } }
    /// The hint about pinning disappears once the user has got the idea.
    var hasUsedPin: Bool { didSet { save(hasUsedPin, .hasUsedPin) } }
    /// False only on the very first launch.
    var hasLaunched: Bool { didSet { save(hasLaunched, .hasLaunched) } }

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private let defaults: (any SettingsStore)?

    private enum Key: String {
        case pins, unit, alertEnabled, language, hasUsedPin, hasLaunched
    }

    /// Pass nil to keep everything in memory.
    init(defaults: (any SettingsStore)?) {
        self.defaults = defaults
        func stored<T>(_ key: Key, as type: T.Type = T.self) -> T? { defaults?.object(forKey: key.rawValue) as? T }

        if let names = stored(.pins, as: [String].self) {
            let known = names.compactMap(Metric.init(rawValue:))
            // An empty list is a real choice (icon only); a list of unknown names is not.
            pins = known.isEmpty && !names.isEmpty ? [.cpu] : known.reduce(into: []) { kept, metric in
                if kept.count < Self.maximumPins { kept.insert(metric) }
            }
        } else {
            pins = [.cpu]
        }
        unit = stored(.unit).flatMap(TemperatureUnit.init(rawValue:)) ?? .celsius
        alertEnabled = stored(.alertEnabled) ?? false
        language = stored(.language).flatMap(LanguageChoice.init(rawValue:)) ?? .english
        hasUsedPin = stored(.hasUsedPin) ?? false
        hasLaunched = stored(.hasLaunched) ?? false
    }

    private func save(_ value: Any, _ key: Key) {
        defaults?.set(value, forKey: key.rawValue)
        onChange?()
    }
}
