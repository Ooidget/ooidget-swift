// swift-tools-version:6.0
// Hello: the smallest app over ooidget-swift - two screens, a button each. Built by ./build.sh.
import PackageDescription

let package = Package(
    name: "Hello",
    platforms: [.macOS(.v14)],
    // (an app of its own depends on its checkout of ooidget-swift: this one is inside it)
    dependencies: [.package(name: "ooidget-swift", path: "../..")],
    targets: [
        .executableTarget(
            name: "hello", dependencies: [.product(name: "OoidgetKit", package: "ooidget-swift")],
            path: "Sources/Hello", swiftSettings: [.swiftLanguageMode(.v5)])
    ]
)
