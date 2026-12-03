import Foundation
import Testing

@testable import OoidgetKit

/// The nested document the tests fill a slot with: a component with one rect layer, a state to patch, and a size of its
/// own (120 x 80, unlike the window's 200 x 100, so a read of it is plainly the document's).
private let documentBundle: JSON = [
    "components": [
        "panel": [
            // (its props: the patch the test merges must fit them)
            "interface": ["props": ["label": ["type": "string"]]],
            "widget": [
                "size": [120, 80],
                "state": ["label": "one"],
                "layers": [["shape": "rect", "effects": [["type": "fill", "color": "#112233"]]]],
            ],
        ]
    ]
]

/// The window's root: a widget with a slot over its whole area, as the host's own slot tests build one.
private let slotBundle: JSON = [
    "components": [
        "full": [
            "widget": [
                "size": [200, 100],
                "layers": [
                    ["shape": "rect", "effects": [["type": "fill", "color": "#101040"]]],
                    ["slot": "stage"],
                ],
            ]
        ]
    ]
]

/// The pick, command and size decodings without a window, and what a headless one takes of a document-filled slot. (A
/// headless window never draws a frame: the document's boxes and a pick off the drawn part need the host's driver, which
/// this test target has not. Its size, view, mode, state and error need no frame.)
@Suite struct WindowSlotDocumentsTests {
    @Test func pickOfAHitDecodes() {
        #expect(
            decodeSlotPick(#"{"hit":true,"path":"c1","use":"Text","layer":"body","layerKind":"text","box":[1,2,3,4]}"#)
                == SlotPick(
                    hit: true, path: "c1", use: "Text", layer: "body", layerKind: "text",
                    box: SlotBox(x: 1, y: 2, width: 3, height: 4)))
    }

    @Test func aLayerIndexIsReadAsText() {
        #expect(
            decodeSlotPick(#"{"hit":true,"layer":2}"#)?.layer == "2", "the host sends an index when a layer has no id")
        #expect(decodeSlotPick(#"{"hit":true,"layer":-1}"#)?.layer == nil)
        #expect(decodeSlotPick(#"{"hit":true,"layer":1.5}"#)?.layer == nil)
    }

    @Test func aMissCarriesNothing() {
        #expect(decodeSlotPick(#"{"hit":false}"#) == SlotPick(hit: false))
        #expect(
            decodeSlotPick(#"{"hit":false,"path":"c1","box":[1,2,3,4]}"#) == SlotPick(hit: false),
            "whatever else a miss has is not read")
    }

    @Test func pickWithMissingMembersDecodes() {
        #expect(decodeSlotPick(#"{"hit":true}"#) == SlotPick(hit: true), "a hit with nothing else is still a hit")
        #expect(decodeSlotPick(#"{"path":"c1"}"#) == SlotPick(hit: false), "no hit member is no hit")
        #expect(
            decodeSlotPick(#"{"hit":true,"box":[1,2]}"#) == SlotPick(hit: true),
            "a box that is not four numbers is none")
        #expect(decodeSlotPick("{}") == SlotPick(hit: false))
        #expect(decodeSlotPick("not json") == nil)
        #expect(decodeSlotPick("[]") == nil)
    }

    @Test func commandDecodesWithAndWithoutFrom() {
        #expect(
            decodeSlotCommand(#"{"method":"save","params":{"id":3},"from":"toolbar"}"#)
                == SlotCommand(method: "save", params: ["id": 3], from: "toolbar"))
        #expect(
            decodeSlotCommand(#"{"method":"save","params":{}}"#)
                == SlotCommand(method: "save", params: .object([:])))
        #expect(decodeSlotCommand(#"{"method":"save"}"#) == nil, "no params is no command")
        #expect(decodeSlotCommand(#"{"params":{}}"#) == nil, "no method is no command")
        #expect(decodeSlotCommand("{") == nil)
    }

    @Test func sizeDecodes() {
        #expect(decodeSize("[120,80]")?.width == 120)
        #expect(decodeSize("[120,80]")?.height == 80)
        #expect(decodeSize("[1]") == nil)
        #expect(decodeSize("[]") == nil)
        #expect(decodeSize(#"{"width":1,"height":2}"#) == nil)
        #expect(decodeSize("not json") == nil)
    }

    @Test func aDocumentIsFilledAndRead() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: slotBundle.text, root: "full")
            defer { window.close() }
            #expect(window.fillSlot("stage", bundle: documentBundle.text, root: "panel"))
            #expect(window.slotSize("stage")?.width == 120)
            #expect(window.slotSize("stage")?.height == 80)
            #expect(window.slotError("stage") == nil, "a document that drew nothing wrong has no error")
            #expect(window.viewSlot("stage", zoom: 1.5, panX: 0, panY: 0))
            #expect(window.viewSlot("stage", zoom: 0, panX: 0, panY: 0), "a zoom of 0 fits the document to its box")
            #expect(window.setSlotMode("stage", .app))
            #expect(window.setSlotMode("stage", .document))
        }
    }

    @Test func aRootWithStateIsPatchedAndReadBack() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: slotBundle.text, root: "full")
            defer { window.close() }
            #expect(window.fillSlot("stage", bundle: documentBundle.text, root: "panel"))
            #expect(window.slotState("stage")?["label"] == JSON.string("one"))
            #expect(window.updateSlot("stage", ["label": "two"]))
            #expect(window.slotState("stage")?["label"] == JSON.string("two"))
        }
    }

    @Test func aMalformedBundleIsRefusedAndKeepsTheFill() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: slotBundle.text, root: "full")
            defer { window.close() }
            #expect(window.fillSlot("stage", bundle: documentBundle.text, root: "panel"))
            #expect(!window.fillSlot("stage", bundle: "{", root: "panel"))
            #expect(window.slotSize("stage")?.width == 120, "the earlier document is still there")
            #expect(
                OoidgetError.last("the fill").description != "the fill: ", "the host said why it refused")
        }
    }

    @Test func pickOutsideIsAMiss() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: slotBundle.text, root: "full")
            defer { window.close() }
            #expect(window.fillSlot("stage", bundle: documentBundle.text, root: "panel"))
            #expect(window.pickSlot("stage", x: -100, y: -100)?.hit == false)
        }
    }

    @Test func aCommandHandlerIsLetGoWhenTheWindowCloses() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: slotBundle.text, root: "full")
            var heard: [SlotCommand] = []
            window.onSlotCommand { _, command in heard.append(command) }
            #expect(window.slotCommand != nil)
            window.close()
            #expect(window.slotCommand == nil, "a closed window keeps no handler")
            #expect(heard.isEmpty)
        }
    }
}
