// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "WallSlot",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "WallSlot", path: "Sources/WallSlot"),
        .testTarget(name: "WallSlotTests", dependencies: ["WallSlot"], path: "Tests/WallSlotTests"),
    ]
)
