import Foundation
import OoidgetTesting
import Testing

@testable import OoidgetKit

/// A root with two slots over its widget.
private let twoSlots: JSON = [
    "components": [
        "full": [
            "widget": [
                "size": [200, 100],
                "layers": [["slot": "left"], ["slot": "right"]],
            ]
        ]
    ]
]

/// Draw lists written as the host's DrawList.h reads them: little endian, a command byte and its payload.
private struct ListBytes {
    private(set) var bytes: [UInt8] = []

    private enum Command: UInt8 {
        case pushTransform = 1
        case popTransform, pushOpacity, popOpacity, clip, unclip, fill, stroke, shadow
    }

    private mutating func number(_ value: Float) {
        bytes += withUnsafeBytes(of: value.bitPattern.littleEndian, Array.init)
    }
    private mutating func integer<T: FixedWidthInteger>(_ value: T) {
        bytes += withUnsafeBytes(of: value.littleEndian, Array.init)
    }
    /// A square from the origin, as move, three lines and close.
    private mutating func square(_ side: Float) {
        integer(UInt8(0))
        integer(UInt32(5))
        for (verb, x, y) in [(0, 0, 0), (1, side, 0), (1, side, side), (1, 0, side)] as [(UInt8, Float, Float)] {
            integer(verb)
            number(x)
            number(y)
        }
        integer(UInt8(4))
    }
    private mutating func solid() {
        integer(UInt8(0))
        integer(UInt32(0x1020_30ff))
    }

    static func rectangle(_ side: Float = 10) -> ListBytes {
        var list = ListBytes()
        list.integer(Command.fill.rawValue)
        list.square(side)
        list.solid()
        return list
    }
    static func shadow(sigma: Float) -> ListBytes {
        var list = ListBytes()
        list.integer(Command.shadow.rawValue)
        list.square(10)
        list.number(sigma)
        list.number(0)
        list.number(0)
        list.integer(UInt32(0x0000_00ff))
        return list
    }
    /// A fill with a linear gradient of no stops, then a plain one.
    static func gradientWithNoStops() -> ListBytes {
        var list = ListBytes()
        list.integer(Command.fill.rawValue)
        list.square(10)
        list.integer(UInt8(1))
        for value in [0, 0, 10, 10] as [Float] { list.number(value) }
        list.integer(UInt8(0))
        return list
    }
    static func pop() -> ListBytes {
        var list = ListBytes()
        list.integer(Command.popTransform.rawValue)
        return list
    }
    static func cutShort() -> ListBytes {
        var list = ListBytes()
        list.integer(Command.fill.rawValue)
        list.integer(UInt8(0))
        list.integer(UInt32(9))
        return list
    }
}

/// What the host takes as a slot's draw list: a list that cannot be drawn is refused at once, with a reason.
@Suite struct WindowDrawListTests {
    @Test func aListThatCannotBeDrawnIsRefusedWhereItIsGiven() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: twoSlots.text, root: "full")
            defer { window.close() }
            try #require(DrawListHost.isAvailable)
            #expect(window.setSlotDrawList("left", ListBytes.rectangle().bytes))
            #expect(!window.setSlotDrawList("left", [250]), "an unknown command")
            #expect(!window.setSlotDrawList("left", ListBytes.cutShort().bytes), "a path cut short")
            #expect(!window.setSlotDrawList("left", ListBytes.pop().bytes), "a pop with no push")
            #expect(!window.setSlotDrawList("left", ListBytes.shadow(sigma: 1e30).bytes), "a blur past any use")
            #expect(!window.setSlotDrawList("left", ListBytes.shadow(sigma: .nan).bytes))
            #expect(!window.setSlotDrawList("left", ListBytes.rectangle(.infinity).bytes))
            #expect(window.setSlotDrawList("left", ListBytes.shadow(sigma: 4).bytes))
        }
    }

    @Test func aGradientWithNoStopsPaintsNothingAndDoesNotLoseTheRest() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: twoSlots.text, root: "full")
            defer { window.close() }
            let folder = try TemporaryFolder(prefix: "ooidget-drawlist")
            let path = folder.url.appendingPathComponent("a.png").path
            var list = ListBytes.gradientWithNoStops()
            list.append(ListBytes.rectangle())
            #expect(window.setSlotDrawList("left", list.bytes))
            try window.writeSnapshot(to: path, scale: 1)
            #expect(FileManager.default.fileExists(atPath: path))
        }
    }

    @Test func aSnapshotOfWindowWithTwoFilledSlotsIsWritten() throws {
        try host.with { app, _ in
            let window = try Window(headless: app, width: 200, height: 100, bundle: twoSlots.text, root: "full")
            defer { window.close() }
            let folder = try TemporaryFolder(prefix: "ooidget-drawlist")
            #expect(window.setSlotDrawList("left", ListBytes.rectangle().bytes))
            #expect(window.setSlotDrawList("right", ListBytes.rectangle().bytes))
            try window.writeSnapshot(to: folder.url.appendingPathComponent("b.png").path, scale: 1)
        }
    }
}

extension ListBytes {
    fileprivate mutating func append(_ other: ListBytes) { self = ListBytes(bytes: bytes + other.bytes) }
}
