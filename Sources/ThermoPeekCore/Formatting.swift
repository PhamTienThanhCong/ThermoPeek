import Foundation

/// Short strings for the menu bar and the panel: "52°", "18%", "2,150 rpm".
public enum Formatting {
    /// Rounded, in the chosen unit, without a unit letter: "52°".
    public static func temperature(_ celsius: Double, unit: TemperatureUnit = .celsius) -> String {
        "\(whole(unit.convert(celsius)))°"
    }

    /// `fraction` is 0...1: 0.18 gives "18%", or "18 %" in a language that puts a space there.
    public static func percent(_ fraction: Double, locale: Locale? = nil) -> String {
        let percent = whole(fraction * 100)
        guard let locale else { return "\(percent)%" }
        return (Double(percent) / 100).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// The locale sets the thousands separator: "2,150 rpm" in English, "2.150 rpm" in Vietnamese.
    public static func rpm(_ rpm: Double, locale: Locale = .current) -> String {
        "\(whole(rpm).formatted(.number.locale(locale))) rpm"
    }

    /// Any metric value as returned by `Snapshot.value(for:)`.
    public static func value(
        _ value: Double, for metric: Metric, unit: TemperatureUnit = .celsius, locale: Locale = .current
    ) -> String {
        switch metric.kind {
        case .temperature: return temperature(value, unit: unit)
        case .percent: return percent(value)
        case .rpm: return rpm(value, locale: locale)
        }
    }

    /// `Int(_:)` traps on NaN and on huge values, and a broken sensor must not crash the app.
    private static func whole(_ value: Double) -> Int { Int(exactly: value.rounded()) ?? 0 }
}
