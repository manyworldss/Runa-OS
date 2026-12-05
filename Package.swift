// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Runa",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic with no UI: task records, CSV storage, calibration, day summaries.
        .target(name: "RunaCore"),
        // The menu bar app.
        .executableTarget(name: "Runa", dependencies: ["RunaCore"]),
        .testTarget(name: "RunaCoreTests", dependencies: ["RunaCore"]),
    ]
)
