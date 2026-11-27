// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MemoryClip",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(
            name: "MemoryClip",
            targets: ["MemoryClip"]
        ),
        .library(
            name: "MemoryClipCore",
            targets: ["MemoryClipCore"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "MemoryClipCore",
            dependencies: [],
            path: "Sources/MemoryClipCore"
        ),
        .executableTarget(
            name: "MemoryClip",
            dependencies: ["MemoryClipCore"],
            path: "Sources/MemoryClipApp"
        ),
        .testTarget(
            name: "MemoryClipTests",
            dependencies: ["MemoryClipCore"],
            path: "Tests/MemoryClipTests"
        )
    ]
)
