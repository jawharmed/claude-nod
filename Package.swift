// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ClaudeNod",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ClaudeNod", targets: ["ClaudeNod"]),
        .executable(name: "nod", targets: ["nod"]),
    ],
    targets: [
        .target(name: "NodCore"),
        .executableTarget(name: "ClaudeNod", dependencies: ["NodCore"]),
        .executableTarget(name: "nod", dependencies: ["NodCore"]),
        .testTarget(
            name: "NodCoreTests",
            dependencies: ["NodCore"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
