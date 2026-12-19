// swift-tools-version: 5.9
import PackageDescription

// Mirrors the Foundation-only sources compiled directly into the iOS targets.
let package = Package(
    name: "HappyTimeCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    targets: [
        .target(name: "HappyTimeCore", path: "Core"),
        .testTarget(name: "HappyTimeCoreTests", dependencies: ["HappyTimeCore"], path: "Tests/Core")
    ]
)
