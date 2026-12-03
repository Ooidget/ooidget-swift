import COoidgetApp
import Foundation

/// Where the keyboard focus goes (`Window.focus`): a node of the root by the `id` its entry has in the document, or by
/// path, or into the document that fills a slot, or nowhere.
public enum FocusTarget: Equatable, Sendable {
    /// The first shown instance whose entry's `key`, else `id`, is `id` - in the root, or in the document filling `slot`.
    /// `visible`: the focus ring shown, as after a key; else as it was (a click's has none).
    case id(String, slot: String? = nil, visible: Bool = false)
    /// The node at `path` (a handler's `$focus` path: "2/0.3"; "" the root itself) - in the root, or in a slot's document.
    case path(String, slot: String? = nil, visible: Bool = false)
    /// The keys to the document filling the slot, its own focus as it is.
    case slot(String)
    /// Nothing focused.
    case nothing

    /// The target as the host's `oo_window_focus` takes it.
    public var json: JSON {
        switch self {
        case .id(let id, let slot, let visible): return Self.node("id", id, slot, visible)
        case .path(let path, let slot, let visible): return Self.node("path", path, slot, visible)
        case .slot(let slot): return ["slot": .string(slot)]
        case .nothing: return .null
        }
    }

    private static func node(_ member: String, _ value: String, _ slot: String?, _ visible: Bool) -> JSON {
        var object: [String: JSON] = [member: .string(value)]
        if let slot { object["slot"] = .string(slot) }
        if visible { object["visible"] = .bool(true) }
        return .object(object)
    }
}

/// The focused node, as the host reports it.
public struct Focus: Equatable, Sendable {
    /// Its path in its document ("" the root).
    public var path: String
    /// Its component, when it is an instance of one.
    public var use: String?
    /// Its entry's `key`, else `id`, when it has one.
    public var id: String?
    /// The slot whose document has the keys: `path`, `use` and `id` are then that document's (empty and nil while nothing
    /// in it is focused).
    public var slot: String?

    public init(path: String, use: String? = nil, id: String? = nil, slot: String? = nil) {
        self.path = path
        self.use = use
        self.id = id
        self.slot = slot
    }

    /// From the host's JSON (nil when it is not one).
    public init?(_ json: JSON?) {
        guard case .object(let fields)? = json else { return nil }
        self.init(
            path: fields["path"]?.string ?? "", use: fields["use"]?.string, id: fields["id"]?.string,
            slot: fields["slot"]?.string)
    }
}

/// A key pressed in a multi-line input being edited, offered to the app before the input takes it. Offsets count UTF-16
/// code units, as `String.utf16` (and `NSRange`) do.
public struct EditKey: Equatable, Sendable {
    /// The key's DOM name: "Tab", "Enter", "ArrowLeft", "a".
    public var key: String
    public var shift: Bool
    public var ctrl: Bool
    public var alt: Bool
    /// The edited node's path, and its entry's `key`/`id`.
    public var path: String
    public var id: String?
    /// The edit's text, and where its caret stands and its selection began (the same while nothing is selected).
    public var text: String
    public var caret: Int
    public var anchor: Int

    /// The selection's ends in order (an empty range: a caret alone).
    public var selection: Range<Int> { min(caret, anchor)..<max(caret, anchor) }

    /// From the host's JSON (nil when it is not one).
    public init?(_ json: JSON?) {
        guard case .object(let f)? = json, let key = f["key"]?.string, let text = f["text"]?.string,
            let caret = f["caret"]?.number, let anchor = f["anchor"]?.number
        else { return nil }
        self.key = key
        shift = f["shift"]?.bool ?? false
        ctrl = f["ctrl"]?.bool ?? false
        alt = f["alt"]?.bool ?? false
        path = f["path"]?.string ?? ""
        id = f["id"]?.string
        self.text = text
        self.caret = Int(caret)
        self.anchor = Int(anchor)
    }
}

/// What the app does with a key of a multi-line input.
public enum EditKeyReply: Equatable, Sendable {
    /// The input's own handling of the key (Tab ends the edit).
    case `default`
    /// The key taken. `text`: the edit's new text (nil: kept); `caret`: where its caret goes (nil: kept, or the end of a new
    /// text); `anchor`: where the selection begins (nil: at the caret, nothing selected). A new text is one change and one
    /// undo step. No member at all: the key taken and nothing done.
    case handled(text: String? = nil, caret: Int? = nil, anchor: Int? = nil)

