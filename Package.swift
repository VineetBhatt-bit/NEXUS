// swift-tools-version: 5.9
// Copyright (c) 2026 Vineet Bhatt
import PackageDescription

let package = Package(
    name: "NexusAI",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NexusDesktop", targets: ["NexusDesktop"]),
        .executable(name: "nexus-bench", targets: ["NexusBench"])
    ],
    targets: [
        .systemLibrary(name: "CSQLite"),
        .target(name: "NexusStorage", dependencies: ["CSQLite"]),
        .target(name: "NexusCapture"),
        .target(name: "NexusIntelligence"),
        .target(name: "NexusVerification"),
        .executableTarget(name: "NexusDesktop", dependencies: [
            "NexusStorage", "NexusCapture", "NexusIntelligence", "NexusVerification"
        ]),
        .executableTarget(name: "NexusBench", dependencies: ["NexusStorage", "NexusCapture"]),
        // The fixtures are read from the source tree (VaultUpgradeTests), not bundled as resources.
        .testTarget(name: "NexusStorageTests", dependencies: ["NexusStorage"], exclude: ["Fixtures"]),
        .testTarget(name: "NexusIntelligenceTests", dependencies: ["NexusIntelligence"]),
        .testTarget(name: "NexusCaptureTests", dependencies: ["NexusCapture"]),
        .testTarget(name: "NexusVerificationTests", dependencies: ["NexusVerification"]),
        .testTarget(name: "RedactionBenchmarkTests", dependencies: ["NexusCapture", "NexusIntelligence"]),
        .testTarget(
            name: "NexusDesktopTests",
            dependencies: ["NexusDesktop", "NexusCapture", "NexusIntelligence", "NexusStorage", "NexusVerification"]
        )
    ]
)
