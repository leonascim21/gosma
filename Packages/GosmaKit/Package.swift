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
        // The slime sounds and the soundtrack, synthesized offline. The app ships the rendered files and does not link this.
        // Always optimized, or its tests would take minutes to render a minute of music.
        .target(name: "SlimeSound", swiftSettings: [.unsafeFlags(["-O"], .when(configuration: .debug))]),
        // macOS tool that renders them to files. After changing a recipe, from this folder:
        // swift run -c release slime-sounds ../../App/Resources/Sounds
        .executableTarget(name: "slime-sounds", dependencies: ["SlimeSound"]),
        .testTarget(name: "DuelCoreTests", dependencies: ["DuelCore"]),
        .testTarget(name: "SlimeKitTests", dependencies: ["SlimeKit", "DuelCore"]),
        .testTarget(name: "DuelCloudTests", dependencies: ["DuelCloud", "DuelCore"]),
        .testTarget(name: "SlimeSoundTests", dependencies: ["SlimeSound"]),
    ]
)
