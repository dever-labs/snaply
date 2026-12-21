// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Snaply",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure logic: zone model, geometry, config. No AppKit, fully unit tested.
        .target(name: "SnaplyCore"),
        // The menu bar agent.
        .executableTarget(name: "Snaply", dependencies: ["SnaplyCore"]),
        .testTarget(name: "SnaplyCoreTests", dependencies: ["SnaplyCore"]),
    ]
)
