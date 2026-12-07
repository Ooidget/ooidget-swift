public import Foundation
public import OoidgetKit

/// A Mac's virtual key codes against the host's (which are Windows'), and the characters AppKit gives each key.
public enum _MacKeys {
    public static let noKey: UInt16 = 0xffff

    struct Key {
        let host: Int
        let mac: UInt16
        let characters: String
        /// What the host and AppKit make of such a key.
        let kind: Kind
    }

    /// A key the host follows with the text it typed, one that types nothing, or one that only holds a modifier.
    enum Kind { case typing, command, modifier }

    private static let letters: [UInt16] = [
        0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6,
    ]
    private static let digits: [UInt16] = [29, 18, 19, 20, 21, 23, 22, 26, 28, 25]
    private static let marks: [(Int, UInt16, String)] = [
        (186, 41, ";"), (187, 24, "="), (188, 43, ","), (189, 27, "-"), (190, 47, "."), (191, 44, "/"), (192, 50, "`"),
        (219, 33, "["), (220, 42, "\\"), (221, 30, "]"), (222, 39, "'"), (32, 49, " "),
    ]
    private static let commands: [(Int, UInt16, String)] = [
        (8, 51, "\u{7f}"), (9, 48, "\t"), (13, 36, "\r"), (27, 53, "\u{1b}"), (33, 116, "\u{f72c}"),
        (34, 121, "\u{f72d}"), (35, 119, "\u{f72b}"), (36, 115, "\u{f729}"), (37, 123, "\u{f702}"),
        (38, 126, "\u{f700}"), (39, 124, "\u{f703}"), (40, 125, "\u{f701}"), (46, 117, "\u{f728}"),
        // (a PC's Pause and Insert are a Mac keyboard's F15 and Help)
        (19, 113, "\u{f712}"), (45, 114, "\u{f746}"),
    ]
    private static let functions: [UInt16] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
    private static let keypad: [UInt16] = [82, 83, 84, 85, 86, 87, 88, 89, 91, 92]
    /// Shift, Control (the desktop's: a Mac's Command), Alt (Option), Caps Lock and the two Super keys (Command too).
    private static let modifiers: [(Int, UInt16)] = [(16, 56), (17, 55), (18, 58), (20, 57), (91, 55), (92, 54)]

    static let keys: [Key] =
        zip(0..., letters).map {
            Key(host: 65 + $0, mac: $1, characters: String(UnicodeScalar(UInt8(97 + $0))), kind: .typing)
        }
        + zip(0..., digits).map { Key(host: 48 + $0, mac: $1, characters: String($0), kind: .typing) }
        + zip(0..., keypad).map { Key(host: 96 + $0, mac: $1, characters: String($0), kind: .typing) }
        + marks.map { Key(host: $0.0, mac: $0.1, characters: $0.2, kind: .typing) }
        + commands.map { Key(host: $0.0, mac: $0.1, characters: $0.2, kind: .command) }
        // (F1 on: the characters AppKit gives the function keys, from U+F704)
        + zip(0..., functions).map {
            Key(host: 112 + $0, mac: $1, characters: String(UnicodeScalar(0xf704 + $0)!), kind: .command)
        }
        + modifiers.map { Key(host: $0.0, mac: $0.1, characters: "", kind: .modifier) }

    static let byHost = Dictionary(uniqueKeysWithValues: keys.map { ($0.host, $0) })

    /// The host's code of the key that types a character (the main keys before the keypad's); nil for none.
    public static func host(typing character: Character) -> Int? {
        let wanted = String(character).lowercased()
        return keys.first { $0.kind != .modifier && $0.characters == wanted && !(96...105).contains($0.host) }?.host
    }
    // (Control and the left Super key are one Mac key)
    private static let byMac = Dictionary(keys.map { ($0.mac, $0) }) { first, _ in first }

    /// The host's key for a Mac's code.
    public static func hostKey(_ code: UInt16) -> Int? { byMac[code]?.host }
}

/// The host's input over a window's one slot as AppKit's events. The desktop's Control stands for the Mac's Command,
/// as the key its shortcuts take; Alt for Option.
@MainActor public struct _InputTranslator {
    private var buttonDown = false
    private var clicks = 0
    private var lastDown: (at: CGPoint, time: TimeInterval)?
    /// A key whose text is still to come.
    private var typing: _MacKeys.Key?
    /// Presses this close together in place and time count as one more click.
    private static let reach = 4.0
    private static let pause = 0.5

    public init() {}

