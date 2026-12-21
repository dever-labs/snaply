// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Snaply",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure logic: zone model, geometry, config. No AppKit, fully unit tested.
        .target(name: "SnaplyCore"),
        // The menu bar agent: everything that talks to macOS. A library so the
        // end-to-end tests can drive it.
        .target(name: "SnaplyApp", dependencies: ["SnaplyCore"], path: "Sources/Snaply"),
        // The executable: only calls into SnaplyApp.
        .executableTarget(name: "Snaply", dependencies: ["SnaplyApp"], path: "Sources/SnaplyMain"),
        // A plain window in its own process, for the end-to-end tests to move.
        .executableTarget(name: "SnaplyTestWindow"),
        .testTarget(name: "SnaplyCoreTests", dependencies: ["SnaplyCore"]),
        // Real windows, real Accessibility. Skipped where the permission is missing.
        .testTarget(name: "SnaplyAppTests", dependencies: ["SnaplyApp", "SnaplyCore", "SnaplyTestWindow"]),
    ]
)
