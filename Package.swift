// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Birdcage",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "BirdcageCore"),
        .executableTarget(
            name: "Birdcage",
            dependencies: ["BirdcageCore"]
        ),
        // Plain executable rather than a testTarget: Command Line Tools ship
        // neither XCTest nor Swift Testing. Run with `swift run BirdcageTests`.
        .executableTarget(
            name: "BirdcageTests",
            dependencies: ["BirdcageCore"]
        ),
    ]
)
