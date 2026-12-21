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

// Modules under Apple's names, for source that imports them: never in place of Apple's own, unless asked for.
#if canImport(Darwin)
    let appleNamedModules = Context.environment["OOIDGET_APPLE_ADAPTERS"] == "1"
#else
    let appleNamedModules = true
#endif
// The adapters (README.md, "Adapters"): each a neutrally named implementation and its re-export under Apple's name.
if appleNamedModules {
    // (the host's canvas draws Core Graphics' bitmaps: BitmapRenderer)
    package.targets.first { $0.name == "OoidgetKit" }!.dependencies.append("OoidgetCoreGraphics")
    package.targets.first { $0.name == "OoidgetKitTests" }!.dependencies += [
        "OoidgetCoreGraphics", "ImageIO", "CryptoKit", "CoreLocation", "ModelIO", "MetalKit", "AVFoundation",
        "IOSurface", "CoreMedia", "OoidgetQuartzCore",
    ]
    for name in [
        "SwiftUI", "AppKit", "Security", "UniformTypeIdentifiers", "CoreGraphics", "simd", "QuartzCore", "Combine",
        "Sparkle", "ImageIO", "Metal", "CoreLocation", "ModelIO", "MetalKit", "CryptoKit", "CoreMedia", "CoreVideo",
        "IOSurface", "AVFoundation", "AVFAudio", "Accelerate", "UIKit", "PhotosUI", "Photos", "Charts", "AVKit",
        "UserNotifications", "CoreText", "CoreImage", "os", "FoundationModels", "NaturalLanguage", "Speech",
        "Translation", "Compression",
    ] {
        package.products.append(.library(name: name, targets: [name]))
    }
    package.products.append(.library(name: "OoidgetDrawnUI", targets: ["OoidgetDrawnUI"]))
    // (Combine's publishers and ObservableObject, as OpenCombine has them: apps ask for Combine by Apple's name)
    package.dependencies.append(
        .package(
            url: "https://github.com/OpenCombine/OpenCombine.git", revision: "1c6f02c7ed8140c0ba7a783aaddb6e0685a0037b")
    )
    package.targets += [
        .target(name: "CryptoKit"),
        .target(
            name: "Sparkle"),
        .systemLibrary(name: "CZlib", pkgConfig: "zlib"),
        .target(name: "OoidgetCF", dependencies: ["CZlib"]),
        .target(name: "Compression", dependencies: ["OoidgetCF", "CZlib"]),
        // (OpenGL on a context of its own, libEGL loaded at run time: what the Metal adapter draws with)
        .target(
            name: "COoidgetGL",
            linkerSettings: [
                .linkedLibrary("dl", .when(platforms: [.linux])), .linkedLibrary("pthread", .when(platforms: [.linux])),
            ]),
        .target(name: "OoidgetMetal", dependencies: ["OoidgetSIMD", "COoidgetGL", "IOSurface"]),
        .testTarget(name: "OoidgetMetalTests", dependencies: ["OoidgetMetal", "IOSurface"]),
        .target(name: "Metal", dependencies: ["OoidgetMetal"]),
        .target(name: "CoreLocation"),
        .target(name: "FoundationModels", dependencies: ["CoreGraphics"]),
        .target(name: "NaturalLanguage"),
        .target(name: "Translation"),
        .target(name: "Speech", dependencies: ["AVFoundation", "CoreMedia"]),
        .target(name: "CoreText", dependencies: ["OoidgetAppKit", "CoreGraphics", "OoidgetCoreGraphics"]),
        .target(name: "CoreImage", dependencies: ["CoreGraphics"]),
        .target(name: "os"),
        .target(name: "IOSurface"),
        .target(name: "CoreVideo", dependencies: ["IOSurface"]),
        .target(name: "CoreMedia", dependencies: ["CoreVideo"]),
        // (video files' pictures, through the system's FFmpeg on Linux)
        .target(
            name: "COoidgetMedia",
            linkerSettings: ["avformat", "avcodec", "swscale", "avutil", "pthread", "m"].map {
                .linkedLibrary($0, .when(platforms: [.linux]))
            }),
        .target(
            name: "AVFoundation",
            dependencies: [
                "AppKit", "CoreMedia", "CoreVideo", "CoreGraphics", "OoidgetCoreGraphics", "QuartzCore", "IOSurface",
                "COoidgetMedia",
            ]),
        .target(name: "AVFAudio", dependencies: ["AVFoundation"]),
        .target(name: "Accelerate"),
        .target(name: "UIKit", dependencies: ["AppKit"]),
        .target(name: "PhotosUI", dependencies: ["UIKit"]),
        .target(name: "Photos", dependencies: ["UIKit", "CoreGraphics"]),
        .target(name: "Charts", dependencies: ["SwiftUI"]),
        .target(name: "AVKit", dependencies: ["AVFoundation", "SwiftUI"]),
        .target(name: "UserNotifications"),
        .testTarget(name: "OoidgetMediaTests", dependencies: ["AVFoundation", "CoreVideo", "IOSurface"]),
        .target(name: "ModelIO", dependencies: ["OoidgetSIMD"]),
        .target(name: "MetalKit", dependencies: ["Metal", "ModelIO"]),
        .target(name: "ImageIO", dependencies: ["OoidgetCF", "CoreGraphics", "OoidgetCoreGraphics"]),
        .target(
            name: "Combine",
            dependencies: [
                .product(name: "OpenCombine", package: "OpenCombine"),
                .product(name: "OpenCombineFoundation", package: "OpenCombine"),
            ]),
        // (Core Graphics and simd link nothing of the host: a package's engine may take them alone)
        .target(name: "OoidgetCoreGraphics", dependencies: ["OoidgetCF"]),
        .target(name: "CoreGraphics", dependencies: ["OoidgetCoreGraphics"]),
        .testTarget(name: "OoidgetCoreGraphicsTests", dependencies: ["OoidgetCoreGraphics", "OoidgetSIMD"]),
        .target(name: "OoidgetSIMD"),
        .target(name: "simd", dependencies: ["OoidgetSIMD"]),
        .target(name: "OoidgetQuartzCore", dependencies: ["OoidgetCoreGraphics", "OoidgetMetal", "IOSurface"]),
        .target(name: "QuartzCore", dependencies: ["OoidgetQuartzCore"]),
        .testTarget(
            name: "OoidgetQuartzCoreTests", dependencies: ["OoidgetQuartzCore", "OoidgetCoreGraphics", "OoidgetMetal"]),
        .target(
            name: "OoidgetAppKit",
            dependencies: ["OoidgetKit", "OoidgetCoreGraphics", "OoidgetQuartzCore", "OoidgetUTType"]),
        // (libsecret: the desktop's secret service. Apple's own Security is there on Apple's systems)
        .systemLibrary(name: "CLibSecret", pkgConfig: "libsecret-1"),
        .target(
            name: "OoidgetSecurity",
            dependencies: ["OoidgetCF", .target(name: "CLibSecret", condition: .when(platforms: [.linux]))]),
        .testTarget(
            name: "OoidgetSecurityTests",
            dependencies: ["OoidgetSecurity", .target(name: "CLibSecret", condition: .when(platforms: [.linux]))]),
        .target(name: "OoidgetUTType"),
        .target(name: "CoreTransferable", dependencies: ["UniformTypeIdentifiers"]),
        .target(name: "DeveloperToolsSupport"),
        .target(name: "Spatial", dependencies: ["OoidgetCoreGraphics"]),
        .target(name: "CoreData"),
        .target(
            name: "OoidgetDrawnUI",
            dependencies: [
                "OoidgetKit", "OoidgetAppKit", "OoidgetUTType", "Combine", "CoreText", "CoreTransferable",
                "DeveloperToolsSupport", "Spatial", "CoreData",
            ]),
        .target(
            name: "SwiftUI",
            dependencies: [
                "OoidgetDrawnUI", "OoidgetAppKit", "CoreTransferable", "DeveloperToolsSupport", "Spatial",
                "CoreData", "CoreData",
            ]),
        .target(name: "AppKit", dependencies: ["OoidgetAppKit", "ImageIO", "CoreText"]),
        .target(name: "Security", dependencies: ["OoidgetSecurity"]),
        .target(name: "UniformTypeIdentifiers", dependencies: ["OoidgetUTType"]),
        .testTarget(
            name: "OoidgetAppKitTests",
            dependencies: [
                "OoidgetAppKit", "OoidgetKit", "OoidgetCoreGraphics", "OoidgetQuartzCore", "OoidgetUTType", "CoreText",
                "CoreImage",
            ]),
        .testTarget(
            name: "OoidgetDrawnUITests",
            dependencies: ["OoidgetDrawnUI", "OoidgetKit", "OoidgetQuartzCore", "OoidgetTesting", "Combine"],
            resources: [.copy("Animations")]),
    ]
}
