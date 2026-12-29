import Foundation
import ThermoPeekCore

/// Numbers as the user sees them, on top of the core's rounding.
enum Display {
    static func temperature(_ celsius: Double, unit: TemperatureUnit, withUnit: Bool = false) -> String {
        Formatting.temperature(celsius, unit: unit) + (withUnit ? (unit == .celsius ? "C" : "F") : "")
    }

    static func panel(_ metric: Metric, _ value: Double, unit: TemperatureUnit, strings: Strings) -> String {
        guard metric.kind == .rpm else { return Formatting.value(value, for: metric, unit: unit) }
        guard value >= 1 else { return strings.fanStopped }
        return Formatting.rpm(value, locale: strings.locale).replacingOccurrences(of: "rpm", with: strings.rpm)
    }

    /// Shorter than in the panel; the label next to it says what it is.
    static func menuBar(_ metric: Metric, _ value: Double, unit: TemperatureUnit) -> String {
        let text = Formatting.value(value, for: metric, unit: unit)
        return metric.kind == .rpm ? text.filter(\.isNumber) : text
    }
}
