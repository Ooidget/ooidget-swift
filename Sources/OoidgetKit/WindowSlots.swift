import COoidgetApp
import Foundation

/// A region of a window's UI the app fills: its box in the root's design units, as the host laid it out. The root names
/// it with a layer `{ "slot": name }`; the host draws a placeholder in it until the app fills it with pixels.
public struct SlotBox: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// What happens on a filled slot: the pointer and the keys that fall on it, as `oo_window_on_slot_input` tells them. A
/// press that begins on a slot is the slot's until its button is up, wherever the pointer goes, so its x and y may then
/// fall outside 0..w, 0..h.
public enum SlotEvent: Equatable, Sendable {
    /// The modifiers held as the event came; each event carries them, whether or not it uses them.
    public struct Modifiers: Equatable, Sendable {
        public var shift: Bool
        public var ctrl: Bool
        public var alt: Bool

        public init(shift: Bool = false, ctrl: Bool = false, alt: Bool = false) {
            self.shift = shift
            self.ctrl = ctrl
            self.alt = alt
        }

        init(_ fields: [String: JSON]) {
            self.init(
                shift: fields["shift"]?.bool ?? false, ctrl: fields["ctrl"]?.bool ?? false,
                alt: fields["alt"]?.bool ?? false)
        }
    }

    /// The pointer at x, y within the slot, whose box is w x h.
    case move(x: Double, y: Double, w: Double, h: Double, modifiers: Modifiers)
    /// The primary button pressed on the slot.
    case down(x: Double, y: Double, w: Double, h: Double, modifiers: Modifiers)
    /// The primary button released.
    case up(x: Double, y: Double, w: Double, h: Double, modifiers: Modifiers)
    /// The secondary button released.
    case context(x: Double, y: Double, w: Double, h: Double, modifiers: Modifiers)
    /// Notches of the wheel: + UP (`dy`, a wheel turned away from you, as a Windows wheel message) or right (`dx`).
    case wheel(x: Double, y: Double, w: Double, h: Double, dx: Double, dy: Double, modifiers: Modifiers)
    /// A virtual key pressed (`key`) or released (`keyup`).
    case key(key: Int, modifiers: Modifiers)
    case keyup(key: Int, modifiers: Modifiers)
    /// The text a key typed.
    case char(text: String, modifiers: Modifiers)
    /// The pointer left the slot (for another, the root, or the window).
    case leave(modifiers: Modifiers)
    /// A press under way will not end: the window lost the focus, or its root went.
    case cancel(modifiers: Modifiers)
    /// An event this API does not know: its JSON as the host gave it, so a newer host's events are not lost.
    case unknown(JSON)
}

/// The host's slots JSON, `{ "name": [x, y, w, h], ... }`, as boxes. Text that is not that, and a member that is not
/// four numbers, is dropped rather than made into a box it never had.
func decodeSlots(_ text: String) -> [String: SlotBox] {
    guard case .object(let members)? = JSON(text: text) else { return [:] }
    return members.compactMapValues(slotBox)
}

/// A member of a box map as a box. Internal so the document wrappers decode a pick's `box` the same way.
func slotBox(_ value: JSON) -> SlotBox? {
    guard case .array(let box) = value, box.count == 4,
        let x = box[0].number, let y = box[1].number, let w = box[2].number, let h = box[3].number
    else { return nil }
    return SlotBox(x: x, y: y, width: w, height: h)
}

/// The host's slot event JSON as an event. Nil only when the text is not JSON at all: the host always sends JSON, so this
/// keeps a malformed one from trapping rather than reporting it.
func decodeSlotEvent(_ text: String) -> SlotEvent? {
    guard let json = JSON(text: text) else { return nil }
    guard case .object(let fields) = json, let type = fields["type"]?.string else { return .unknown(json) }
    let modifiers = SlotEvent.Modifiers(fields)
    switch type {
    case "move", "down", "up", "context", "wheel":
        return pointerEvent(type, fields, modifiers, unknown: json)
    case "key", "keyup":
        return keyEvent(type, fields, modifiers, unknown: json)
    case "char":
        return fields["text"]?.string.map { .char(text: $0, modifiers: modifiers) } ?? .unknown(json)
    case "leave":
        return .leave(modifiers: modifiers)
    case "cancel":
        return .cancel(modifiers: modifiers)
    default:
        return .unknown(json)
    }
}

