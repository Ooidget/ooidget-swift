import Foundation
import OoidgetTesting
import Testing

@testable import OoidgetKit

@Suite struct ResourcesTests {
    /// A UI folder with the bundle `demo.bundle.json` and the font files it names.
    private func folder(_ bundle: JSON, fonts: [String] = []) throws -> TemporaryFolder {
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        try Data(bundle.text.utf8).write(to: folder.url.appendingPathComponent("demo.bundle.json"))
        for font in fonts { try Data().write(to: folder.url.appendingPathComponent(font)) }
        return folder
    }

    private let declared: JSON = [
        "fonts": [
            ["family": "Mono", "src": "mono.ttf"], ["family": "Face", "src": "italic.ttf", "style": "italic"],
            ["family": "Face", "src": "face.ttf"],
        ]
    ]

    @Test func theInterfaceFaceComesFirst() throws {
        let ui = try folder(declared, fonts: ["mono.ttf", "italic.ttf", "face.ttf"])
        let named = try UIResources(folder: ui.url, name: "demo") { _ in UIResources.firstFamily("'Face', serif") }
        #expect(named.fonts.map { $0.file.lastPathComponent } == ["face.ttf", "mono.ttf", "italic.ttf"])
        #expect(named.uiFont?.lastPathComponent == "face.ttf")
        #expect(named.bundle == declared.text && named.document == declared)
        let unnamed = try UIResources(folder: ui.url, name: "demo")
        #expect(unnamed.uiFont?.lastPathComponent == "mono.ttf")
    }

    @Test func aFamilysFacesAreAllItsDeclarations() throws {
        let ui = try folder(declared, fonts: ["mono.ttf", "italic.ttf", "face.ttf"])
        let resources = try UIResources(folder: ui.url, name: "demo")
        #expect(resources.faces(of: "Face").map { $0.file.lastPathComponent } == ["italic.ttf", "face.ttf"])
        #expect(resources.faces(of: "None").isEmpty)
    }

    @Test func aMissingFontOrBundleIsSaid() throws {
        let ui = try folder(declared, fonts: ["mono.ttf"])
        let font = #expect(throws: OoidgetError.self) { try UIResources(folder: ui.url, name: "demo") }
        #expect(font?.description.contains("italic.ttf") == true)
        let bundle = #expect(throws: OoidgetError.self) { try UIResources(folder: ui.url, name: "other") }
        #expect(bundle?.description.contains("other.bundle.json") == true)
    }

    @Test func theFolderIsLookedForInOrder() throws {
        let source = URL(fileURLWithPath: "/nowhere/UI")
        #expect(UIResources.variable("org.demo-app") == "ORG_DEMO_APP_UI")
        let folders = UIResources.candidates("demo", source: source, environment: ["DEMO_UI": "/set/ui"])
        #expect(folders.count == 3 && folders[0].path == "/set/ui" && folders[2] == source)
        #expect(folders[1].lastPathComponent == "demo-ui")
        #expect(UIResources.candidates("demo", source: source, environment: ["DEMO_UI": ""]).count == 2)
        let ui = try folder([:])
        #expect(try UIResources.locate("demo", source: ui.url) == ui.url)
        let none = #expect(throws: OoidgetError.self) { try UIResources.locate("demo", source: source) }
        #expect(none?.description.contains("set DEMO_UI") == true)
    }

    @Test func tokensFollowTheirReferences() {
        let bundle: JSON = [
            "tokens": [
                "look": [
                    "font": ["ui": ["$value": "Face"], "body": ["$value": "{font.ui}"]],
                    "size": ["$value": 12], "loop": ["$value": "{loop}"],
                ]
            ]
        ]
        let tokens = BundleTokens(bundle, set: "look")
        #expect(tokens.string("font.body") == "Face" && tokens.number("size") == 12)
        #expect(tokens.string("loop") == nil && tokens.string("missing") == nil)
    }
}
