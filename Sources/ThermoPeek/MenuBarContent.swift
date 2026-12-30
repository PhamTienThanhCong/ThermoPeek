import Foundation
import ThermoPeekCore

/// Everything the menu bar shows, as plain values: compare two of these to know if anything changed.
struct MenuBarContent: Equatable {
    struct Item: Equatable {
        let metric: Metric
        /// Nil when the thermometer already says what the number is.
        var label: String?
        /// Nil when the sensor is silent right now.
        var text: String?
        /// Text to keep room for, so that neighbours do not move when 9% becomes 10%.
        var room: String
        /// Set only when the value deserves a colour.
        var alert: HeatLevel?
    }

    var items: [Item]
    /// The thermometer, when shown. It fills up with the heat.
    var glyph: HeatLevel?
    /// Tooltip and VoiceOver text.
    var description: String

    /// `previous` is what the menu bar shows now.
    @MainActor
    init(model: AppModel, previous: MenuBarContent? = nil) {
        let strings = model.strings, unit = model.settings.unit, pins = model.visiblePins
        let onlyCPU = pins == [.cpu]

        items = pins.map { metric in
            let value = model.value(metric)
            let text = value.map { Display.menuBar(metric, $0, unit: unit) }
            let usual = metric.kind == .rpm ? 4 : metric.kind == .temperature && unit == .fahrenheit ? 3 : 2
            // A value that has reached 100 keeps the wider space until it is clearly below again.
            let shown = text.flatMap { Int($0.filter(\.isNumber)) }
            let before = previous?.items.first { $0.metric == metric }?.room.filter(\.isNumber).count ?? 0
            let digits = max(usual, shown.map { String($0).count } ?? 0, shown ?? 100 >= 95 ? before : 0)
            let suffix = metric.kind == .temperature ? "°" : metric.kind == .percent ? "%" : ""
            let level = value.flatMap { HeatLevel(metric, $0) }
            return Item(
                metric: metric, label: onlyCPU ? nil : strings.name(metric).short, text: text,
                room: String(repeating: "0", count: digits) + suffix, alert: level.flatMap { $0 >= .hot ? $0 : nil })
        }
        if onlyCPU || pins.isEmpty {
            glyph = model.value(.cpu).map { HeatLevel(celsius: $0) } ?? .warm
        }

        // With nothing pinned the thermometer stands for the CPU, so it also speaks for it.
        let spoken = pins.isEmpty ? [.cpu].filter(model.reported.contains) : pins
        let lines = spoken.map { metric in
            let title = strings.name(metric).title
            guard let value = model.value(metric) else { return strings.pair(title, strings.noReading) }
            let text = "\(title) \(Display.panel(metric, value, unit: unit, strings: strings))"
            return HeatLevel(metric, value).map { "\(text), \(strings.level($0, of: metric))" } ?? text
        }
        description = (["ThermoPeek"] + lines + [strings.openPanel]).joined(separator: "\n")
    }
}
