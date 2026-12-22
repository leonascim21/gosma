// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GosmaKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "DuelCore", targets: ["DuelCore"]),
        .library(name: "SlimeKit", targets: ["SlimeKit"]),
        .library(name: "DuelCloud", targets: ["DuelCloud"]),
    ],
    targets: [
        // Pure rules and storage. Also linked by the monitor extension, so it must stay tiny:
        // Foundation only, no SwiftUI and no CloudKit.
        .target(name: "DuelCore"),
        .target(name: "SlimeKit", dependencies: ["DuelCore"]),
        .target(name: "DuelCloud", dependencies: ["DuelCore"]),
        // macOS tool that renders slimes to PNG, for looking at the art without a simulator.
        .executableTarget(name: "slime-snapshots", dependencies: ["SlimeKit", "DuelCore"]),
        .testTarget(name: "DuelCoreTests", dependencies: ["DuelCore"]),
        .testTarget(name: "SlimeKitTests", dependencies: ["SlimeKit", "DuelCore"]),
        .testTarget(name: "DuelCloudTests", dependencies: ["DuelCloud", "DuelCore"]),
    ]
)
