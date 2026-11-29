// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "ghostnote",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "GhostnoteEngine", targets: ["GhostnoteEngine"]),
        .executable(name: "GhostnotePanel", targets: ["GhostnotePanel"]),
    ],
    targets: [
        .target(
            name: "GhostnoteEngine",
            resources: [.copy("Resources/Manifests")]
        ),
        .executableTarget(
            name: "GhostnotePanel",
            dependencies: ["GhostnoteEngine"]
        ),
        .testTarget(
            name: "GhostnoteEngineTests",
            dependencies: ["GhostnoteEngine"]
        ),
        .testTarget(
            name: "GhostnotePanelTests",
            dependencies: ["GhostnotePanel"]
        ),
    ]
)
