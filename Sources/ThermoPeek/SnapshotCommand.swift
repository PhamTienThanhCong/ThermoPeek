import AppKit
import SwiftUI
import ThermoPeekCore

/// Draws the real views with fixed sample data to PNG files at 2x, without needing screen-recording
/// permission. `--snapshot <dir>` covers every state for checking; `--readme <dir>` makes the few
/// pictures for the README.
@MainActor
enum SnapshotCommand {
    enum Kind: String, CaseIterable { case snapshot, readme }

    static func run(_ kind: Kind, into directory: URL) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for dark in [false, true] {
                // A dark panel looks the same in every language.
                for language in kind == .readme || dark ? [.english, .vietnamese] : LanguageChoice.languages {
                    let page = Page(directory: directory, dark: dark, language: language)
                    try kind == .readme ? readme(page) : everyState(page)
                }
            }
        } catch {
            FileHandle.standardError.write(Data("snapshot failed: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
        exit(0)
    }

    private struct Page {
        let directory: URL
        let dark: Bool
        let language: LanguageChoice

        @MainActor func save(_ name: String, _ view: some View) throws {
            let file = directory.appendingPathComponent("\(name).png")
            try png(of: view, dark: dark).write(to: file)
            print(file.path)
        }
    }

    private static func everyState(_ page: Page) throws {
        let suffix = "\(page.dark ? "dark" : "light")-\(page.language.strings.locale.language.languageCode?.identifier ?? "")"
        let background = Color(nsColor: .windowBackgroundColor)

        for sample in Sample.allCases {
            let model = sample.model(language: page.language)
            try page.save("panel-\(sample.rawValue)-\(suffix)", PanelView(model: model).background(background))
            let strips = [[.cpu], [.cpu, .gpu], [.cpu, .fan, .cpuLoad], []].map { menuBar(model, pins: $0) }
            try page.save("menubar-\(sample.rawValue)-\(suffix)", MenuBarStrip(contents: strips))
        }
        for (name, permission, login) in [
            ("settings", Notifier.Permission.allowed, LoginItem.State.on),
            ("settings-blocked", .denied, .needsApproval),
            ("settings-unanswered", .unknown, .off),
        ] {
            let model = Sample.normalFanless.model(
                language: page.language, notifier: Notifier(sample: permission), loginItem: LoginItem(sample: login))
            model.settings.alertEnabled = true
            model.page = .settings
            try page.save("\(name)-\(suffix)", PanelView(model: model).background(background))
        }
    }

    private static func readme(_ page: Page) throws {
        let suffix = page.language == .english ? "-en" : ""
        let model = Sample.normalFanless.model(language: page.language)
        model.settings.hasUsedPin = true
        let edge = RoundedRectangle(cornerRadius: 12)
        try page.save("panel-\(page.dark ? "dark" : "light")\(suffix)", PanelView(model: model)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(edge)
            // Keeps the shape visible on a page of the same colour.
            .overlay(edge.strokeBorder(.primary.opacity(0.18), lineWidth: 1)))
        guard !page.dark else { return }
        let alone = menuBar(model, pins: [.cpu]), both = menuBar(model, pins: [.cpu, .gpu])
        try page.save("menubar\(suffix)", HStack(spacing: 12) {
            MenuBarStrip(contents: [alone]).clipShape(.rect(cornerRadius: 8))
            MenuBarStrip(contents: [both]).clipShape(.rect(cornerRadius: 8))
        })
    }

    private static func menuBar(_ model: AppModel, pins: Set<Metric>) -> MenuBarContent {
        model.settings.pins = pins
        return MenuBarContent(model: model)
    }

    private static func png(of view: some View, dark: Bool) throws -> Data {
        let host = NSHostingView(rootView: view.environment(\.controlActiveState, .key))
        let window = ActiveLookingWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = host
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        // One turn of the run loop, so that SwiftUI commits its first frame.
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))

        let size = host.bounds.size
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { throw CocoaError(.fileWriteUnknown) }
        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        return data
    }
}

/// Controls are grey in a window that is not key, and this one is never on screen. AppKit asks for
/// `hasKeyAppearance` when it draws them; it is not public, but only these pictures depend on it.
private final class ActiveLookingWindow: NSWindow {
    @objc var hasKeyAppearance: Bool { true }
}

