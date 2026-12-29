import Foundation
import Testing
@testable import ThermoPeekCore

private func at(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_000_000 + seconds) }

struct HistoryTests {
    private func filled(_ times: [TimeInterval], window: TimeInterval = 60) -> History {
        var history = History(window: window)
        for time in times { history.append(time, at: at(time)) }
        return history
    }

    @Test func keepsTheWindowIncludingItsEdge() {
        #expect(filled([0, 30, 60]).points.map(\.value) == [0, 30, 60])
        #expect(filled([0, 30, 61]).points.map(\.value) == [30, 61])
    }

    @Test func startsOverAfterALongSleep() {
        #expect(filled([0, 5, 10, 5000]).points.map(\.value) == [5000])
    }

    @Test func staysInOrderWhenTheClockIsSetBack() {
        #expect(filled([0, 5, 10, 7]).points.map(\.value) == [0, 5, 7])
        #expect(filled([0, 5, 10, -3600, -3595]).points.map(\.value) == [-3600, -3595])
    }

    @Test func ignoresNaN() {
        var history = History()
        history.append(.nan, at: at(0))
        #expect(history.points.isEmpty)
    }
}

struct AlertPolicyTests {
    /// Feeds one reading every 2 s, like the app, and returns the times it fired.
    private func run(
        _ policy: inout AlertPolicy, from start: TimeInterval = 0, _ readings: [Double?]
    ) -> [TimeInterval] {
        readings.enumerated().compactMap { index, celsius in
            let time = start + Double(index) * 2
            return policy.shouldNotify(celsius: celsius, at: at(time)) ? time : nil
        }
    }

    private func run(_ readings: [Double?]) -> [TimeInterval] {
        var policy = AlertPolicy(threshold: 95)
        return run(&policy, readings)
    }

    private func repeating(_ pattern: [Double], seconds: Int) -> [Double] {
        (0..<seconds / 2).map { pattern[$0 % pattern.count] }
    }

    @Test func firesOnceAfterSustain() {
        #expect(run([95, 99, 95, 99, 95, 99] + repeating([99], seconds: 3600)) == [10]) // the threshold itself counts
    }

    @Test func comparesTheShownNumber() {
        #expect(run(repeating([94.6], seconds: 60)) == [10]) // shown as 95
        #expect(run(repeating([94.4], seconds: 60)).isEmpty)
    }

    // MARK: Noise

    /// Each of these is hot on average for an hour, with samples below the threshold at least every 10 s.
    @Test(arguments: [
        [97, 97, 97, 97, 94.4], [97, 97, 97, 97, 91],
        [101.5, 93.7, 98, 92.7], // neighbouring samples seen on an M4 under full load
        [100, 92], [99.5, 91.5],
    ])
    func briefDipsDoNotResetTheTimer(pattern: [Double]) throws {
        let fired = run(repeating(pattern, seconds: 3600))
        #expect(fired.count == 1)
        #expect(try #require(fired.first) <= 12)
    }

    @Test(arguments: [[92, 84], [96, 90], [97, 91, 91]] as [[Double]])
    func noiseBelowTheThresholdOnAverageStaysQuiet(pattern: [Double]) {
        #expect(run(repeating(pattern, seconds: 3600)).isEmpty)
    }

    /// 6 s, from any starting point and to any height.
    @Test(arguments: [50, 80, 90, 94] as [Double], [96, 104, 112] as [Double])
    func shortSpikesStayQuiet(before: Double, spike: Double) {
        let calm = repeating([before], seconds: 30)
        #expect(run(calm + [spike, spike, spike, spike] + calm).isEmpty)
    }

    // MARK: Repeating

    @Test func coolingALittleOrForOneSampleDoesNotRearm() {
        let hot = repeating([97], seconds: 600)
        #expect(run(hot + repeating([92], seconds: 60) + hot) == [10])
        #expect(run(hot + [85] + hot) == [10])
    }

    @Test func firesAgainAfterCoolingAndCooldown() {
        var policy = AlertPolicy(threshold: 95, cooldown: 60)
        #expect(run(&policy, repeating([97], seconds: 20) + repeating([80], seconds: 20) + repeating([97], seconds: 60)) == [10, 70])
    }

    // MARK: Missing readings, sleep and clock changes

    @Test func missingReadingsNeitherFireNorReset() {
        #expect(run([97, nil, 97, nil, nil, 97]) == [10])
        #expect(run([97, 97, 97, 97, 97, nil, 97]) == [12])
        #expect(run([97] + Array(repeating: nil, count: 9) + [97]).isEmpty) // silent for 20 s: unknown, so start over
        #expect(run([.nan, nil]).isEmpty)
    }

    @Test func sleepDoesNotCountAsStayingHot() {
        var policy = AlertPolicy(threshold: 95)
        #expect(run(&policy, [97, 97]).isEmpty)
        #expect(run(&policy, from: 3600, [97, 97, 97, 97, 97, 97]) == [3610])
    }

    @Test func clockSetBackNeitherFiresNorBlocksForever() {
        var policy = AlertPolicy(threshold: 95, cooldown: 60)
        #expect(run(&policy, repeating([97], seconds: 12)) == [10])
        #expect(run(&policy, from: -86_400, [80] + repeating([97], seconds: 120)) == [-86_340])
    }
}

struct FormattingTests {
    private let english = Locale(identifier: "en_US"), vietnamese = Locale(identifier: "vi_VN")

    @Test func temperatures() {
        #expect(Formatting.temperature(52.4) == "52°")
        #expect(Formatting.temperature(52.5) == "53°")
        #expect(Formatting.temperature(52, unit: .fahrenheit) == "126°")
        #expect(Formatting.temperature(-0.3) == "0°")
    }

    @Test func percentages() {
        #expect(Formatting.percent(0.184) == "18%")
        #expect(Formatting.percent(1) == "100%")
    }

    @Test func fanSpeeds() {
        #expect(Formatting.rpm(2150, locale: english) == "2,150 rpm")
        #expect(Formatting.rpm(2150, locale: vietnamese) == "2.150 rpm")
        #expect(Formatting.rpm(0, locale: english) == "0 rpm")
    }

    @Test func picksTheStyleForTheMetric() {
        #expect(Formatting.value(52, for: .gpu, unit: .fahrenheit) == "126°")
        #expect(Formatting.value(0.62, for: .memory) == "62%")
        #expect(Formatting.value(2150, for: .fan, locale: english) == "2,150 rpm")
    }

    @Test func brokenNumbersDoNotCrash() {
        #expect(Formatting.temperature(.nan) == "0°")
        #expect(Formatting.rpm(.infinity, locale: english) == "0 rpm")
    }
}
