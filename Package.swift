// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "claude-cat",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MochiCore"),
        .executableTarget(name: "MochiPet", dependencies: ["MochiCore"]),
        .testTarget(name: "MochiCoreTests", dependencies: ["MochiCore"], resources: [.copy("originals.json"), .copy("design.json")]),
    ]
)
