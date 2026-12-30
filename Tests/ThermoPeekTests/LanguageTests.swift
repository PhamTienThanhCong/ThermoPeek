import SwiftUI
import Testing
import ThermoPeekCore
@testable import ThermoPeek

@Suite struct LanguageTests {
    @Test(arguments: [
        (["fr-FR", "en-FR"], "FR", LanguageChoice.french),
        (["de-AT"], "AT", .german),
        (["it"], nil, .italian),
        (["es-419"], "MX", .spanish),
        (["pt-PT"], "PT", .portuguese),
        (["ja-JP", "en-JP"], "JP", .japanese),
        (["ko-KR"], "KR", .korean),
        (["zh-Hans-CN"], "CN", .chineseSimplified),
        (["zh-Hans-SG"], "SG", .chineseSimplified),
        // Not spoken: the next language counts, and English at the end.
        (["nl-NL", "de-NL"], "NL", .german),
        (["zh-Hant-TW", "ja-TW"], "TW", .japanese),
        (["zh-HK"], "HK", .english),
        (["nl-NL"], "NL", .english),
        ([], nil, .english),
        (["not a language"], nil, .english),
        // English Macs in Vietnam, or with Vietnamese as a second language.
        (["en-US"], "US", .english),
        (["en-VN"], "VN", .vietnamese),
        (["en-US", "vi-US"], "US", .vietnamese),
        (["vi"], nil, .vietnamese),
        // Someone in Vietnam who chose another language gets it.
        (["ko-VN", "en-VN"], "VN", .korean),
    ] as [([String], String?, LanguageChoice)])
    func followsTheMac(preferred: [String], region: String?, expected: LanguageChoice) {
        #expect(LanguageChoice.best(for: preferred, region: region) == expected)
    }

    @Test func explicitChoiceWins() {
        #expect(LanguageChoice.english.strings.quit == "Quit")
        #expect(LanguageChoice.vietnamese.strings.quit == "Thoát")
    }

    /// Catches a copied file where the name or the locale was forgotten.
    @Test func everyLanguageIsItsOwn() {
        let all = LanguageChoice.languages.map(\.strings)
        #expect(Set(all.map(\.languageName)).count == all.count)
        #expect(Set(all.map(\.locale)).count == all.count)
        #expect(Set(all.map(\.alertBody)).count == all.count)
    }

    /// macOS offers the languages in Info.plist, under Language & Region, for this app alone.
    @Test func infoPlistListsEveryLanguage() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/Info.plist")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any]
        let listed = try #require(plist?["CFBundleLocalizations"] as? [String])
        #expect(Set(listed.map { LanguageChoice.best(for: [$0], region: nil) }) == Set(LanguageChoice.languages))
        #expect(listed.count == LanguageChoice.languages.count)
    }

    @Test(arguments: LanguageChoice.languages) func nothingIsMissing(language: LanguageChoice) {
        let strings = language.strings
        for metric in Metric.allCases {
            #expect(strings.names[metric] != nil)
            for level in HeatLevel.allCases { #expect(!strings.level(level, of: metric).isEmpty) }
        }
        for level in HeatLevel.allCases { #expect(strings.levels[level] != nil && strings.advice[level] != nil) }
        #expect(strings.alertTitle("97°C").components(separatedBy: "97°C").count == 2)
        for case let text as String in Mirror(reflecting: strings).children.map(\.value) {
            #expect(!text.isEmpty)
        }
    }

    @Test(arguments: LanguageChoice.languages) func slowdownIsOnlyMentionedWhenHot(language: LanguageChoice) {
        let strings = language.strings
        for pressure in [ThermalPressure.serious, .critical] {
            #expect(strings.summary(level: .cool, pressure: pressure) == strings.advice[.cool])
            #expect(strings.summary(level: .warm, pressure: pressure) == strings.advice[.warm])
            #expect(strings.summary(level: .hot, pressure: pressure) == strings.slowedDown)
            #expect(strings.summary(level: .critical, pressure: pressure) == strings.slowedDown)
        }
        #expect(strings.summary(level: .hot, pressure: .fair) == strings.advice[.hot])
    }

    /// A row has one line. If this fails, find a shorter name or level word.
    @MainActor
    @Test(arguments: LanguageChoice.languages) func rowsFitThePanel(language: LanguageChoice) {
        let settings = AppSettings(defaults: nil)
        settings.language = language
        settings.unit = .fahrenheit
        let model = AppModel(settings: settings)
        model.receive(Snapshot(
            date: Date(), cpu: 100, cpuHottest: 100, gpu: 100, ssd: 100, battery: 100, cpuLoad: 1, memory: 1, fans: [6000, 6000]))
        #expect(model.rows.count == Metric.allCases.count - 1)
        for metric in model.rows {
            let row = NSHostingView(rootView: MetricRow(metric: metric, model: model).fixedSize())
            #expect(row.fittingSize.width <= PanelView.width, "\(model.strings.name(metric).title)")
        }
    }

    @Test func levelsAgreeWithTheName() {
        #expect(Strings.french.level(.critical, of: .ssd) == "Très chaud")
        #expect(Strings.french.level(.critical, of: .battery) == "Très chaude")
    }

    @Test func numbersFollowTheLanguage() {
        func shown(_ metric: Metric, _ value: Double, _ strings: Strings) -> String {
            Display.panel(metric, value, unit: .celsius, strings: strings)
        }
        #expect(shown(.memory, 0.64, .english) == "64%")
        #expect(shown(.memory, 0.64, .german) == "64\u{00A0}%")
        #expect(shown(.memory, .nan, .german) == "0\u{00A0}%")
        #expect(shown(.fan, 4850, .english) == "4,850 rpm")
        #expect(shown(.fan, 4850, .vietnamese) == "4.850 vòng/phút")
    }
}
