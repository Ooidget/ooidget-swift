import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
import OoidgetKit
import OoidgetUTType

/// A field's editing as the person left it: the caret and where the selection began, in characters.
struct TextEdit: Equatable {
    var caret = 0
    var anchor = 0
    var range: Range<Int> { min(caret, anchor)..<max(caret, anchor) }
}

/// A menu that is open: its buttons, where it hangs, and what had the focus.
struct OpenMenu {
    var items: [MenuItem]
    var origin: CGPoint
    var width = 0.0
    /// The item whose submenu is open, in this menu and then in each submenu.
    var open: [Int] = []
    var closed: (@MainActor () -> Void)?
}

/// What the person's input has made of the window, beside the views' own state: what is under the pointer, pressed,
/// focused and scrolled, and an open menu.
@MainActor final class Interaction {
    var hovered: Set<String> = []
    var pressed: String?
    var focus: String?
    /// For each part a `focused` binding follows: whether the binding was last told it has the focus.
    var focusReported: [String: Bool] = [:]
    var edits: [String: TextEdit] = [:]
    var scrolls: [String: CGPoint] = [:]
    /// The `scrollTo`s asked for since the last frame, those the frame being made looks for, and by what a scroll view
    /// they move gets there.
    var scrollRequests: [ScrollRequest] = []
    var seeking: [ScrollRequest] = []
    var scrollAnimations: [String: Animation?] = [:]
    var saidSecondScrollView = false
    /// The scroll views a wheel is turning, each until when it is taken to be.
    var wheeled: [String: Double] = [:]
    /// Whether a whole notch of a wheel moves a scroll view over a moment, not at once. (A touchpad's parts of notches
    /// are its motion already.)
    var easesWheel = false
    /// The menu that is open; the one closed or replaced is told once.
    var menu: OpenMenu? {
        didSet {
            if let closed = oldValue?.closed, menu?.closed == nil { closed() }
        }
    }
    var tooltip: (id: String, text: String, at: CGPoint)?
    var pointer = CGPoint.zero
    /// The keys held at the press being handled; Command is `ctrl`.
    var modifiers = SlotEvent.Modifiers()
    var chooseFiles:
        (_ types: [UTType], _ multiple: Bool, _ done: @escaping @MainActor (Result<[URL], any Error>?) -> Void) -> Void =
            { _, _, done in done(nil) }
    /// A wheel moved a scroll view, and nothing else changed.
    var turned: () -> Void = {}
    /// Something changed that the next frame shows.
    var changed: () -> Void = {}
}

/// A button of a menu, an alert or a dialog, or the line between two.
struct MenuItem {
    var title = ""
    var role: ButtonRole?
    var selected = false
    var enabled = true
    var action: (@MainActor () -> Void)?
    var shortcut: MenuShortcut?
    /// Its shortcut is left to a text being edited (Undo, Redo).
    var yieldsToText = false
    /// A section's title among the items.
    var isHeader = false
    var submenu: [MenuItem]?
    var isDivider: Bool { action == nil && submenu == nil && title.isEmpty }
    /// This item and every one in its submenus.
    var withSubitems: [MenuItem] { [self] + (submenu ?? []).flatMap(\.withSubitems) }
}

/// A part of the frame that input can reach: its box as far as it shows, and what it does.
struct Region {
    var id: String
    var rect: CGRect
    /// The whole box, where `rect` is cut by what holds it.
    var frame: CGRect
    /// Takes the pointer and the wheel from everything under it (a sheet's veil).
    var blocks = false
    var press: (@MainActor () -> Void)?
    var down: (@MainActor (CGPoint) -> Void)?
    var drag: (@MainActor (CGPoint) -> Void)?
    /// The release of a press that began here, wherever the pointer is then.
    var up: (@MainActor (CGPoint) -> Void)?
    var hover: (@MainActor (Bool) -> Void)?
    /// The pointer at each move while it is over the part. Like `down`, `drag` and `up`, its handlers are given points
    /// in the part's own space, which is the window's but inside a view that is scaled or turned. `context` and `scroll`
    /// are not: `context` is given window points (a menu opens where the pointer is).
    var moved: (@MainActor (CGPoint) -> Void)?
    var context: (@MainActor (CGPoint) -> Void)?
    var scroll: (@MainActor (Double, Double) -> Bool)?
    var keys: KeyTaker?
    var tooltip: String?
    var shortcut: KeyboardShortcut?
    /// An AppKit view shown here: the pointer is its.
    var native: NSView?
    /// The presentation it is in: 0 the window itself.
    var layer = 0
    /// Where a point of the window is in the space `rect` and `frame` are in, for a part in a view that is scaled, turned
    /// or seen in perspective: nil for one that is not.
    var unmap: Projection?
    /// What the clips outside the scale or turn leave of the window, which a point must also be in; nil for none.
    var windowVisible: CGRect?

    /// Where a point of the window is on the part, in the space `rect` is in: what its handlers are given. nil: behind the
    /// eye of a view turned in space, where no point of the part is.
    func local(_ point: CGPoint) -> CGPoint? {
        guard let unmap else { return point }
        return unmap.apply(point)
    }

    /// Whether a point of the window is on the part, where it is seen.
    func contains(_ point: CGPoint) -> Bool {
        guard let unmap else { return rect.contains(point) }
        if let windowVisible, !windowVisible.contains(point) { return false }
        return unmap.apply(point).map { rect.contains($0) } ?? false
    }
}

/// A part that can have the keyboard focus.
struct KeyTaker {
    /// A virtual key: true when it was used.
    var key: @MainActor (Int, _ shift: Bool, _ ctrl: Bool) -> Bool
    var type: (@MainActor (String) -> Void)?
    /// Whether Tab stops here.
    var tabs = true
    /// Tab alone brings the focus here, and the next click anywhere takes it away (a button, a view one activates).
    var stop = false
    /// `onKeyPress`'s, the innermost first: each is offered a key before the part's own use of it.
    var handlers: [@MainActor (Int, _ shift: Bool, _ ctrl: Bool) -> Bool] = []

    /// The same for the characters a key gives: one that is taken is not typed.
    var textHandlers: [@MainActor (String) -> Bool] = []

    @MainActor func take(_ code: Int, shift: Bool, ctrl: Bool) -> Bool {
        // (a button's own keys come before those of the views it is in)
        if stop, key(code, shift, ctrl) { return true }
        return handlers.contains { $0(code, shift, ctrl) } || (!stop && key(code, shift, ctrl))
    }
}

/// Words as they were drawn on one line: their face, as the view asked for it, and the box they take in the substitute
/// face that stands for it.
public struct TextLine: Equatable, Sendable {
    public var words: String
    public var size: Double
    public var weight: Int
    public var monospaced: Bool
    public var frame: CGRect
}

/// A part of the frame as a screen reader or a test names it.
public struct Element: Equatable, Sendable {
    public var role: String
    public var label: String
    public var value: String
    public var frame: CGRect
    public var enabled: Bool
    public var selected: Bool
}
