//   hello                         the window
//   hello --snapshot <folder>     its screens drawn offscreen into PNGs; no window
import Foundation
import Observation
import OoidgetKit

/// What a screen asks of the app: another screen.
enum Request: Hashable { case about }

/// The first screen: a greeting that counts. (`@Observable`: its window pushes what changes, whoever changes it.)
@Observable final class HelloScreen: Screen {
    let root = "hello"
    let title = "Hello"
    private var count = 0

    var state: JSON {
        ["message": .string(count == 0 ? "Press the button." : "Hello, number \(count).")]
    }

    func handle(_ command: String, _ params: JSON) -> [ScreenAction] {
        if command == "greet" { count += 1 }
        return command == "about" ? [.app(Request.about)] : []
    }
}

/// The second: what this is, and the way back.
final class AboutScreen: Screen {
    let root = "hello_about"
    let title = "About Hello"
    let state: JSON = [:]
    func handle(_ command: String, _ params: JSON) -> [ScreenAction] { command == "close" ? [.back] : [] }
}

final class Hello: ScreenWindowDelegate {
    private let app: Application
    private let resources: UIResources
    private var window: ScreenWindow?
    private let size = (width: 480, height: 320)

    init() throws {
        // (this file is Sources/Hello/main.swift: the package's UI folder is two up)
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let folder = try UIResources.locate("hello", source: package.appendingPathComponent("UI"))
        resources = try UIResources(folder: folder, name: "hello")
        app = try Application(name: "Hello", resources: resources)
    }

    private var theme: String { app.environment["dark"]?.bool == true ? "Mode/dark" : "Mode/light" }

    func themes(of screenWindow: ScreenWindow) -> [String] { [theme] }

    func screenWindow(_ screenWindow: ScreenWindow, perform request: AnyHashable, of origin: Screen) {
        if request == AnyHashable(Request.about) { screenWindow.open { AboutScreen() } }
    }

    func screenWindowClosed(_ screenWindow: ScreenWindow) { window = nil }

    func run() throws {
        window = try ScreenWindow(
            app, showing: HelloScreen(), width: size.width, height: size.height, bundle: resources.bundle,
            delegate: self)
        app.run()
    }

    func snapshot(to folder: URL) throws -> [URL] {
        let shots = ["light", "dark"].flatMap { mode in
            [("hello", HelloScreen() as Screen), ("about", AboutScreen())].map { name, screen in
                ScreenSnapshot("\(name)-\(mode)", screen, ["Mode/\(mode)"], size)
            }
        }
        return try app.snapshots(shots, bundle: resources.bundle, to: folder)
    }
}

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    if arguments.isEmpty {
        try Hello().run()
    } else if arguments.count == 2, arguments[0] == "--snapshot" {
        for file in try Hello().snapshot(to: URL(fileURLWithPath: arguments[1])) { print(file.path) }
    } else {
        FileHandle.standardError.write(Data("usage: hello [--snapshot <folder>]\n".utf8))
        exit(2)
    }
} catch {
    FileHandle.standardError.write(Data("hello: \(error)\n".utf8))
    exit(1)
}
