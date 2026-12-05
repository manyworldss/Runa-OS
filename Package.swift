// swift-tools-version: 5.9
import PackageDescription

// RunaCore is the shared logic used by the Mac and iPhone app (in App/, built with the
// Xcode project). Run its tests with `swift test` or ⌘U on the package in Xcode.
let package = Package(
    name: "RunaCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "RunaCore", targets: ["RunaCore"]),
    ],
    targets: [
        .target(name: "RunaCore"),
        .testTarget(name: "RunaCoreTests", dependencies: ["RunaCore"]),
    ]
)
