import Foundation
import Testing

@testable import OoidgetKit

/// A root with a slot over its whole widget, as the host's own slot tests build one: the layers the host lays out, the
/// last of them the app's to fill.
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

/// The slots' decoding, without a window, and what a headless one takes: a fill from any thread, taken away again. (A
/// headless window never draws a frame, so it lays no slot out and is told none: the boxes need a shown window or the
/// host's driver, which this test target has not.)
@Suite struct WindowSlotsTests {
    @Test func slotBoxesDecode() {
        let slots = decodeSlots(#"{"stage":[10,20,300,150],"pad":[0,0,1,1]}"#)
        #expect(
            slots == [
                "stage": SlotBox(x: 10, y: 20, width: 300, height: 150),
                "pad": SlotBox(x: 0, y: 0, width: 1, height: 1),
            ])
        #expect(decodeSlots("not json").isEmpty, "malformed JSON is no slot at all")
        #expect(decodeSlots("[]").isEmpty)
        #expect(decodeSlots(#"{"stage":[1,2,3]}"#).isEmpty, "three numbers are no box")
        #expect(
            decodeSlots(#"{"stage":"x","pad":[0,0,1,1]}"#) == ["pad": SlotBox(x: 0, y: 0, width: 1, height: 1)],
            "a member that is not a box is dropped, not the others with it")
    }

    @Test func everyEventKindDecodes() {
        let all = SlotEvent.Modifiers(shift: true, ctrl: true, alt: true)
        let none = SlotEvent.Modifiers()
        #expect(
            decodeSlotEvent(#"{"type":"move","x":1,"y":2,"w":3,"h":4,"shift":true,"ctrl":true,"alt":true}"#)
                == .move(x: 1, y: 2, w: 3, h: 4, modifiers: all))
        #expect(
            decodeSlotEvent(#"{"type":"down","x":5,"y":6,"w":100,"h":50,"shift":false,"ctrl":false,"alt":false}"#)
                == .down(x: 5, y: 6, w: 100, h: 50, modifiers: none))
        #expect(
            decodeSlotEvent(#"{"type":"up","x":190,"y":170,"w":150,"h":100,"shift":false,"ctrl":false,"alt":false}"#)
                == .up(x: 190, y: 170, w: 150, h: 100, modifiers: none))
        #expect(
            decodeSlotEvent(#"{"type":"context","x":7,"y":8,"w":9,"h":10,"shift":false,"ctrl":false,"alt":false}"#)
                == .context(x: 7, y: 8, w: 9, h: 10, modifiers: none))
        #expect(
            decodeSlotEvent(
                #"{"type":"wheel","x":1,"y":2,"w":3,"h":4,"dx":0,"dy":1,"shift":true,"ctrl":false,"alt":false}"#)
                == .wheel(x: 1, y: 2, w: 3, h: 4, dx: 0, dy: 1, modifiers: .init(shift: true)))
        #expect(
            decodeSlotEvent(#"{"type":"key","key":65,"shift":false,"ctrl":false,"alt":false}"#)
                == .key(key: 65, modifiers: none))
        #expect(
            decodeSlotEvent(#"{"type":"keyup","key":65,"shift":false,"ctrl":false,"alt":false}"#)
                == .keyup(key: 65, modifiers: none))
        #expect(
            decodeSlotEvent(#"{"type":"char","text":"a","shift":false,"ctrl":false,"alt":false}"#)
                == .char(text: "a", modifiers: none))
        #expect(
            decodeSlotEvent(#"{"type":"leave","shift":false,"ctrl":false,"alt":false}"#) == .leave(modifiers: none))
        #expect(
            decodeSlotEvent(#"{"type":"cancel","shift":false,"ctrl":false,"alt":false}"#) == .cancel(modifiers: none))
        // (every event carries them, but an older or hand-written one without them is still read)
        #expect(decodeSlotEvent(#"{"type":"leave"}"#) == .leave(modifiers: none))
    }

    @Test func eventsItDoesNotKnowAreKeptAsJSON() {
        #expect(decodeSlotEvent(#"{"type":"pinch"}"#) == .unknown(["type": "pinch"]))
        #expect(decodeSlotEvent("3") == .unknown(.number(3)), "valid JSON that is no event object")
        #expect(decodeSlotEvent(#"{"x":1}"#) == .unknown(["x": 1]), "no type")
        #expect(
            decodeSlotEvent(#"{"type":"move","x":1}"#) == .unknown(["type": "move", "x": 1]),
            "a pointer event with no box")
        #expect(
            decodeSlotEvent(#"{"type":"wheel","x":1,"y":2,"w":3,"h":4}"#)
                == .unknown(["type": "wheel", "x": 1, "y": 2, "w": 3, "h": 4]),
            "a wheel with no notches")
        #expect(
            decodeSlotEvent(#"{"type":"key","key":"A"}"#) == .unknown(["type": "key", "key": "A"]),
            "a key that is no number")
    }

    @Test func malformedJSONIsNoEvent() {
        #expect(decodeSlotEvent("{") == nil)
        #expect(decodeSlotEvent("") == nil)
        #expect(decodeSlotEvent("nil") == nil)
    }

    @Test func aSlotIsFilledFromAnotherThreadAndCleared() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: slotBundle.text, root: "full")
            let pixels = UnsafeMutableRawBufferPointer.allocate(byteCount: 4, alignment: 4)
            pixels.copyBytes(from: [UInt8](repeating: 255, count: 4))
            defer { pixels.deallocate() }
            // (a render thread's fill, as a viewport makes them)
            let filled = DispatchQueue.global().sync {
                window.setSlotPixels(
                    "stage", rgba: UnsafeRawBufferPointer(pixels), width: 1, height: 1, bytesPerRow: 4, version: 1)
            }
            #expect(filled)
            #expect(window.clearSlot("stage"))
            #expect(!window.clearSlot("stage"), "no image left to take away")
            window.close()
            #expect(window.slots.isEmpty)
            #expect(!window.clearSlot("stage"), "a closed window takes no fill")
            #expect(
                !window.setSlotPixels(
                    "stage", rgba: UnsafeRawBufferPointer(pixels), width: 1, height: 1, bytesPerRow: 4, version: 2))
        }
    }
}
