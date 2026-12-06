import COoidgetApp
import Foundation

/// A slot filled with a draw list (ooidget-swift's host/patches until it lands upstream), for an app that lays out and
/// draws its own window. The host's calls are looked up as the app runs: over the stock host everything else builds and
/// links unchanged.
public enum DrawListHost {
    private typealias SlotList =
        @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, UnsafePointer<UInt8>?, Int) -> Int32
    private typealias SlotKeys = @convention(c) (OpaquePointer?, UnsafePointer<CChar>?) -> Int32
    private typealias Snapshot = @convention(c) (OpaquePointer?, Float, UnsafePointer<CChar>?) -> Int32
    private typealias Input = @convention(c) (OpaquePointer?, UnsafePointer<CChar>?) -> Int32
    private typealias LineWidth =
        @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, Float, Int32, Int32, UnsafePointer<CChar>?) -> Float

    private typealias ListAsset =
        @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, UnsafePointer<UInt8>?, Int) -> Int32
    private static let listAsset = hostSymbol("oo_window_list_asset", as: ListAsset.self)

    static func asset(_ window: OpaquePointer, _ name: String, _ bytes: Data?) -> Bool {
        guard let listAsset else { return false }
        guard let bytes else { return listAsset(window, name, nil, 0) != 0 }
        return bytes.withUnsafeBytes {
            listAsset(window, name, $0.bindMemory(to: UInt8.self).baseAddress, bytes.count) != 0
        }
    }

    private static let slotList = hostSymbol("oo_window_slot_draw_list", as: SlotList.self)
    private static let slotKeys = hostSymbol("oo_window_slot_keys", as: SlotKeys.self)
    private static let snapshot = hostSymbol("oo_window_snapshot_png", as: Snapshot.self)
    private static let lineWidth = hostSymbol("oo_app_line_width", as: LineWidth.self)
    private static let input = hostSymbol("oo_window_input", as: Input.self)

    /// Whether the host this runs on has the draw list's calls.
    public static var isAvailable: Bool { slotList != nil && slotKeys != nil && snapshot != nil && lineWidth != nil }

    /// Whether it also has `oo_window_input`, which `Window.sendInput` needs: drawing a window does not.
    public static var canSendInput: Bool { input != nil }

    static func send(_ window: OpaquePointer, _ event: String) -> Bool {
        input.map { $0(window, event) != 0 } ?? false
    }

    static func fill(_ window: OpaquePointer, _ slot: String, _ bytes: [UInt8]) -> Bool {
        guard let slotList else { return false }
        return bytes.withUnsafeBufferPointer { slotList(window, slot, $0.baseAddress, $0.count) != 0 }
    }
    static func keys(_ window: OpaquePointer, _ slot: String) -> Bool {
        slotKeys.map { $0(window, slot) != 0 } ?? false
    }
    static func write(_ window: OpaquePointer, _ path: String, _ scale: Double) -> Bool {
        snapshot.map { $0(window, Float(scale), path) != 0 } ?? false
    }
    static func width(
        _ app: OpaquePointer, _ text: String, _ family: String, _ size: Double, _ weight: Int, _ italic: Bool
    ) -> Double? {
        guard let lineWidth else { return nil }
        let width = lineWidth(app, family, Float(size), Int32(weight), italic ? 1 : 0, text)
        return width < 0 ? nil : Double(width)
    }
}

extension Window {
    /// A picture's file (PNG, JPEG...) that the window's lists may name; `nil` forgets it. A name keeps its first picture once
    /// drawn: a new picture needs a new name.
    @discardableResult public func setListAsset(_ name: String, _ bytes: Data?) -> Bool {
        handle.map { DrawListHost.asset($0, name, bytes) } ?? false
    }

    /// The slot filled with a draw list (the host's DrawList.h), replacing what filled it; its input then comes to
    /// `onSlotInput`. UI thread. False when the window is closed, or the host refused or has no draw lists.
    @discardableResult public func setSlotDrawList(_ slot: String, _ bytes: [UInt8]) -> Bool {
        handle.map { DrawListHost.fill($0, slot, bytes) } ?? false
    }

