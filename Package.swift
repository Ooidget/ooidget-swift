// swift-tools-version:6.0
// ooidget-swift: Swift apps over Ooidget components. The host library (ooidget-native's app/) is found through its
// pkg-config file, ooidget-app.pc (PKG_CONFIG_PATH), never through flags written here: build.sh builds and installs it,
// then tells SwiftPM where it is (README.md).
import PackageDescription

let package = Package(
    name: "OoidgetSwift",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "OoidgetKit", targets: ["OoidgetKit"]),
        .library(name: "OoidgetTesting", targets: ["OoidgetTesting"]),
        .library(name: "OoidgetViews", targets: ["OoidgetViews"]),
    ],
    targets: [
        // The host's C API (ooidget_app.h): its header and library are where pkg-config says
        .systemLibrary(name: "COoidgetApp", path: "Sources/COoidgetApp", pkgConfig: "ooidget-app"),
        // The SwiftUI-like layer over the host: apps, windows, state, commands, screens
        // (language mode 5: the windows belong to the host's run loop, not to Swift's main actor)
        .target(name: "OoidgetKit", dependencies: ["COoidgetApp"], swiftSettings: [.swiftLanguageMode(.v5)]),
        // Components said in Swift
        .target(name: "OoidgetViews", dependencies: ["OoidgetKit"], swiftSettings: [.swiftLanguageMode(.v5)]),
        // What an app's tests use: one app a process, the host's driver for input, its pictures read back
        .target(name: "OoidgetTesting", dependencies: ["OoidgetKit"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(
            name: "OoidgetKitTests", dependencies: ["OoidgetKit", "OoidgetTesting"],
            swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(
            name: "OoidgetViewsTests", dependencies: ["OoidgetViews", "OoidgetTesting"],
            swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
