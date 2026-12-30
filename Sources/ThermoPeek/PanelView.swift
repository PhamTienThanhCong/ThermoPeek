import SwiftUI
import ThermoPeekCore

/// Root of the panel: the readings, or the settings page in the same place.
struct PanelView: View {
    static let width: CGFloat = 300
    static let margin: CGFloat = 16

    let model: AppModel

    var body: some View {
        Group {
            switch model.page {
            case .readings: ReadingsView(model: model)
            case .settings: SettingsView(model: model, settings: model.settings)
            }
        }
        .frame(width: Self.width)
        .fixedSize()
        // A popover is see-through, and over a dark window that turns the small grey text unreadable.
        // The negative padding carries the colour into the arrow.
        .background(Color(nsColor: .textBackgroundColor).padding(-40))
    }
}

private struct ReadingsView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HeaderView(model: model)
                .padding(.horizontal, PanelView.margin)
                .padding(.top, 14)
                .padding(.bottom, 12)
            if !model.rows.isEmpty {
                separator
                VStack(spacing: 0) {
                    ForEach(model.rows) { MetricRow(metric: $0, model: model) }
                }
                .padding(.vertical, 6)
            }
            if !model.settings.hasUsedPin, model.snapshot != nil {
                Label(model.strings.pinHint, systemImage: "pin")
                    .labelStyle(RowLabelStyle())
                    .font(.subheadline)
                    .foregroundStyle(Color.quiet)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, RowLabelStyle.leading)
                    .padding(.trailing, PanelView.margin)
                    .padding(.bottom, 10)
            }
            separator
            footer
        }
    }

    private var separator: some View { Divider().padding(.horizontal, PanelView.margin) }

    private var footer: some View {
        HStack {
            Button { model.page = .settings } label: {
                Label(model.strings.settings, systemImage: "gearshape").labelStyle(RowLabelStyle())
            }
                .keyboardShortcut(",")
            Spacer()
            Button(model.strings.quit) { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(QuietButtonStyle())
        .padding(.leading, RowLabelStyle.leading - QuietButtonStyle.inset)
        .padding(.trailing, PanelView.margin - QuietButtonStyle.inset)
        .padding(.vertical, 6)
    }
}

/// Icon in a fixed column, so that text lines up from the first row to the footer.
struct RowLabelStyle: LabelStyle {
    /// Symbols are narrower than their column; this puts their visible edge on the margin.
    static let leading = PanelView.margin - 2

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.frame(width: 20)
            configuration.title
        }
    }
}

/// The answer to "is my Mac OK?": number, word, sentence, last ten minutes.
private struct HeaderView: View {
    let model: AppModel

    var body: some View {
        let strings = model.strings
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(strings.cpuTemperature).font(.subheadline.weight(.medium)).foregroundStyle(Color.quiet)
                Spacer()
                if model.reported.contains(.cpu) { PinButton(metric: .cpu, model: model) }
            }
            .frame(height: 24)
            // Lines the pin up with the ones in the rows below.
            .padding(.trailing, MetricRow.pinInset)

            reading
            if model.reported.contains(.cpu) {
                Sparkline(points: model.history.points, window: model.history.window, color: (level ?? .cool).lineColor)
                    .frame(height: 40)
                    .padding(.top, 12)
                    .accessibilityHidden(true)
                Text(strings.lastTenMinutes)
                    .font(.subheadline)
                    .foregroundStyle(Color.quiet)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var level: HeatLevel? { model.value(.cpu).map { HeatLevel(celsius: $0) } }

    @ViewBuilder private var reading: some View {
        let strings = model.strings, unit = model.settings.unit
        if let snapshot = model.snapshot, let cpu = snapshot.cpu, let level {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    bigNumber(Display.temperature(cpu, unit: unit, withUnit: true))
                        .help(snapshot.cpuHottest.map { strings.pair(strings.hottestCore, Display.temperature($0, unit: unit)) } ?? "")
                    Label(strings.level(level, of: .cpu), systemImage: level.symbol)
                        .labelStyle(TightLabelStyle())
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(level.color)
                }
                sentence(strings.summary(level: level, pressure: snapshot.pressure))
            }
            .accessibilityElement(children: .combine)
        } else {
            if model.reported.contains(.cpu) { bigNumber("–").accessibilityHidden(true) }
            sentence(model.snapshot == nil ? strings.reading : strings.noTemperature)
        }
    }

    private func bigNumber(_ text: String) -> some View {
        Text(text).font(.system(size: 42, weight: .semibold, design: .rounded)).monospacedDigit()
    }

    private func sentence(_ text: String) -> some View { Text(text).fixedSize(horizontal: false, vertical: true) }
}

private struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            configuration.icon
            configuration.title
        }
    }
}

struct QuietButtonStyle: ButtonStyle {
    static let inset: CGFloat = 8

    func makeBody(configuration: Configuration) -> some View {
        Hoverable { hovering in
            configuration.label
                .padding(.horizontal, Self.inset)
                .frame(height: 26)
                .background(.primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.07 : 0), in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
    }
}

struct Hoverable<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var hovering = false

    var body: some View { content(hovering).onHover { hovering = $0 } }
}