    fileprivate static func flags(_ held: SlotEvent.Modifiers) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if held.shift { flags.insert(.shift) }
        if held.ctrl { flags.insert(.command) }
        if held.alt { flags.insert(.option) }
        return flags
    }

    /// The events a slot's event comes to for `window`, whose content is the slot.
    public mutating func events(
        for event: SlotEvent, in window: NSWindow, time: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) -> [NSEvent] {
        let maker = Maker(window: window, time: time)
        switch event {
        case .move, .down, .up, .context, .wheel, .leave: return pointer(event, maker)
        case .key, .char, .keyup: return keyboard(event, maker)
        case .cancel:
            buttonDown = false
            return []
        case .unknown: return []
        }
    }

    /// Events of one window at one time.
    private struct Maker {
        let window: NSWindow
        let time: TimeInterval

        @MainActor func event(
            _ type: NSEvent.EventType, _ held: SlotEvent.Modifiers, x: Double = 0, y: Double = 0
        ) -> NSEvent {
            let location = CGPoint(x: x, y: Double(window._contentSize.height) - y)
            return NSEvent(
                _type: type, window: window, location: location, modifiers: _InputTranslator.flags(held),
                timestamp: time)
        }

        /// A modifier key gone down or up.
        @MainActor func changed(_ key: _MacKeys.Key, _ held: SlotEvent.Modifiers) -> NSEvent {
            event(.flagsChanged, held)._typed(keyCode: key.mac, characters: "")
        }
    }

    private mutating func pointer(_ event: SlotEvent, _ maker: Maker) -> [NSEvent] {
        switch event {
        case .move(let x, let y, _, _, let held):
            let type: NSEvent.EventType = buttonDown ? .leftMouseDragged : .mouseMoved
            return [maker.event(type, held, x: x, y: y)._clicked(buttonDown ? clicks : 0)]
        case .down(let x, let y, _, _, let held):
            buttonDown = true
            count(CGPoint(x: x, y: y), maker.time)
            return [maker.event(.leftMouseDown, held, x: x, y: y)._clicked(clicks)]
        case .up(let x, let y, _, _, let held):
            buttonDown = false
            return [maker.event(.leftMouseUp, held, x: x, y: y)._clicked(clicks)]
        case .context(let x, let y, _, _, let held):
            // (the host tells of the secondary button as it comes up)
            return [NSEvent.EventType.rightMouseDown, .rightMouseUp].map {
                maker.event($0, held, x: x, y: y)._clicked(1)
            }
        case .wheel(let x, let y, _, _, let dx, let dy, let held):
            return [maker.event(.scrollWheel, held, x: x, y: y)._scrolled(x: dx, y: dy)]
        case .leave(let held): return [maker.event(.mouseExited, held, x: -1, y: -1)]
        default: return []
        }
    }

    private mutating func keyboard(_ event: SlotEvent, _ maker: Maker) -> [NSEvent] {
        switch event {
        case .key(let code, let held): return pressed(code, held, maker)
        case .char(let text, let held):
            defer { typing = nil }
            guard !held.ctrl else { return [] }
            return [maker.event(.keyDown, held)._typed(keyCode: typing?.mac ?? _MacKeys.noKey, characters: text)]
        case .keyup(let code, let held):
            guard let key = _MacKeys.byHost[code] else { return [] }
            if key.kind == .modifier { return [maker.changed(key, held)] }
            return [maker.event(.keyUp, held)._typed(keyCode: key.mac, characters: key.characters)]
        default: return []
        }
    }

    /// A key gone down: a modifier's change, a key that types waited for its text, or a key with a meaning of its own.
    private mutating func pressed(_ code: Int, _ held: SlotEvent.Modifiers, _ maker: Maker) -> [NSEvent] {
        guard let key = _MacKeys.byHost[code] else {
            typing = nil
            return []
        }
        if key.kind == .modifier { return [maker.changed(key, held)] }
        // (its text is waited for, unless none comes: with Control, or with Alt, which Linux and Windows make a
        //  system character that no slot gets)
        typing = key.kind == .typing && !held.ctrl && !held.alt ? key : nil
        guard typing == nil else { return [] }
        // (what Option would make of the key is the Mac layout's to say: nothing is made up)
        let text = held.alt && !held.ctrl && key.kind == .typing ? "" : key.characters
        return [maker.event(.keyDown, held)._typed(keyCode: key.mac, characters: text, ignoring: key.characters)]
    }

    private mutating func count(_ at: CGPoint, _ time: TimeInterval) {
        let again = lastDown.map {
            time - $0.time <= Self.pause && abs(at.x - $0.at.x) <= Self.reach && abs(at.y - $0.at.y) <= Self.reach
        }
        clicks = again == true ? clicks + 1 : 1
        lastDown = (at, time)
    }
}
