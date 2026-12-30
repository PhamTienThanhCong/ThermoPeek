import SwiftUI
import ThermoPeekCore

struct MetricRow: View {
    /// Space to the right of the pin's own box, so the pin glyph optically meets the margin.
    static let pinInset: CGFloat = -5

    let metric: Metric
    let model: AppModel

    var body: some View {
        let strings = model.strings, name = strings.name(metric), value = model.value(metric)
        let level = value.flatMap { HeatLevel(metric, $0) }.flatMap { $0 >= .hot ? $0 : nil }
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Label {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(name.title)
                        if let detail = name.detail { Text(detail).font(.subheadline).foregroundStyle(Color.quiet) }
                    }
                } icon: {
                    Image(systemName: metric.symbol).foregroundStyle(.secondary)
                }
                .labelStyle(RowLabelStyle())
                Spacer(minLength: 0)
                // Only trouble gets a word and a colour; a calm row stays quiet.
                if let level {
                    Text(strings.level(level, of: metric)).font(.subheadline.weight(.semibold)).foregroundStyle(level.color)
                }
                if let value {
                    Text(Display.panel(metric, value, unit: model.settings.unit, strings: strings))
                        .fontWeight(.medium)
                        .monospacedDigit()
                        .foregroundStyle(level?.color ?? .primary)
                } else {
                    Text(verbatim: "–").foregroundStyle(Color.quiet).help(strings.noReading).accessibilityLabel(strings.noReading)
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            PinButton(metric: metric, model: model)
        }
        .frame(height: 28)
        .padding(.leading, RowLabelStyle.leading)
        .padding(.trailing, PanelView.margin + Self.pinInset)
    }
}

/// Outline when off, filled and coloured when the value is in the menu bar, faint when the menu bar is full.
struct PinButton: View {
    let metric: Metric
    let model: AppModel

    var body: some View {
        let pinned = model.isPinned(metric), available = pinned || model.canPinMore
        let help = pinned ? model.strings.unpin : available ? model.strings.pin : model.strings.pinLimit
        Button { model.togglePin(metric) } label: {
            Hoverable { hovering in
                Image(systemName: pinned ? "pin.fill" : "pin")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(pinned ? Color.accent : .quiet)
                    .frame(width: 24, height: 24)
                    .background(.primary.opacity(hovering && available ? 0.08 : 0), in: .rect(cornerRadius: 6))
                    .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .disabled(!available)
        .help(help)
        .accessibilityLabel(model.strings.pair(help, model.strings.name(metric).title))
    }
}

private extension Metric {
    var symbol: String {
        switch self {
        case .cpu: return "cpu"
        case .gpu: return "display"
        case .ssd: return "internaldrive"
        case .battery: return "battery.75percent"
        case .fan: return "fan"
        case .cpuLoad: return "gauge.with.dots.needle.50percent"
        case .memory: return "memorychip"
        }
    }
}
