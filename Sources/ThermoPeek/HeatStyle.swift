import AppKit
import SwiftUI
import ThermoPeekCore

/// Colour and symbol of a level. The two always travel together with the word or the number, so
/// nothing depends on seeing the colour.
extension HeatLevel {
    /// Nil for loads and fan speeds, which are neither hot nor cold.
    init?(_ metric: Metric, _ value: Double) {
        guard metric.kind == .temperature else { return nil }
        self.init(celsius: value, metric: metric)
    }

    var symbol: String {
        switch self {
        case .cool: return "thermometer.low"
        case .warm: return "thermometer.medium"
        case .hot, .critical: return "thermometer.high"
        }
    }

    /// For words and numbers. Darker on light backgrounds, for at least 4.5:1 contrast.
    var color: Color {
        switch self {
        case .cool: return .accent
        case .warm: return .adaptive(light: 0x946800, dark: 0xF2C94C)
        case .hot: return .adaptive(light: 0xB84300, dark: 0xFF9F45)
        case .critical: return .adaptive(light: 0xC4122B, dark: 0xFF6259)
        }
    }

    /// For the graph. Livelier: a thick line needs less contrast (3:1) than letters do.
    var lineColor: Color {
        switch self {
        case .cool: return .adaptive(light: 0x1391A5, dark: 0x63D2E0)
        case .warm: return .adaptive(light: 0xB87800, dark: 0xF2C94C)
        case .hot: return .adaptive(light: 0xE8590C, dark: 0xFF9F45)
        case .critical: return .adaptive(light: 0xE03131, dark: 0xFF6259)
        }
    }

    /// Behind a hot value in the menu bar, the same on light and dark ones.
    var pill: NSColor { NSColor(hex: self == .critical ? 0xFF6259 : 0xFF9F45) }
    static let pillInk = NSColor(hex: 0x1E1E1E)
}

extension Color {
    /// The app's own teal.
    static let accent = adaptive(light: 0x0B6E7F, dark: 0x63D2E0)
    /// Small grey text. The system's secondary grey is only 3.9:1 on white.
    static let quiet = adaptive(light: 0x6B6B6B, dark: 0xA3A3A3)

    static func adaptive(light: Int, dark: Int) -> Color { Color(nsColor: .adaptive(light: light, dark: dark)) }
}

extension NSColor {
    static func adaptive(light: Int, dark: Int) -> NSColor {
        NSColor(name: nil) { appearance in
            let name = appearance.bestMatch(from: [.aqua, .darkAqua, .vibrantLight, .vibrantDark])
            return NSColor(hex: name == .darkAqua || name == .vibrantDark ? dark : light)
        }
    }

    convenience init(hex: Int) {
        self.init(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
