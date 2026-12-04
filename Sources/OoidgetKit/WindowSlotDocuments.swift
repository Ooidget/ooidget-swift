import COoidgetApp
import Foundation

/// Who has the pointer and keys over a slot filled with a document: the document itself, or the app alone through
/// `onSlotInput` while the document is inert - an editor's select and move tools, which drive it by its boxes and
/// `pickSlot`. Of a document that has them, `onSlotInput` is told only a wheel turn, a key press or a release it did not use.
public enum SlotMode: Int, Sendable {
    case document = 0
    case app = 1
}

/// What `pickSlot` found under a point on a document-filled slot, in the nested root's own design units. A miss has
/// `hit` false and nothing else.
public struct SlotPick: Equatable, Sendable {
    public var hit: Bool
    /// The part's path in the nested root.
    public var path: String?
    /// The component the part is of.
    public var use: String?
    /// The layer's id, or its index in the component as text when the host has no id for it.
    public var layer: String?
    public var layerKind: String?
    /// The part's box.
    public var box: SlotBox?

    public init(
        hit: Bool, path: String? = nil, use: String? = nil, layer: String? = nil, layerKind: String? = nil,
        box: SlotBox? = nil
    ) {
        self.hit = hit
        self.path = path
        self.use = use
        self.layer = layer
        self.layerKind = layerKind
        self.box = box
    }
}

/// A command a document-filled slot raised, as `onSlotCommand` tells it: `method` its `$cmd`, `params` its `$args`, and
/// `from`, when the host says, the layer that raised it.
public struct SlotCommand: Equatable, Sendable {
    public var method: String
    public var params: JSON
    public var from: String?

    public init(method: String, params: JSON, from: String? = nil) {
        self.method = method
        self.params = params
        self.from = from
    }
}

/// What `oo_window_slot_get` is asked for (ooidget_app.h): its values 1 and 2 are the host's own.
private enum SlotGet: Int32 {
    case state = 0
    case boxes = 3
    case error = 4
    case size = 5
}

/// A layer as text: the host sends its id as a string, or its index in the component as a whole number ("0").
private func layerText(_ value: JSON?) -> String? {
    if let text = value?.string { return text }
    guard let number = value?.number, number >= 0, number == number.rounded(), number < 1e9 else { return nil }
    return String(Int(number))
}

/// The host's pick JSON as a pick; nil when the text is not a JSON object. A pick without `"hit": true` is a miss, and a
/// miss carries nothing even when the host adds members to it.
func decodeSlotPick(_ text: String) -> SlotPick? {
    guard let json = JSON(text: text), case .object(let fields) = json else { return nil }
    guard fields["hit"]?.bool == true else { return SlotPick(hit: false) }
    return SlotPick(
        hit: true, path: fields["path"]?.string, use: fields["use"]?.string,
        layer: layerText(fields["layer"]), layerKind: fields["layerKind"]?.string, box: fields["box"].flatMap(slotBox))
}

/// The host's command JSON as a command; nil when it is not one the app can act on (no method or no params), so a
/// malformed one is dropped rather than delivered half read.
func decodeSlotCommand(_ text: String) -> SlotCommand? {
    guard let json = JSON(text: text), case .object(let fields) = json, let method = fields["method"]?.string,
        let params = fields["params"]
    else { return nil }
    return SlotCommand(method: method, params: params, from: fields["from"]?.string)
}

/// The host's [w, h] as a size; nil when it is not two numbers (the host sends them when it answers).
func decodeSize(_ text: String) -> (width: Double, height: Double)? {
    guard case .array(let size)? = JSON(text: text), size.count == 2, let width = size[0].number,
        let height = size[1].number
    else { return nil }
    return (width, height)
}

extension Window {
    /// The slot filled with another document - a nested root of `bundle` with its own state, focus and clock - drawn by
    /// the host, clipped to the slot's box, with its own input; it replaces any earlier fill, pixels or document. `bundle`
    /// is the bundle's JSON text, `state` its initial state (nil: its own). UI thread only. False when the window is
    /// closed or the host refused (its reason said on standard error, as `setSlotPixels`'s).
    @discardableResult public func fillSlot(
        _ slot: String, bundle: String, root: String, state: JSON? = nil
    ) -> Bool {
        guard let handle else { return false }
        guard oo_window_slot_document(handle, slot, bundle, root, state?.text) != 0 else { return slotRefused(slot) }
        return true
    }

