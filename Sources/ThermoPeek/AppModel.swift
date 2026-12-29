import Foundation
import Observation
import ThermoPeekCore

/// What the panel shows. Lives on the main actor; the sampling happens elsewhere.
@MainActor @Observable
final class AppModel {
    enum Page { case readings, settings }

    let settings: AppSettings
    let notifier: Notifier
    let loginItem: LoginItem

    var page = Page.readings
    /// Nil until the first reading arrives.
    private(set) var snapshot: Snapshot?
    private(set) var history = History()
    /// Metrics that have had a value since launch. Some chips stop reporting an idle GPU; its row then
    /// stays with a dash. A metric that never had a value stays hidden.
    private(set) var reported: Set<Metric> = []

    init(settings: AppSettings, notifier: Notifier? = nil, loginItem: LoginItem? = nil) {
        self.settings = settings
        self.notifier = notifier ?? Notifier()
        self.loginItem = loginItem ?? LoginItem()
    }

    var strings: Strings { settings.language.strings }

    func receive(_ snapshot: Snapshot) {
        self.snapshot = snapshot
        if let cpu = snapshot.cpu { history.append(cpu, at: snapshot.date) }
        let new = Metric.allCases.filter { !reported.contains($0) && snapshot.value(for: $0) != nil }
        if !new.isEmpty { reported.formUnion(new) }
    }

    func value(_ metric: Metric) -> Double? { snapshot?.value(for: metric) }

    /// Rows under the header.
    var rows: [Metric] { Metric.allCases.filter { $0 != .cpu && reported.contains($0) } }

    /// What the menu bar shows, in a fixed order.
    var visiblePins: [Metric] { Metric.allCases.filter { settings.pins.contains($0) && reported.contains($0) } }

    func isPinned(_ metric: Metric) -> Bool { settings.pins.contains(metric) }

    /// Only visible pins count: the user could not remove one that this Mac never shows.
    var canPinMore: Bool { visiblePins.count < AppSettings.maximumPins }

    func togglePin(_ metric: Metric) {
        var pins = settings.pins
        if pins.remove(metric) == nil {
            guard canPinMore else { return }
            if pins.count >= AppSettings.maximumPins { pins.formIntersection(reported) }
            pins.insert(metric)
        }
        settings.pins = pins
        settings.hasUsedPin = true
    }
}
