import AppKit
import ThermoPeekCore

let arguments = CommandLine.arguments

if arguments.contains("--sensors") {
    Task {
        print(await SensorReport.text())
        exit(0)
    }
    dispatchMain()
} else if let kind = SnapshotCommand.Kind.allCases.first(where: { arguments.contains("--\($0.rawValue)") }) {
    let flag = "--\(kind.rawValue)"
    guard let position = arguments.firstIndex(of: flag), arguments.indices.contains(position + 1) else {
        FileHandle.standardError.write(Data("usage: ThermoPeek \(flag) <directory>\n".utf8))
        exit(64)
    }
    let directory = URL(fileURLWithPath: arguments[position + 1], isDirectory: true)
    MainActor.assumeIsolated { SnapshotCommand.run(kind, into: directory) }
} else {
    // The top level must stay free of `await`: inside an async main, NSApplication.run() would block
    // the main queue and no main-actor task would ever run.
    MainActor.assumeIsolated {
        guard SingleInstance.claim() else { exit(0) }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