    /// The reply as the host's `oo_window_on_edit_key` takes it; nil for the input's own handling.
    public var json: JSON? {
        guard case .handled(let text, let caret, let anchor) = self else { return nil }
        var object: [String: JSON] = [:]
        if let text { object["text"] = .string(text) }
        if let caret { object["caret"] = .number(Double(caret)) }
        if let anchor { object["anchor"] = .number(Double(anchor)) }
        return .object(object)
    }
}

/// The multi-line (free-text) edit under way.
public struct EditState: Equatable, Sendable {
    public var path: String
    public var id: String?
    public var text: String
    public var caret: Int
    public var anchor: Int
    /// The selection's ends in order (UTF-16 units; empty: a caret alone).
    public var selection: Range<Int> { min(caret, anchor)..<max(caret, anchor) }

    /// From the host's JSON (nil when it is not one).
    public init?(_ json: JSON?) {
        guard case .object(let f)? = json, let text = f["text"]?.string, let caret = f["caret"]?.number,
            let anchor = f["anchor"]?.number
        else { return nil }
        path = f["path"]?.string ?? ""
        id = f["id"]?.string
        self.text = text
        self.caret = Int(caret)
        self.anchor = Int(anchor)
    }
}

extension Window {
    /// Moves the keyboard focus (UI thread): the node need be shown, not focusable; an edit under way elsewhere is
    /// committed, Tab goes on from the new focus, and the focus is kept in view. Throws, with the host's reason, when no
    /// shown node is there (the focus stays where it was); does nothing once closed.
    public func focus(_ target: FocusTarget) throws {
        guard let handle else { return }
        guard oo_window_focus(handle, target.json.text) != 0 else {
            throw OoidgetError.last("focus \(target.json.text)")
        }
    }

    /// The focused node - a slot's document's when it has the keys - or nil while nothing is (or once closed).
    public var focused: Focus? {
        guard let handle else { return nil }
        return Focus(JSON(text: String(cString: oo_window_focused(handle))))
    }

    /// A handler for the focus moving, on the UI thread, after the input that moved it (a click, Tab, `focus`), or the frame
    /// in which its node went: the new focus, nil for none. Not called for the focus a window starts with, nor from inside
    /// the host's input, so it may call the window. Replaces any earlier handler; cleared when the window closes.
    public func onFocus(_ handler: @escaping (Focus?) -> Void) {
        focusChanged = handler
        guard let handle else { return }
        oo_window_on_focus(
            handle,
            { ctx, focus in
                let window = Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue()
                window.focusChanged?(Focus(JSON(text: String(cString: focus!))))
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    /// The free-text edit under way (its text, caret and selection), or nil.
    public var edit: EditState? {
        guard let handle else { return nil }
        return EditState(JSON(text: String(cString: oo_window_edit_state(handle))))
    }

    /// Takes over the keys of a multi-line input being edited - a code editor's Tab (two spaces), Shift+Tab (outdent),
    /// Enter (auto-indent): called, on the UI thread, with each key before the input takes it, a modifier alone and a
    /// nested document's input excepted. The handler may not call the window. nil: none. Cleared when the window closes.
    public func onEditKey(_ handler: ((EditKey) -> EditKeyReply)?) {
        editKeyHandler = handler
        guard let handle else { return }
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard handler != nil else { return oo_window_on_edit_key(handle, nil, me) }
        oo_window_on_edit_key(
            handle,
            { ctx, event in
                Unmanaged<Window>.fromOpaque(ctx!).takeUnretainedValue().askedEditKey(String(cString: event!))
            }, me)
    }

    /// The reply to a key as the host takes it: JSON text kept until the next key (the host reads it before then); nil is
    /// the input's own handling. A key the handler cannot read gets that too.
    func askedEditKey(_ event: String) -> UnsafePointer<CChar>? {
        guard let key = EditKey(JSON(text: event)), let reply = editKeyHandler?(key).json else { return nil }
        free(editKeyAnswer)
        editKeyAnswer = strdup(reply.text)
        return editKeyAnswer.map { UnsafePointer($0) }
    }
}
