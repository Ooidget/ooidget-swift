public import Foundation

// A popover is a window of its own on a Mac. Here it is a layer of the window it hangs from: drawn over the content,
// given the pointer first, and, for a transient one, closed by a press outside it or by Escape.

/// A view that draws a material under what it holds, which must then not paint over all of it.
package protocol _MaterialBacked: NSView {}

/// The layer a popover is drawn in: the window's whole content, with the panel and its view somewhere on it.
final class PopoverLayer: NSView, _MaterialBacked {
    /// Held until it is closed: a popover that is shown stays, though whoever made it lets go, as on a Mac.
    var popover: NSPopover?
    /// The panel's box, from the layer's top left.
    var panel = CGRect.zero

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let dark = effectiveAppearance._isDark
        let box = CGPath(roundedRect: panel, cornerWidth: 10, cornerHeight: 10, transform: nil)
        // (the shadow outside the panel only: the material lets what is under it through)
        context.saveGState()
        context.addPath(CGPath(rect: panel.insetBy(dx: -60, dy: -60), transform: nil))
        context.addPath(box)
        context.clip(using: .evenOdd)
        context.setShadow(
            offset: CGSize(width: 0, height: 6), blur: 20, color: NSColor(white: 0, alpha: 0.28).cgColor)
        context.setFillColor(NSColor(white: 0, alpha: 1).cgColor)
        context.addPath(box)
        context.fillPath()
        context.restoreGState()
        context._backdrop(box, .material(.popover, dark: dark))
        context.setStrokeColor(NSColor(white: dark ? 1 : 0, alpha: 0.14).cgColor)
        context.setLineWidth(0.5)
        context.addPath(box)
        context.strokePath()
    }

    /// The panel's views inside it; outside it, the layer itself where a press there closes the popover, and nothing
    /// where it goes on to what is under.
    override func hitTest(_ point: CGPoint) -> NSView? {
        let local = convert(point, from: superview)
        if panel.contains(local) { return super.hitTest(point) ?? self }
        return popover?.behavior == .applicationDefined ? nil : self
    }

    /// The press that closes the popover is spent on it: what is under is not edited by it.
    override func mouseDown(with event: NSEvent) {
        if !panel.contains(convert(event.locationInWindow, from: nil)) { popover?.performClose(nil) }
    }
    override func rightMouseDown(with event: NSEvent) { mouseDown(with: event) }
    override func mouseUp(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {}
    override func scrollWheel(with event: NSEvent) {}

    /// (53 is Escape: what the content did not use comes up to here)
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53, popover?.behavior != .applicationDefined { popover?.performClose(nil) }
    }
}

/// A view that hangs from another's rect in a panel of its own.
@MainActor open class NSPopover: NSObject {
    public enum Behavior: Int, Sendable { case applicationDefined, transient, semitransient }
    open var behavior = Behavior.applicationDefined
    open var contentViewController: NSViewController?
    open var contentSize = CGSize.zero
    open var animates = true
    open private(set) var isShown = false
    open weak var delegate: AnyObject?
    private var layer: PopoverLayer?

    /// `rect` and `preferredEdge` are the view's: the panel opens past that edge, or past the opposite one where only
    /// there is room, and is kept inside the window.
    open func show(relativeTo rect: CGRect, of view: NSView, preferredEdge: NSRectEdge) {
        guard let window = view.window, let content = contentViewController?.view else {
            return _Desktop._report("a popover with no window to hang from, or no view to show, is not shown")
        }
        close()
        let room = window._contentSize
        var size = contentSize
        if size.width <= 0 || size.height <= 0 { size = content.fittingSize }
        size.width = min(max(size.width, 40), room.width - 16)
        size.height = min(max(size.height, 40), room.height - 16)
        // (the anchor from the window's top left)
        let inWindow = view.convert(rect, to: nil)
        let anchor = CGRect(
            x: inWindow.minX, y: room.height - inWindow.maxY, width: inWindow.width, height: inWindow.height)
        let layer = PopoverLayer(frame: CGRect(origin: .zero, size: room))
        layer.popover = self
        layer.panel = Self.place(size, by: anchor, edge: preferredEdge, flipped: view.isFlipped, in: room)
        content.frame = layer.panel
        layer.addSubview(content)
        self.layer = layer
        isShown = true
        window._present(layer, focus: content)
    }

    /// An edge is of the view's coordinates: `maxY` is below the anchor in a flipped view and above it otherwise.
    static func place(_ size: CGSize, by anchor: CGRect, edge: NSRectEdge, flipped: Bool, in room: CGSize) -> CGRect {
        let gap: CGFloat = 8
        var x = anchor.midX - size.width / 2
        var y = anchor.midY - size.height / 2
        switch edge {
        case .minX, .maxX:
            let before = anchor.minX - gap - size.width
            let after = anchor.maxX + gap
            x = edge == .minX ? before : after
            if x < 8 { x = after }
            if x + size.width > room.width - 8 { x = before }
        case .minY, .maxY:
            let above = anchor.minY - gap - size.height
            let below = anchor.maxY + gap
            let wantsBelow = (edge == .maxY) == flipped
            y = wantsBelow ? below : above
            if y < 8 { y = below }
            if y + size.height > room.height - 8 { y = above }
        }
        x = min(max(x, 8), max(room.width - size.width - 8, 8))
        y = min(max(y, 8), max(room.height - size.height - 8, 8))
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    open func close() {
        isShown = false
        guard let layer else { return }
        self.layer = nil
        layer.window?._dismiss(layer)
        // (its view goes with it, and can be shown again)
        for view in layer.subviews { view.removeFromSuperview() }
        layer.popover = nil
    }
    open func performClose(_ sender: Any?) { close() }
}
