// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BreakGuard",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "BreakGuardCore"),
        .executableTarget(name: "BreakGuard", dependencies: ["BreakGuardCore"]),
        .testTarget(name: "BreakGuardCoreTests", dependencies: ["BreakGuardCore"]),
    ]
)