    /// How the document in the slot is drawn, until changed: its root at `zoom` (1: one of its design units to one of
    /// the window root's; <= 0: the whole root fitted into the box and centred), its top left `panX`, `panY` from the
    /// box's in the window root's units (ignored when fitted). UI thread only.
    @discardableResult public func viewSlot(_ slot: String, zoom: Double, panX: Double, panY: Double) -> Bool {
        guard let handle else { return false }
        guard oo_window_slot_view(handle, slot, Float(zoom), Float(panX), Float(panY)) != 0 else {
            return slotRefused(slot)
        }
        return true
    }

    /// Who has the pointer and keys over the slot: the document (the default) or the app alone, the document inert. UI
    /// thread only.
    @discardableResult public func setSlotMode(_ slot: String, _ mode: SlotMode) -> Bool {
        guard let handle else { return false }
        guard oo_window_slot_mode(handle, slot, Int32(mode.rawValue)) != 0 else { return slotRefused(slot) }
        return true
    }

    /// A patch merged into the document's root state, checked against its props - all or none; redrawn. UI thread only.
    /// False when the window is closed or the host refused (its reason said on standard error).
    @discardableResult public func updateSlot(_ slot: String, _ patch: JSON) -> Bool {
        guard let handle else { return false }
        guard oo_window_slot_set_state(handle, slot, patch.text) != 0 else { return slotRefused(slot) }
        return true
    }

    /// The document's root state; nil once closed or when the host cannot say.
    public func slotState(_ slot: String) -> JSON? {
        guard let handle, let text = oo_window_slot_get(handle, slot, SlotGet.state.rawValue) else { return nil }
        return JSON(text: String(cString: text))
    }

    /// What the document shows, each part's box in its root's own design units, as the last frame drew them; empty when
    /// it has none or the window is closed.
    public func slotBoxes(_ slot: String) -> [String: SlotBox] {
        guard let handle, let text = oo_window_slot_get(handle, slot, SlotGet.boxes.rawValue) else { return [:] }
        return decodeSlots(String(cString: text))
    }

    /// The document's root size, in its own design units; nil once closed or when the host cannot say.
    public func slotSize(_ slot: String) -> (width: Double, height: Double)? {
        guard let handle, let text = oo_window_slot_get(handle, slot, SlotGet.size.rawValue) else { return nil }
        return decodeSize(String(cString: text))
    }

    /// The error text of the document's last script or draw; nil when it had none (or the window is closed).
    public func slotError(_ slot: String) -> String? {
        guard let handle, let text = oo_window_slot_get(handle, slot, SlotGet.error.rawValue) else { return nil }
        let error = String(cString: text)
        return error.isEmpty ? nil : error
    }

    /// What is at `x`, `y` of the document's root - in its own design units, as the last frame drew it - or a miss.
    /// Nil only when the host cannot answer (the window is closed, or the slot holds no document).
    public func pickSlot(_ slot: String, x: Double, y: Double) -> SlotPick? {
        guard let handle, let text = oo_window_slot_pick(handle, slot, Float(x), Float(y)) else { return nil }
        return decodeSlotPick(String(cString: text))
    }

    /// A handler for the commands a document-filled slot raises, on the UI thread once the input or frame that raised
    /// them has returned. Replaces any earlier handler, and is cleared when the window closes.
    public func onSlotCommand(_ handler: @escaping (_ slot: String, _ command: SlotCommand) -> Void) {
        slotCommand = handler
        guard let handle else { return }
        oo_window_on_slot_command(
            handle,
            { ctx, slot, command in
                guard let slot, let command, let decoded = decodeSlotCommand(String(cString: command)) else {
                    return
                }
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                window.slotCommand?(String(cString: slot), decoded)
            }, Unmanaged.passUnretained(self).toOpaque())
    }
}

/// A refused UI-thread slot call: its reason said on standard error, as the pixel fill's is, and false for the caller.
private func slotRefused(_ slot: String) -> Bool {
    let refused = OoidgetError.last("slot \(slot)")
    FileHandle.standardError.write(Data("ooidget: \(refused)\n".utf8))
    return false
}
