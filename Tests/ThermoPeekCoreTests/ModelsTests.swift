import Testing
@testable import ThermoPeekCore

@Test func heatLevelBoundaries() {
    #expect(HeatLevel(celsius: 59) == .cool)
    #expect(HeatLevel(celsius: 60) == .warm)
    #expect(HeatLevel(celsius: 80) == .hot)
    #expect(HeatLevel(celsius: 95) == .critical)
    #expect(HeatLevel(celsius: 41, metric: .battery) == .hot)
}

/// The word next to a temperature must fit the rounded number beside it.
@Test(arguments: [
    (59.4, .cool), (59.5, .warm), (79.4, .warm), (79.6, .hot), (94.4, .hot), (94.6, .critical),
] as [(Double, HeatLevel)])
func heatLevelAgreesWithTheShownNumber(celsius: Double, level: HeatLevel) {
    #expect(HeatLevel(celsius: celsius) == level)
}