    /// The slot that has the keys from the start, and whenever no press has given them to another.
    @discardableResult public func takeKeys(_ slot: String) -> Bool {
        handle.map { DrawListHost.keys($0, slot) } ?? false
    }

    /// Input given to the window as its window system gives it, for driving a window with no one at it (a program's
    /// checks of itself, tests): it takes the way a person's takes, through the host's slots to `onSlotInput`. The
    /// event's `x` and `y` are the root's; `cancel` is the window losing the focus. A window never shown is laid out
    /// first. False when the window is closed, or the host refused or cannot. UI thread only (the call runs the window's
    /// own handlers, as its window system's message does); from another it traps rather than touch the host unguarded.
    @discardableResult public func sendInput(_ event: SlotEvent) -> Bool {
        precondition(Thread.current == uiThread, "Window.sendInput: the host's UI thread only")
        guard let handle, let text = Self.described(event) else { return false }
        return DrawListHost.send(handle, text)
    }

    /// The pointer brought to a point of the root, and the primary button pressed and released there, as `sendInput`
    /// gives them. False when any was refused.
    @discardableResult public func sendClick(x: Double, y: Double) -> Bool {
        let none = SlotEvent.Modifiers()
        return [
            SlotEvent.move(x: x, y: y, w: 0, h: 0, modifiers: none),
            .down(x: x, y: y, w: 0, h: 0, modifiers: none), .up(x: x, y: y, w: 0, h: 0, modifiers: none),
        ].allSatisfy { sendInput($0) }
    }

    /// The event as the host's call reads it.
    private static func described(_ event: SlotEvent) -> String? {
        var fields: [String: Any]
        let held: SlotEvent.Modifiers
        switch event {
        case .move(let x, let y, _, _, let modifiers): (fields, held) = (["type": "move", "x": x, "y": y], modifiers)
        case .down(let x, let y, _, _, let modifiers): (fields, held) = (["type": "down", "x": x, "y": y], modifiers)
        case .up(let x, let y, _, _, let modifiers): (fields, held) = (["type": "up", "x": x, "y": y], modifiers)
        case .context(let x, let y, _, _, let modifiers):
            (fields, held) = (["type": "context", "x": x, "y": y], modifiers)
        case .wheel(let x, let y, _, _, let dx, let dy, let modifiers):
            (fields, held) = (["type": "wheel", "x": x, "y": y, "dx": dx, "dy": dy], modifiers)
        case .key(let key, let modifiers): (fields, held) = (["type": "key", "key": key], modifiers)
        case .keyup(let key, let modifiers): (fields, held) = (["type": "keyup", "key": key], modifiers)
        case .char(let text, let modifiers): (fields, held) = (["type": "char", "text": text], modifiers)
        case .leave(let modifiers): (fields, held) = (["type": "leave"], modifiers)
        case .cancel: (fields, held) = (["type": "blur"], .init())
        case .unknown: return nil
        }
        fields.merge(["shift": held.shift, "ctrl": held.ctrl, "alt": held.alt]) { _, new in new }
        return (try? JSONSerialization.data(withJSONObject: fields)).map { String(decoding: $0, as: UTF8.self) }
    }

    /// The window's frame written as a PNG at `scale`, with no screen.
    public func writeSnapshot(to path: String, scale: Double) throws {
        guard let handle, DrawListHost.write(handle, path, scale) else { throw OoidgetError.last("snapshot \(path)") }
    }
}

extension Application {
    /// A line's width as a draw list draws it (shaped, in the face, weight and style); nil when it cannot be measured.
    public func lineWidth(_ text: String, family: String, size: Double, weight: Int, italic: Bool = false) -> Double? {
        DrawListHost.width(handle, text, family, size, weight, italic)
    }
}
