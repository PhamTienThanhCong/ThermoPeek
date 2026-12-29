// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ThermoPeek",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "ThermoPeek", targets: ["ThermoPeek"])],
    targets: [
        // Thin C layer over the AppleSMC user client and the private IOKit HID sensor calls.
        .target(name: "CSensors", linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]),
        // Sampling, models and logic. No UI imports.
        .target(name: "ThermoPeekCore", dependencies: ["CSensors"]),
        // Menu bar app.
        .executableTarget(name: "ThermoPeek", dependencies: ["ThermoPeekCore"]),
        .testTarget(name: "ThermoPeekCoreTests", dependencies: ["ThermoPeekCore"]),
        .testTarget(name: "ThermoPeekTests", dependencies: ["ThermoPeek", "ThermoPeekCore"]),
    ]
)
