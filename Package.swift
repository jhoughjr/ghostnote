// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "ghostnote",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "GhostnoteEngine", targets: ["GhostnoteEngine"]),
        .library(name: "GhostnoteStore", targets: ["GhostnoteStore"]),
        .executable(name: "GhostnotePanel", targets: ["GhostnotePanel"]),
    ],
    targets: [
        .target(
            name: "GhostnoteEngine",
            resources: [.copy("Resources/Manifests")]
        ),
        .target(
            name: "GhostnoteStore",
            dependencies: ["GhostnoteEngine"]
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
            name: "GhostnoteStoreTests",
            dependencies: ["GhostnoteStore", "GhostnoteEngine"]
        ),
        .testTarget(
            name: "GhostnotePanelTests",
            dependencies: ["GhostnotePanel"]
        ),
    ]
)
