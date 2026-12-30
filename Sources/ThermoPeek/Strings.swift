import Foundation
import ThermoPeekCore

/// In the order of the list in Settings: by the language's own name.
enum LanguageChoice: String, CaseIterable {
    case system
    case german, english, spanish, french, italian, portuguese, vietnamese
    case chineseSimplified, japanese, korean

    static let languages = allCases.filter { $0 != .system }

    var strings: Strings {
        switch self {
        case .system: return Self.best(for: Locale.preferredLanguages, region: Locale.current.region?.identifier).strings
        case .german: return .german
        case .english: return .english
        case .spanish: return .spanish
        case .french: return .french
        case .italian: return .italian
        case .portuguese: return .portuguese
        case .vietnamese: return .vietnamese
        case .chineseSimplified: return .chineseSimplified
        case .japanese: return .japanese
        case .korean: return .korean
        }
    }

    /// The first of the user's languages that the app speaks. The script has to match as well:
    /// someone who reads traditional Chinese should not get simplified.
    static func best(for preferred: [String], region: String?) -> LanguageChoice {
        let spoken = preferred.compactMap { identifier in
            let wanted = Locale.Language(identifier: identifier)
            return languages.first {
                let language = $0.strings.locale.language
                return language.languageCode == wanted.languageCode && language.script == wanted.script
            }
        }
        let first = spoken.first ?? .english
        // Many Macs in Vietnam run in English, so there the region and the other languages count as well.
        return first == .english && (region == "VN" || spoken.contains(.vietnamese)) ? .vietnamese : first
    }
}

/// All visible text, with one file per language in `Languages`. A plain struct, so the compiler refuses
/// a language with a missing sentence and the language can change while the app runs.
struct Strings {
    /// In the language itself, for the list in Settings.
    let languageName: String

    struct Name {
        /// Everyday word.
        let title: String
        /// Technical short name, shown quietly beside it.
        var detail: String?
        /// Fits in the menu bar.
        let short: String
        /// Where the usual words do not agree with the name: "Batterie, très chaude" in French.
        var levels: [HeatLevel: String]?
    }

    // Panel
    let cpuTemperature: String
    let levels: [HeatLevel: String]
    let advice: [HeatLevel: String]
    let slowedDown: String
    let reading: String
    let noTemperature: String
    let lastTenMinutes: String
    let hottestCore: String
    let noReading: String
    let names: [Metric: Name]
    let fanStopped: String
    let rpm: String
    let pin: String
    let unpin: String
    let pinLimit: String
    let pinHint: String

    // Menu bar and menus
    let openPanel: String
    let settings: String
    let quit: String
    let back: String

    // Settings
    let unit: String
    let launchAtLogin: String
    let launchNeedsApproval: String
    let launchFailed: String
    let needsBundle: String
    let alert: String
    let alertDenied: String
    let alertUnanswered: String
    let allow: String
    let openSystemSettings: String
    let language: String
    let systemLanguage: String

    // Notification
    let alertTitleFormat: String
    let alertBody: String

    /// Between a name and what is said about it. French puts a space before it, Chinese has a wide one.
    var colon = ": "
    /// For numbers (1,850 in English, 1.850 in Vietnamese), and to recognise the Mac's own language.
    let locale: Locale

    func name(_ metric: Metric) -> Name { names[metric] ?? Name(title: metric.rawValue, short: metric.rawValue) }
    func level(_ level: HeatLevel, of metric: Metric) -> String { names[metric]?.levels?[level] ?? levels[level] ?? "" }
    func pair(_ name: String, _ remark: String) -> String { name + colon + remark }
    func alertTitle(_ temperature: String) -> String { String(format: alertTitleFormat, temperature) }

    /// The one sentence under the big number.
    func summary(level: HeatLevel, pressure: ThermalPressure) -> String {
        // Macs also slow down for other reasons, and "slowing down" beside "Cool" would only puzzle people.
        pressure >= .serious && level >= .hot ? slowedDown : advice[level] ?? ""
    }
}
