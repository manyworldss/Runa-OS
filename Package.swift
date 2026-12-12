// swift-tools-version: 5.9
import PackageDescription

// RunaCore is the shared logic used by the Mac and iPhone app (in App/, built with the
// Xcode project). Run its tests with `swift test` or ⌘U on the package in Xcode.
// RunaPalette is Runa's colours (Shared/Palette.swift, also compiled into the app and
// the widget), here so the tests can check every look and accent for contrast, and the
// widget's snapshot (Shared/RunaSnapshot.swift), so the maths it draws with is tested.
let package = Package(
    name: "RunaCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "RunaCore", targets: ["RunaCore"]),
    ],
    targets: [
        .target(name: "RunaCore"),
        .target(name: "RunaPalette", path: "Shared",
                exclude: ["SavedStyle.swift"], sources: ["Palette.swift", "RunaSnapshot.swift"]),
        .testTarget(name: "RunaCoreTests", dependencies: ["RunaCore", "RunaPalette"]),
    ]
)
