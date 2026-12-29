import Foundation

/// Fixed-size history of one metric for the sparkline. Points are always in time order.
public struct History: Sendable, Equatable {
    public struct Point: Sendable, Equatable { public let date: Date; public let value: Double }
    public private(set) var points: [Point] = []
    /// Seconds of history to keep.
    public let window: TimeInterval
    public init(window: TimeInterval = 600) { self.window = window }

    public mutating func append(_ value: Double, at date: Date) {
        guard value.isFinite else { return }
        // When the clock is set back, later points would stay out of order until it catches up again.
        while let last = points.last, last.date >= date { points.removeLast() }
        points.append(Point(date: date, value: value))
        // Trimming by date also empties the history after a long sleep.
        if let firstKept = points.firstIndex(where: { date.timeIntervalSince($0.date) <= window }), firstKept > 0 {
            points.removeFirst(firstKept)
        }
    }
}

/// Decides when to notify. Fires once when the CPU has been hot for `sustain` seconds, then stays quiet
/// until it has cooled by `hysteresis` degrees and `cooldown` has passed.
///
/// Readings under load jump by several degrees from one sample to the next, so single samples do not
/// decide. A hot spell starts with a reading at or above `threshold` and lasts for as long as the average
/// of the past `sustain` seconds stays there: brief dips do not end it. Only a hot reading can fire, so a
/// spike shorter than `sustain` stays quiet however high it is. Cooling is judged by the same average.
/// All comparisons use whole degrees, like the number on screen.
public struct AlertPolicy: Sendable, Equatable {
    public var threshold: Double
    public var sustain: TimeInterval
    public var hysteresis: Double
    public var cooldown: TimeInterval

    /// Readings of the past `sustain` seconds.
    private var recent: [History.Point] = []
    private var hotSince: Date?
    private var firedAt: Date?
    private var hasCooled = false

    public init(threshold: Double, sustain: TimeInterval = 10, hysteresis: Double = 5, cooldown: TimeInterval = 300) {
        self.threshold = threshold
        self.sustain = sustain
        self.hysteresis = hysteresis
        self.cooldown = cooldown
    }

    public mutating func shouldNotify(celsius: Double?, at date: Date) -> Bool {
        // A missing reading says nothing about the heat. If they go on, the gap check below applies.
        guard let celsius, celsius.isFinite else { return false }

        // After sleep, a stall or a clock change we cannot claim the CPU "stayed" hot in between.
        if let last = recent.last?.date, date < last || date.timeIntervalSince(last) > max(sustain, 15) {
            recent = []
            hotSince = nil
        }
        // A clock set back must not stretch the cooldown.
        if let fired = firedAt, fired > date { firedAt = date }

        recent.append(History.Point(date: date, value: celsius))
        recent.removeAll { date.timeIntervalSince($0.date) > sustain }

        let isHot = celsius.rounded() >= threshold
        if let since = hotSince, average(since: since).rounded() < threshold { hotSince = nil }
        if hotSince == nil, isHot { hotSince = date }
        if average(since: .distantPast).rounded() <= threshold - hysteresis { hasCooled = true }

        guard isHot, let since = hotSince, date.timeIntervalSince(since) >= sustain else { return false }
        if let fired = firedAt, !hasCooled || date.timeIntervalSince(fired) < cooldown { return false }
        firedAt = date
        hasCooled = false
        return true
    }

    /// Weighted by time, with straight lines between readings, so that uneven sampling does not matter.
    private func average(since start: Date) -> Double {
        let points = recent.filter { $0.date >= start }
        guard let first = points.first, let last = points.last, last.date > first.date else {
            return points.last?.value ?? -.infinity
        }
        let area = zip(points, points.dropFirst()).reduce(0) { sum, pair in
            sum + (pair.0.value + pair.1.value) / 2 * pair.1.date.timeIntervalSince(pair.0.date)
        }
        return area / last.date.timeIntervalSince(first.date)
    }
}
