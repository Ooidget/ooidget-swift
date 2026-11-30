import Foundation
import OoidgetKit
import OoidgetTesting
import OoidgetViews
import Testing

/// Hello's UI folder: its components as JSON, which the ones here say in Swift.
private let helloSource = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../Examples/Hello/UI/src")

private func source(_ file: String) throws -> String {
    try String(contentsOf: helloSource.appendingPathComponent(file), encoding: .utf8)
}

private func json(_ file: String) throws -> JSON {
    guard let value = JSON(text: try source(file)) else { throw OoidgetError(description: "\(file) is not JSON") }
    return value
}

private struct HelloViews {
    let hello: Component
    let about: Component
    let button: Component

    init() throws {
        let button = Component(
            "hello_button", about: "A button: its label on a rounded face; a click sends its command.",
            size: (104, 32), state: ["label": "", "cmd": ""], module: try source("hello_button.js")
        ) {
            Shape(name: "face").radius(7).fill("{hello.button}")
            Text("s.label", name: "label").box(0, 7, 104, 18).size(14).color("{hello.ink}").align(.center)
            Shape(name: "focus").radius(8).when("ui.focusVisible")
                .stroke("{hello.focus}", width: 3, position: .inside)
        }
        .role("button").label("s.label").focusable().cursor("'pointer'")
        hello = Component(
            "hello",
            about: "Hello's first screen: what it says, a button greeting and one opening the second screen.",
            size: (480, 320), minSize: (320, 240), state: ["message": ""], module: try source("hello.js")
        ) {
            Shape(name: "page").fill("{hello.page}")
            Text("s.message", name: "message").frame(l: 20, r: 20, t: 110, h: 30).size(22).color("{hello.ink}")
                .align(.center)
            Child(button).frame(l: .fn("greetLeft"), t: 190, w: 104, h: 32)
                .props(["label": "Greet", "cmd": "greet"])
            Child(button).frame(l: .fn("aboutLeft"), t: 190, w: 104, h: 32)
                .props(["label": "About", "cmd": "about"])
        }
        about = Component(
            "hello_about", about: "Hello's second screen: what the app is, and a button back.",
            size: (480, 320), minSize: (320, 240), module: try source("hello_about.js")
        ) {
            Shape(name: "page").fill("{hello.page}")
            Text("'An Ooidget app in Swift.'", name: "text").frame(l: 20, r: 20, t: 110, h: 30).size(18)
                .color("{hello.ink}").align(.center)
            Child(button).frame(l: .fn("backLeft"), t: 190, w: 104, h: 32)
                .props(["label": "Back", "cmd": "close"])
        }
        self.button = button
    }
}

private let host = SharedApplication<Void> { (try Application(name: "ooidget-views-tests"), ()) }

@Suite struct HelloViewsTests {
    /// A component file with its module, as pack.mjs puts it in a bundle.
    private func packed(_ name: String) throws -> JSON {
        guard case .object(var component) = try json(name + ".json") else { return .null }
        component["module"] = .string(try source(name + ".js"))
        return .object(component)
    }

    @Test func eachComponentSaysWhatItsJSONSays() throws {
        let views = try HelloViews()
        #expect(views.button.json == (try packed("hello_button")))
        #expect(views.hello.json == (try packed("hello")))
        #expect(views.about.json == (try packed("hello_about")))
    }

    @Test func theScreensAreDrawnAsFromTheirJSON() throws {
        let views = try HelloViews()
        let tokens = try json("tokens.json")
        var components: [String: JSON] = [:]
        for name in ["hello", "hello_about", "hello_button"] { components[name] = try packed(name) }
        let files: JSON = ["spec": "0.1", "components": .object(components), "tokens": tokens]
        // (the button comes along: the screens use it)
        let swift = try Component.bundle([views.hello, views.about], into: ["spec": "0.1", "tokens": tokens])
        let folder = try TemporaryFolder(prefix: "ooidget-views-tests")
        try host.with { app, _ in
            for theme in ["light", "dark"] {
                for (root, state) in [("hello", ["message": "Press the button."] as JSON), ("hello_about", [:])] {
                    var pictures: [Data] = []
                    for (from, bundle) in [("json", files), ("swift", swift)] {
                        let file = folder.url.appendingPathComponent("\(root)-\(theme)-\(from).png")
                        try app.snapshot(
                            bundle: bundle.text, root: root, state: state, themes: ["Mode/\(theme)"], width: 480,
                            height: 320, scale: 1, to: file.path)
                        pictures.append(try Data(contentsOf: file))
                    }
                    #expect(pictures[0] == pictures[1], "\(root), \(theme)")
                    // (and something was drawn: the greet button's face, or the back button's)
                    let drawn = folder.url.appendingPathComponent("\(root)-\(theme)-swift.png")
                    let shot = try StoredPNG(contentsOf: drawn)
                    let face = root == "hello" ? shot.rgb(135, 195) : shot.rgb(195, 195)
                    #expect(face != shot.rgb(5, 5))
                }
            }
        }
    }
}