/// The menu bar images, drawn by a real button as in the menu bar.
private struct MenuBarStrip: View {
    let contents: [MenuBarContent]

    var body: some View {
        HStack(spacing: 24) {
            ForEach(contents.indices, id: \.self) { StatusButton(content: contents[$0]) }
        }
        .fixedSize()
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(Color.adaptive(light: 0xE9ECF1, dark: 0x22252B))
    }
}

private struct StatusButton: NSViewRepresentable {
    let content: MenuBarContent

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(image: MenuBarImage.make(content), target: nil, action: nil)
        button.isBordered = false
        button.contentTintColor = .labelColor
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {}
}

/// Fixed machines for the pictures.
private enum Sample: String, CaseIterable {
    case normalFanless = "normal-fanless"
    case normalFans = "normal-fans"
    case hotFanless = "hot-fanless"
    case hotFans = "hot-fans"
    /// The longest words and numbers.
    case veryHotFahrenheit = "very-hot-fahrenheit"
    /// An unknown Mac: no CPU temperature, and little else.
    case unsupported
    case threePinned = "three-pinned"
    /// The GPU has gone to sleep and stopped reporting.
    case gpuIdle = "gpu-idle"
    /// The CPU sensors worked before and have just gone silent.
    case cpuSilent = "cpu-silent"

    @MainActor
    func model(language: LanguageChoice, notifier: Notifier? = nil, loginItem: LoginItem? = nil) -> AppModel {
        let settings = AppSettings(defaults: nil)
        settings.language = language
        settings.hasUsedPin = self != .normalFanless
        if self == .veryHotFahrenheit { settings.unit = .fahrenheit }
        if self == .threePinned { settings.pins = [.cpu, .gpu, .battery] }
        if self == .gpuIdle { settings.pins = [.cpu, .gpu] }
        let model = AppModel(settings: settings, notifier: notifier, loginItem: loginItem)
        let end = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let final = snapshot(end)
        for step in stride(from: 600.0, through: 0, by: -2) {
            var moment = final
            moment.date = end.addingTimeInterval(-step)
            moment.cpu = final.cpu.map { temperature(secondsAgo: step, now: $0) }
            if self == .gpuIdle, step < 60 { moment.gpu = nil }
            if self == .cpuSilent, step == 0 { moment.cpu = nil }
            model.receive(moment)
        }
        return model
    }

    private var isHot: Bool { [.hotFanless, .hotFans, .veryHotFahrenheit].contains(self) }

    /// A Mac that got busy and calmed down again, or one that has been climbing for five minutes.
    private func temperature(secondsAgo t: Double, now: Double) -> Double {
        let wobble = sin(t / 9) * 1.1 + sin(t / 23) * 1.6 + sin(t / 4.1) * 0.5
        let trend = isHot ? now - 41 / (1 + exp((330 - t) / 38)) : now + 19 * exp(-pow((t - 330) / 62, 2))
        // The wobble fades out, so that the line ends exactly at the number shown.
        return trend + wobble * min(1, t / 60)
    }

    private func snapshot(_ date: Date) -> Snapshot {
        switch self {
        case .normalFanless, .threePinned, .gpuIdle, .cpuSilent:
            return Snapshot(date: date, cpu: 52, cpuHottest: 58, gpu: 47, ssd: 36, battery: 31, cpuLoad: 0.12, memory: 0.64)
        case .normalFans:
            return Snapshot(date: date, cpu: 64, cpuHottest: 71, gpu: 55, ssd: 41, battery: 32, cpuLoad: 0.27, memory: 0.58, fans: [1350, 1420])
        case .hotFanless:
            return Snapshot(date: date, cpu: 97, cpuHottest: 104, gpu: 88, ssd: 58, battery: 39, cpuLoad: 0.96, memory: 0.81, pressure: .serious)
        case .hotFans:
            return Snapshot(date: date, cpu: 86, cpuHottest: 93, gpu: 82, ssd: 67, battery: 41, cpuLoad: 0.88, memory: 0.77, fans: [4850, 5120])
        case .veryHotFahrenheit:
            return Snapshot(date: date, cpu: 97, cpuHottest: 104, gpu: 96, ssd: 76, battery: 46, cpuLoad: 1, memory: 1, fans: [5850, 6120])
        case .unsupported:
            return Snapshot(date: date, battery: 30, cpuLoad: 0.08, memory: 0.51)
        }
    }
}