private func pointerEvent(
    _ type: String, _ fields: [String: JSON], _ modifiers: SlotEvent.Modifiers, unknown: JSON
) -> SlotEvent {
    guard let x = fields["x"]?.number, let y = fields["y"]?.number, let w = fields["w"]?.number,
        let h = fields["h"]?.number
    else { return .unknown(unknown) }
    switch type {
    case "move": return .move(x: x, y: y, w: w, h: h, modifiers: modifiers)
    case "down": return .down(x: x, y: y, w: w, h: h, modifiers: modifiers)
    case "up": return .up(x: x, y: y, w: w, h: h, modifiers: modifiers)
    case "context": return .context(x: x, y: y, w: w, h: h, modifiers: modifiers)
    default:
        guard let dx = fields["dx"]?.number, let dy = fields["dy"]?.number else { return .unknown(unknown) }
        return .wheel(x: x, y: y, w: w, h: h, dx: dx, dy: dy, modifiers: modifiers)
    }
}

private func keyEvent(
    _ type: String, _ fields: [String: JSON], _ modifiers: SlotEvent.Modifiers, unknown: JSON
) -> SlotEvent {
    guard let number = fields["key"]?.number, number.isFinite, number == number.rounded(),
        abs(number) <= Double(Int32.max)
    else { return .unknown(unknown) }
    let key = Int(number)
    return type == "key" ? .key(key: key, modifiers: modifiers) : .keyup(key: key, modifiers: modifiers)
}

/// The window's handle for the slot calls that may come from any thread. `Window.handle` belongs to the UI thread alone;
/// this copy is behind a lock, so a fill racing the close sees either the window or nil, never a freed one.
final class SlotTarget: @unchecked Sendable {
    private let lock = NSLock()
    private var handle: OpaquePointer?

    init(_ handle: OpaquePointer) { self.handle = handle }

    func closed() {
        lock.lock()
        handle = nil
        lock.unlock()
    }

    /// `body` with the window while it is open; nil once closed. The lock is held through `body`, so the window cannot go
    /// while the host is reading its pixels.
    func withHandle<T>(_ body: (OpaquePointer) -> T) -> T? {
        lock.lock()
        defer { lock.unlock() }
        return handle.map(body)
    }
}

extension Window {
    /// The slots the root shows now, each with its box in design units; empty when it has none or the window is closed.
    public var slots: [String: SlotBox] {
        guard let handle, let text = oo_window_slots(handle) else { return [:] }
        return decodeSlots(String(cString: text))
    }

    /// A handler for the root's slots and their boxes, on the UI thread once a frame after they change; empty when the
    /// root shows none. Replaces any earlier handler, and is cleared when the window closes.
    public func onSlots(_ handler: @escaping ([String: SlotBox]) -> Void) {
        slotsChanged = handler
        guard let handle else { return }
        oo_window_on_slots(
            handle,
            { ctx, slots in
                guard let slots else { return }
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                window.slotsChanged?(decodeSlots(String(cString: slots)))
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    /// A handler for the pointer and keys on a slot the app has filled, on the UI thread as the input comes. Replaces any
    /// earlier handler, and is cleared when the window closes. Malformed JSON (which the host does not send) is dropped.
    public func onSlotInput(_ handler: @escaping (_ slot: String, _ event: SlotEvent) -> Void) {
        slotInput = handler
        guard let handle else { return }
        oo_window_on_slot_input(
            handle,
            { ctx, slot, event in
                guard let slot, let event, let decoded = decodeSlotEvent(String(cString: event)) else { return }
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                window.slotInput?(String(cString: slot), decoded)
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    /// The slot filled with an image: `width` x `height` straight-alpha RGBA, rows `bytesPerRow` bytes apart (at least
    /// 4 x width), stretched over its box; the pixels are copied before this returns. A new image needs a new `version`:
    /// the one the slot already has is the same image, so nothing is copied or drawn again. Callable from any thread.
    /// False when the window is closed or the host refused (its reason is written to standard error, as `update`'s).
    @discardableResult public func setSlotPixels(
        _ slot: String, rgba: UnsafeRawBufferPointer, width: Int, height: Int, bytesPerRow: Int, version: UInt64
    ) -> Bool {
        let filled = slotTarget.withHandle {
            oo_window_slot_pixels(
                $0, slot, rgba.baseAddress?.assumingMemoryBound(to: UInt8.self), Int32(width), Int32(height),
                Int32(bytesPerRow), version)
        }
        guard let filled else { return false }
        guard filled == 0 else { return true }
        let refused = OoidgetError.last("slot \(slot)")
        FileHandle.standardError.write(Data("ooidget: \(refused)\n".utf8))
        return false
    }

    /// The slot's image taken away: its placeholder drawn again, and its input the root's. Callable from any thread.
    /// False when it had no image (or the window is closed).
    @discardableResult public func clearSlot(_ slot: String) -> Bool {
        slotTarget.withHandle { oo_window_slot_clear($0, slot) != 0 } ?? false
    }
}
