import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

/// `Window.replaceBundle`: what a window keeps as its bundle is replaced under it. The bundles are written here: a field
/// that says its text as it is typed, a button, and a menu button.
private let press = "export const interaction = { click(s) { return { $cmd: 'press', $args: { id: s.id } }; } };"
private let menu = """
    export const interaction = {
      click(s) { return { $menu: s.items }; },
      menu(s, item) { return { $cmd: 'pick', $args: { item } }; },
    };
    """

private let field: JSON = [
    "widget": [
        "size": [150, 20], "state": ["value": ""], "role": "textbox", "focusable": true,
        "layers": [
            [
                "input": [
                    "text": true, "live": true, "value": "s.value",
                    "commit": "({ $cmd: 'edit', $args: { value: v } })",
                ],
                "text": "s.value", "size": 13, "color": "#1d1d1f",
            ]
        ],
    ]
]

private func button(_ module: String) -> JSON {
    [
        "module": .string(module),
        "widget": [
            "size": [60, 24], "state": ["id": "", "items": []], "role": "button", "focusable": true,
            "layers": [["shape": "rect", "effects": [["type": "fill", "color": "#d1d1d6"]]]],
        ],
    ]
}

private func part(_ use: String, _ key: String, top: Double, _ props: [String: JSON] = [:]) -> JSON {
    [
        "use": .string(use), "key": .string(key), "id": .string(key),
        "frame": ["l": 10, "t": .number(top), "w": use == "field" ? 150 : 60, "h": use == "field" ? 20 : 24],
        "props": .object(props.merging(["id": .string(key)]) { given, _ in given }),
    ]
}

private func bundle(_ children: [JSON], extra: [String: JSON] = [:]) -> String {
    var components: [String: JSON] = [
        "page": ["widget": ["size": [200, 160], "fit": "fill", "layers": [], "children": .array(children)]],
        "field": field, "button": button(press), "menu": button(menu),
    ]
    components.merge(extra) { _, new in new }
    return JSON.object(["spec": "0.1", "components": .object(components)]).text
}

/// A field with a button after it; `extra` puts the field lower and a button before it on screen (after it among the
/// parts, so that the others keep their places).
private func form(value: String = "", extra: Bool = false) -> String {
    var children = [
        part("field", "name", top: extra ? 44 : 10, ["value": .string(value)]),
        part("button", "clear", top: extra ? 74 : 40),
    ]
    if extra { children.append(part("button", "extra", top: 10)) }
    return bundle(children)
}

private func choices(_ items: [String]) -> String {
    let list = items.map { JSON.object(["id": .string($0), "label": .string($0)]) }
    return bundle([part("menu", "choice", top: 10, ["items": .array(list)])])
}

/// Drives `first` in the host's driver, replacing it where `script` says, and returns what was last observed.
private func drive(
    _ first: String, _ script: (inout HostDrive, _ replace: (inout HostDrive, String) throws -> Void) throws -> Void
) throws -> Seen {
    let folder = try TemporaryFolder(prefix: "ooidget-bundle")
    try Data(first.utf8).write(to: folder.url.appendingPathComponent("view.bundle.json"))
    var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "view"))
    drive.open("page", 200, 160)
    drive.draw()
    var replaced = 0
    try script(&drive) { drive, next in
        replaced += 1
        let file = folder.url.appendingPathComponent("next\(replaced).json")
        try Data(next.utf8).write(to: file)
        drive.step("bundle", .string(file.path))
        drive.observe("replaced\(replaced)")
    }
    drive.draw()
    drive.observe("after")
    let seen = try drive.run()
    for number in 0..<replaced { #expect(seen["replaced\(number + 1)"]?.accepted == true) }
    return try #require(seen["after"])
}

@Suite(.serialized, .enabled(if: Window.canReplaceBundle, "needs a host built with host/patches"))
struct WindowBundleTests {
    @Test func anEditGoesOnInTheReplacedBundle() throws {
        let seen = try drive(form()) { drive, replace in
            drive.click(60, 20)
            drive.type("ab")
            try replace(&drive, form(value: "ab", extra: true))
            drive.type("cd")
        }
        #expect(seen.error == "")
        #expect(seen.editing)
        #expect(seen.commands.last?.contains(#""value":"abcd""#) == true, "\(seen.commands)")
    }

    @Test func aFieldShowsWhatTheAppGivesItAfterTyping() throws {
        let seen = try drive(form()) { drive, replace in
            drive.click(60, 20)
            drive.type("ab")
            try replace(&drive, form(value: "ab"))
            drive.click(40, 52)
            try replace(&drive, form())
            drive.click(60, 20)
            drive.type("c")
        }
        #expect(seen.error == "")
        #expect(seen.commands.last?.contains(#""value":"c""#) == true, "\(seen.commands)")
    }

    @Test func aChoiceFromAMenuOpenAsTheBundleChangesIsTheOneItSaid() throws {
        let seen = try drive(choices(["one", "two"])) { drive, replace in
            drive.click(40, 22)
            // (a choice comes before the two shown while their menu is open)
            try replace(&drive, choices(["zero", "one", "two"]))
            drive.key("Down")
            drive.key("Down")
            drive.key("Enter")
        }
        #expect(seen.error == "")
        #expect(seen.menu == "")
        #expect(seen.commands.last { $0.hasPrefix("pick") }?.contains(#""item":"two""#) == true, "\(seen.commands)")
    }

    @Test func aRootTheWaitingBundleLacksIsRefused() throws {
        let both = bundle([part("button", "add", top: 10)], extra: ["other": ["widget": ["size": [10, 10]]]])
        let folder = try TemporaryFolder(prefix: "ooidget-bundle")
        try Data(both.utf8).write(to: folder.url.appendingPathComponent("view.bundle.json"))
        let next = folder.url.appendingPathComponent("next.json")
        try Data(form().utf8).write(to: next)
        var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "view"))
        drive.open("page", 200, 160)
        drive.draw()
        drive.at("down", 40, 22)
        drive.step("bundle", .string(next.path))
        drive.step("root", ["root": "other"])
        drive.observe("asked")
        drive.at("up", 40, 22)
        drive.draw()
        drive.observe("after")
        let seen = try drive.run()
        #expect(seen["asked"]?.accepted == false)
        #expect(seen["after"]?.error == "")
        #expect(seen["after"]?.root == "page")
    }

    @Test func aClickUnderWayLandsBeforeTheBundleIsReplaced() throws {
        let seen = try drive(form()) { drive, replace in
            drive.at("down", 40, 52)
            try replace(&drive, form(extra: true))
            drive.at("up", 40, 52)
        }
        #expect(seen.error == "")
        #expect(seen.commands.contains { $0.hasPrefix("press") }, "\(seen.commands)")
    }

    @Test func aWindowKeepsItsFocusAsTheBundleChanges() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 160, bundle: form(extra: true), root: "page")
            defer { window.close() }
            // (a window never drawn is laid out first by a replaced bundle)
            try window.replaceBundle(form(value: "a", extra: true))
            try window.focus(.id("name"))
            let focused = try #require(window.focused)
            // The button before the field goes: the field keeps its place, and the focus.
            try window.replaceBundle(form())
            #expect(window.focused == focused)
        }
    }

    @Test func aBundleWithoutTheRootShownIsRefused() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 160, bundle: form(), root: "page")
            defer { window.close() }
            #expect(throws: OoidgetError.self) {
                try window.replaceBundle(#"{"spec":"0.1","components":{}}"#)
            }
        }
    }
}
