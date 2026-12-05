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
        .library(name: "OoidgetSwiftUI", targets: ["OoidgetSwiftUI"]),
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
        // SwiftUI's interface over the host (Adapters, in README.md): a view tree laid out here and drawn as a bundle
        .target(name: "OoidgetSwiftUI", dependencies: ["OoidgetKit"]),
        .testTarget(
            name: "OoidgetSwiftUITests", dependencies: ["OoidgetSwiftUI", "OoidgetKit", "OoidgetTesting"]),
        .testTarget(
            name: "OoidgetViewsTests", dependencies: ["OoidgetViews", "OoidgetTesting"],
            swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)

// Modules under Apple's names, for source that imports them: never in place of Apple's own, unless asked for.
#if canImport(Darwin)
    let appleNamedModules = Context.environment["OOIDGET_APPLE_ADAPTERS"] == "1"
#else
    let appleNamedModules = true
#endif
// SwiftUI has two engines for now: the component tree's (the default), and the draw list's, which AppKit, Security and
// UniformTypeIdentifiers go with (README.md, "Adapters"). OOIDGET_ADAPTERS=drawn picks the second.
let drawn = Context.environment["OOIDGET_ADAPTERS"] == "drawn"

if appleNamedModules && !drawn {
    package.products.append(.library(name: "SwiftUI", targets: ["SwiftUI"]))
    package.targets.append(.target(name: "SwiftUI", dependencies: ["OoidgetSwiftUI"]))
}
if appleNamedModules && drawn {
    for name in ["SwiftUI", "AppKit", "Security", "UniformTypeIdentifiers"] {
        package.products.append(.library(name: name, targets: [name]))
    }
    package.products.append(.library(name: "OoidgetDrawnUI", targets: ["OoidgetDrawnUI"]))
    package.targets += [
        .target(name: "OoidgetAppKit", dependencies: ["OoidgetKit"]),
        .target(name: "OoidgetSecurity"),
        .target(name: "OoidgetUTType"),
        .target(name: "OoidgetDrawnUI", dependencies: ["OoidgetKit", "OoidgetAppKit", "OoidgetUTType"]),
        .target(name: "SwiftUI", dependencies: ["OoidgetDrawnUI"], path: "Sources/SwiftUIDrawn"),
        .target(name: "AppKit", dependencies: ["OoidgetAppKit"]),
        .target(name: "Security", dependencies: ["OoidgetSecurity"]),
        .target(name: "UniformTypeIdentifiers", dependencies: ["OoidgetUTType"]),
        .testTarget(name: "OoidgetDrawnUITests", dependencies: ["OoidgetDrawnUI", "OoidgetKit", "OoidgetTesting"]),
    ]
}
