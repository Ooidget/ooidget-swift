import Foundation
import OoidgetTesting
import Testing

@testable import OoidgetKit

/// A form of two focusable buttons, each an entry with an id of its own, and a field.
private let formBundle: JSON = [
    "components": [
        "form": [
            "widget": [
                "size": [200, 100], "minSize": [200, 100], "layers": [],
                "children": [
                    ["use": "button", "id": "one", "frame": ["l": 10, "t": 10, "w": 60, "h": 28]],
                    ["use": "button", "id": "two", "frame": ["l": 100, "t": 10, "w": 60, "h": 28]],
                    ["use": "field", "id": "name", "frame": ["l": 10, "t": 50, "w": 150, "h": 28]],
                ],
            ]
        ],
        "button": [
            "widget": [
                "size": [60, 28], "focusable": true,
                "layers": [["shape": "rect", "effects": [["type": "fill", "color": "#d1d1d6"]]]],
            ]
        ],
        "field": [
            "widget": [
                "size": [150, 28], "focusable": true, "state": ["name": ""],
                "layers": [
                    [
                        "runs": [["text": "s.name"]], "box": [4, 4, 142, 20], "size": 13, "color": "#1d1d1f",
                        "input": ["text": true, "value": "s.name", "commit": "{ name: v }"],
                    ]
                ],
            ]
        ],
    ]
]

/// The keyboard focus and a multi-line input's keys: their types, the handlers a window keeps, and (through the host's
/// driver) the real thing in a drawn window. A headless window draws no frame of its own, so the node-finding calls go
/// through the driver, which does.
@Suite struct WindowFocusTests {
    @Test func targetsSayWhatTheHostTakes() {
        #expect(FocusTarget.id("two").json.text == #"{"id":"two"}"#)
        #expect(
            FocusTarget.id("label", slot: "stage", visible: true).json.text
                == #"{"id":"label","slot":"stage","visible":true}"#)
        #expect(FocusTarget.path("2/0.3").json.text == #"{"path":"2/0.3"}"#)
        #expect(FocusTarget.path("", slot: "stage").json.text == #"{"path":"","slot":"stage"}"#)
        #expect(FocusTarget.slot("stage").json.text == #"{"slot":"stage"}"#)
        #expect(FocusTarget.nothing.json == .null)
    }

    @Test func aFocusDecodes() {
        #expect(
            Focus(JSON(text: #"{"path":"2/0.3","use":"row","id":"r"}"#))
                == Focus(path: "2/0.3", use: "row", id: "r"))
        #expect(
            Focus(JSON(text: #"{"slot":"stage","path":"1"}"#)) == Focus(path: "1", slot: "stage"),
            "a slot's document has the keys")
        #expect(Focus(JSON(text: #"{"slot":"stage"}"#)) == Focus(path: "", slot: "stage"), "and nothing of it focused")
        #expect(Focus(JSON(text: "null")) == nil)
        #expect(Focus(nil) == nil)
    }

    @Test func anEditKeyAndStateDecode() throws {
        let key = try #require(
            EditKey(
                JSON(
                    text:
                        #"{"path":"4","id":"code","key":"Tab","shift":true,"ctrl":false,"alt":false,"text":"ab","caret":2,"anchor":0}"#
                )))
        #expect(key.key == "Tab" && key.shift && !key.ctrl && !key.alt && key.id == "code" && key.path == "4")
        #expect(key.text == "ab" && key.caret == 2 && key.anchor == 0 && key.selection == 0..<2)
        #expect(EditKey(JSON(text: #"{"key":"Tab"}"#)) == nil, "a key with no text is none")
        let state = try #require(EditState(JSON(text: #"{"path":"4","text":"héllo","caret":1,"anchor":3}"#)))
        #expect(state.selection == 1..<3 && state.id == nil && state.text == "héllo")
        #expect(EditState(JSON(text: "null")) == nil)
    }

    @Test func repliesSayWhatTheHostTakes() {
        #expect(EditKeyReply.default.json == nil)
        #expect(EditKeyReply.handled().json == .object([:]), "taken, nothing done")
        #expect(
            EditKeyReply.handled(text: "  ab", caret: 2, anchor: 0).json
                == ["text": "  ab", "caret": 2, "anchor": 0])
        #expect(EditKeyReply.handled(caret: 1).json == ["caret": 1])
    }

    @Test func theWindowAnswersTheHostsKeyWithTheHandlers() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: formBundle.text, root: "form")
            defer { window.close() }
            let event =
                #"{"path":"4","key":"Tab","shift":false,"ctrl":false,"alt":false,"text":"ab","caret":2,"anchor":2}"#
            #expect(window.askedEditKey(event) == nil, "no handler: the input's own")
            var heard: [EditKey] = []
            window.onEditKey { key in
                heard.append(key)
                return key.shift ? .default : .handled(text: key.text + "  ", caret: key.caret + 2)
            }
            let answer = try #require(window.askedEditKey(event))
            #expect(JSON(text: String(cString: answer)) == ["text": "ab  ", "caret": 4])
            #expect(heard.first?.key == "Tab" && heard.first?.caret == 2)
            #expect(window.askedEditKey(event.replacingOccurrences(of: "false", with: "true")) == nil, "default")
            #expect(window.askedEditKey("not json") == nil, "a key that cannot be read is the input's own")
            #expect(heard.count == 2)
            window.onEditKey(nil)
            #expect(window.askedEditKey(event) == nil, "no handler again")
        }
    }

    @Test func nothingIsFocusedInAWindowNotYetDrawn() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: formBundle.text, root: "form")
            #expect(window.focused == nil && window.edit == nil)
            var moves = 0
            window.onFocus { _ in moves += 1 }
            #expect(throws: OoidgetError.self) { try window.focus(.id("one")) }
            #expect(throws: OoidgetError.self) { try window.focus(.slot("stage")) }
            #expect(throws: OoidgetError.self) { try window.focus(.path("0", slot: "stage")) }
            #expect(window.focused == nil && moves == 0, "a refused focus is not a move")
            window.close()
            try window.focus(.id("one"))
            #expect(window.focused == nil && window.edit == nil, "a closed window: nothing, and no error")
            window.onFocus { _ in }
            window.onEditKey { _ in .default }
        }
    }

    @Test func theDriverMovesAndReadsTheFocus() throws {
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        try Data(formBundle.text.utf8).write(to: folder.url.appendingPathComponent("form.bundle.json"))
        var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "form"))
        drive.open("form", 200, 100)
        drive.draw()
        drive.observe("start")
        drive.focus(.id("two"))
        drive.observe("two")
        drive.key("Shift+Tab")
        drive.observe("back")
        drive.focus(.id("nobody"))
        drive.observe("refused")
        drive.focus(.nothing)
        drive.observe("none")
        let seen = try drive.run()
        #expect(seen["start"]?.focusNode == nil)
        #expect(seen["two"]?.focusNode == Focus(path: "1", use: "button", id: "two"))
        #expect(seen["two"]?.accepted == true)
        #expect(seen["back"]?.focusNode?.id == "one", "Tab goes on from where the app put the focus")
        #expect(seen["refused"]?.accepted == false)
        #expect(seen["refused"]?.focusError.contains("nobody") == true)
        #expect(seen["refused"]?.focusNode?.id == "one", "the focus stays")
        #expect(seen["none"]?.focusNode == nil)
        #expect(
            seen["none"]?.focusChanges == [
                Focus(path: "1", use: "button", id: "two"), Focus(path: "0", use: "button", id: "one"), nil,
            ],
            "each move told once, the refused one none")
    }
}
