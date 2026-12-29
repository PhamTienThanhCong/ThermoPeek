import AppKit
import ThermoPeekCore

/// Draws the menu bar item. One image instead of a title: it gives exact control of baselines and
/// widths, and as a template image macOS tints it like every other menu bar icon.
@MainActor
enum MenuBarImage {
    private static let height: CGFloat = 18
    private static let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    private static let labelFont = NSFont.systemFont(ofSize: 9, weight: .semibold)
    /// Room beside a value for its pill. Kept when there is no pill, so that nothing moves.
    private static let inset: CGFloat = 3
    private static let glyphGap: CGFloat = 2
    private static let labelGap: CGFloat = 2
    private static let itemGap: CGFloat = 7

    static func make(_ content: MenuBarContent) -> NSImage {
        let glyphAlert = content.glyph.flatMap { $0 >= .hot ? $0 : nil }
        let hasColour = glyphAlert != nil || content.items.contains { $0.alert != nil }
        // Black in a template means "the menu bar's own text colour".
        let ink: NSColor = hasColour ? .labelColor : .black
        let quietInk = ink.withAlphaComponent(hasColour ? 0.65 : 0.75)
        let baseline = ((height - valueFont.capHeight) / 2).rounded()
        var steps: [() -> Void] = []
        var x: CGFloat = 0

        /// A hot value sits on a pill: coloured digits alone get lost over a see-through menu bar.
        func pill(_ level: HeatLevel?, from start: CGFloat, to end: CGFloat) {
            guard let level else { return }
            let shape = NSBezierPath(roundedRect: NSRect(x: start, y: 0.5, width: end - start, height: height - 1), xRadius: 5, yRadius: 5)
            steps.insert({ level.pill.setFill(); shape.fill() }, at: 0)
        }

        if let level = content.glyph, let symbol = symbol(level, color: glyphAlert == nil ? ink : HeatLevel.pillInk) {
            let size = symbol.size, start = x
            steps.append { symbol.draw(in: NSRect(x: start + inset, y: (height - size.height) / 2, width: size.width, height: size.height)) }
            x += inset + size.width
            if content.items.isEmpty {
                x += inset
                pill(glyphAlert, from: start, to: x)
            }
        }
        for (index, item) in content.items.enumerated() {
            if index > 0 { x += itemGap }
            if let label = item.label {
                let text = NSAttributedString(string: label, attributes: [.font: labelFont, .foregroundColor: quietInk])
                let start = x
                steps.append { draw(text, x: start, baseline: baseline, font: labelFont) }
                x += text.size().width + labelGap
            }
            let start = item.label == nil ? 0 : x
            x += item.label == nil ? glyphGap : inset
            let color = item.alert == nil ? ink : HeatLevel.pillInk
            let text = NSAttributedString(string: item.text ?? "–", attributes: [.font: valueFont, .foregroundColor: color])
            let width = max(text.size().width, NSAttributedString(string: item.room, attributes: [.font: valueFont]).size().width)
            // Right-aligned, so that units stay put; centred where there is a shape around it or no digit at all.
            let slack = (width - text.size().width) * (item.alert == nil && item.text != nil ? 1 : 0.5)
            let left = x + slack
            steps.append { draw(text, x: left, baseline: baseline, font: valueFont) }
            x += width + inset
            pill(item.alert, from: start, to: x)
        }

        let image = NSImage(size: NSSize(width: ceil(x), height: height), flipped: false) { _ in
            for step in steps { step() }
            return true
        }
        image.isTemplate = !hasColour
        // Dynamic colours must be resolved each time it is drawn: the menu bar changes with the wallpaper.
        image.cacheMode = .never
        return image
    }

    private static func draw(_ text: NSAttributedString, x: CGFloat, baseline: CGFloat, font: NSFont) {
        text.draw(at: NSPoint(x: x, y: baseline + font.descender))
    }

    private static func symbol(_ level: HeatLevel, color: NSColor) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            .applying(.init(paletteColors: [color]))
        return NSImage(systemSymbolName: level.symbol, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
    }
}
