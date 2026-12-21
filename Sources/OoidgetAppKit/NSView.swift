public import Foundation
import Synchronization

/// A region the pointer is followed in, for the view that owns it.
@MainActor public final class NSTrackingArea {
    public struct Options: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let mouseEnteredAndExited = Options(rawValue: 0x01)
        public static let mouseMoved = Options(rawValue: 0x02)
        public static let cursorUpdate = Options(rawValue: 0x04)
        public static let activeInKeyWindow = Options(rawValue: 0x20)
        public static let activeAlways = Options(rawValue: 0x80)
        public static let inVisibleRect = Options(rawValue: 0x200)
        public static let enabledDuringMouseDrag = Options(rawValue: 0x400)
    }
    public let rect: CGRect
    public let options: Options
    public private(set) weak var owner: NSResponder?
    public let userInfo: [AnyHashable: Any]?

    public init(rect: CGRect, options: Options, owner: NSResponder?, userInfo: [AnyHashable: Any]? = nil) {
        self.rect = rect
        self.options = options
        self.owner = owner
        self.userInfo = userInfo
    }
}

/// A rectangle of a window that draws itself and takes input, in a tree of them. Its coordinates start at its bottom
/// left, or at its top left where `isFlipped`; bounds are neither scrolled nor scaled.
@MainActor open class NSView: NSResponder {
    public struct AutoresizingMask: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let width = AutoresizingMask(rawValue: 2)
        public static let height = AutoresizingMask(rawValue: 16)
    }
    public static let noIntrinsicMetric: CGFloat = -1

    open var frame: CGRect {
        didSet {
            guard frame != oldValue else { return }
            if frame.size != oldValue.size {
                needsLayout = true
                resizeSubviews(withOldSize: oldValue.size)
            }
            needsDisplay = true
        }
    }
    public var bounds: CGRect { CGRect(origin: .zero, size: frame.size) }
    public private(set) var subviews: [NSView] = []
    public private(set) weak var superview: NSView?
    public private(set) weak var window: NSWindow?
    public var autoresizingMask: AutoresizingMask = []
    /// Whether what is drawn by its subviews stops at its edge.
    open var clipsToBounds = false
    open var toolTip: String?
    /// The appearance this view and its subviews are drawn in, when it is not the window's.
    open var appearance: NSAppearance?
    public func setNeedsDisplay(_ invalidRect: CGRect) { needsDisplay = true }
    /// The width constraint on, which a split view lays its pane out by.
    package var _widthKeep: NSLayoutConstraint?
    /// The controller whose view this is.
    package weak var _controller: NSViewController?
    open var isHidden = false { didSet { if isHidden != oldValue { superview?.needsDisplay = true } } }
    public private(set) var trackingAreas: [NSTrackingArea] = []

    open var needsDisplay = false { didSet { if needsDisplay { window?._marked(self) } } }
    open var needsLayout = false { didSet { if needsLayout { window?._marked(self) } } }
    /// The window's frame this view was last drawn into.
    private(set) var drawnFrame = 0

    public init(frame frameRect: CGRect) {
        frame = frameRect
        super.init()
    }

    public override convenience init() { self.init(frame: .zero) }

    public required init?(coder: NSCoder) { nil }

    open var isFlipped: Bool { false }
    open var intrinsicContentSize: CGSize { CGSize(width: Self.noIntrinsicMetric, height: Self.noIntrinsicMetric) }
    public func invalidateIntrinsicContentSize() {
        // (a holder that draws its views itself places them as it draws: it has nothing of its own to lay out again)
        if superview?.rendersSubviews == true { superview?.needsLayout = true }
        window?._invalidated(self)
    }
    open var mouseDownCanMoveWindow: Bool { true }

    // MARK: Tree

    public func addSubview(_ view: NSView) {
        // (a view cannot hold itself or what holds it)
        var holder: NSView? = self
        while let current = holder {
            precondition(current !== view, "addSubview: the view holds the one it would be added to")
            holder = current.superview
        }
        let old = view.superview
        // (a view moved within its window keeps the keys and a press: it is not told it left)
        view.change(window: window) {
            old?.subviews.removeAll { $0 === view }
            old?.needsDisplay = true
            subviews.append(view)
            view.superview = self
            view.viewDidMoveToSuperview()
        }
        needsDisplay = true
    }

    /// Where in the subviews a view goes: below or above another.
    public func addSubview(_ view: NSView, positioned place: NSWindow.OrderingMode, relativeTo other: NSView?) {
        addSubview(view)
        guard let other, let at = subviews.firstIndex(where: { $0 === other }),
            let mine = subviews.firstIndex(where: { $0 === view }), mine != at
        else { return }
        subviews.remove(at: mine)
        let there = subviews.firstIndex(where: { $0 === other }) ?? at
        subviews.insert(view, at: place == .below ? there : there + 1)
        needsDisplay = true
    }

    public func removeFromSuperview() {
        guard let parent = superview else { return }
        change(window: nil) {
            parent.subviews.removeAll { $0 === self }
            superview = nil
            viewDidMoveToSuperview()
        }
        parent.needsDisplay = true
    }

    /// `edit` made to the tree with this view and all in it going to `window`: each told it will move before any is
    /// moved, and that it has once all are. Nothing is told, and the old window forgets nothing, when the window is the
    /// same.
    func change(window target: NSWindow?, _ edit: () -> Void) {
        guard window !== target else { return edit() }
        announce { $0.viewWillMove(toWindow: target) }
        window?._leaving(self)
        edit()
        assign(target)
        announce {
            $0.viewDidMoveToWindow()
            $0._controller?._windowChanged($0.window != nil)
        }
    }

    private func announce(_ tell: (NSView) -> Void) {
        tell(self)
        for subview in subviews { subview.announce(tell) }
    }

    private func assign(_ target: NSWindow?) {
        window = target
        for subview in subviews { subview.assign(target) }
        needsLayout = true
    }

    open func viewWillMove(toWindow newWindow: NSWindow?) {}
    open func viewDidMoveToWindow() {}
    open func viewDidMoveToSuperview() {}
    open func viewDidHide() {}
    open func viewDidUnhide() {}
    open func viewDidChangeEffectiveAppearance() {}
    open func viewDidChangeBackingProperties() {}
    open func viewWillStartLiveResize() {}
    open func viewDidEndLiveResize() {}
    open var inLiveResize: Bool { window?.inLiveResize ?? false }
    open func setFrameSize(_ size: CGSize) { frame.size = size }
    open func setFrameOrigin(_ origin: CGPoint) { frame.origin = origin }
    open func acceptsFirstMouse(for event: NSEvent?) -> Bool { false }
    open func resetCursorRects() {}
    open func addCursorRect(_ rect: CGRect, cursor: NSCursor) {}
    open func discardCursorRects() {}
    open var menu: NSMenu?
    open func menu(for event: NSEvent) -> NSMenu? { menu }
    open override func rightMouseDown(with event: NSEvent) {
        guard let menu = menu(for: event), !menu.items.isEmpty else { return super.rightMouseDown(with: event) }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
    /// The size its content asks for: its own where it has one, else what it is.
    open var fittingSize: CGSize {
        let own = intrinsicContentSize
        return CGSize(
            width: own.width == Self.noIntrinsicMetric ? frame.width : own.width,
            height: own.height == Self.noIntrinsicMetric ? frame.height : own.height)
    }
    /// Not drawn into a bitmap here: see `NSBitmapImageRep` for pictures from files.
    open func cacheDisplay(in rect: CGRect, to rep: NSBitmapImageRep) {}
    open func bitmapImageRepForCachingDisplay(in rect: CGRect) -> NSBitmapImageRep? { nil }

    open func registerForDraggedTypes(_ newTypes: [NSPasteboard.PasteboardType]) {}
    open func unregisterDraggedTypes() {}
    open func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { [] }
    open func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { [] }
    open func draggingExited(_ sender: (any NSDraggingInfo)?) {}
    open func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool { false }
    open func performDragOperation(_ sender: any NSDraggingInfo) -> Bool { false }
    open func concludeDragOperation(_ sender: (any NSDraggingInfo)?) {}
    open func backingAlignedRect(_ rect: NSRect, options: NSAlignmentOptions) -> NSRect { rect }

    public func isDescendant(of view: NSView) -> Bool {
        self === view || superview?.isDescendant(of: view) == true
    }

    open override var nextResponder: NSResponder? { superview ?? window }

    // MARK: Geometry

    /// The view's box in the window, measured down from the window's top.
    package var boxFromTop: CGRect {
        guard let parent = superview else {
            let height = window?._contentSize.height ?? 0
            return CGRect(x: frame.minX, y: height - frame.maxY, width: frame.width, height: frame.height)
        }
        let outer = parent.boxFromTop
        let top = parent.isFlipped ? outer.minY + frame.minY : outer.maxY - frame.maxY
        return CGRect(x: outer.minX + frame.minX, y: top, width: frame.width, height: frame.height)
    }

    private func toWindow(_ point: CGPoint) -> CGPoint {
        let box = boxFromTop
        let down = isFlipped ? box.minY + point.y : box.maxY - point.y
        return CGPoint(x: box.minX + point.x, y: (window?._contentSize.height ?? 0) - down)
    }

    private func fromWindow(_ point: CGPoint) -> CGPoint {
        let box = boxFromTop
        let down = (window?._contentSize.height ?? 0) - point.y
        return CGPoint(x: point.x - box.minX, y: isFlipped ? down - box.minY : box.maxY - down)
    }

    /// A point of `view`'s coordinates (the window's, with nil) in this view's.
    public func convert(_ point: CGPoint, from view: NSView?) -> CGPoint { fromWindow(view?.toWindow(point) ?? point) }
    public func convert(_ point: CGPoint, to view: NSView?) -> CGPoint {
        let there = toWindow(point)
        return view?.fromWindow(there) ?? there
    }
    public func convert(_ rect: CGRect, from view: NSView?) -> CGRect {
        spanned(convert(rect.origin, from: view), convert(CGPoint(x: rect.maxX, y: rect.maxY), from: view))
    }
    public func convert(_ rect: CGRect, to view: NSView?) -> CGRect {
        spanned(convert(rect.origin, to: view), convert(CGPoint(x: rect.maxX, y: rect.maxY), to: view))
    }
    private func spanned(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    /// The part of the view that its ancestors do not cut off.
    public var visibleRect: CGRect {
        guard let parent = superview else { return bounds }
        let seen = convert(parent.visibleRect, from: parent).intersection(bounds)
        return seen.isNull ? .zero : seen
    }

    /// The frontmost view under a point given in the superview's coordinates (the window's, for a view without one).
    open func hitTest(_ point: CGPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard !isHidden, bounds.contains(local) else { return nil }
        for subview in subviews.reversed() {
            if let hit = subview.hitTest(local) { return hit }
        }
        return self
    }

    // MARK: Layout and drawing

    open func layout() { needsLayout = false }

    public func layoutSubtreeIfNeeded() {
        if needsLayout {
            needsLayout = false
            layout()
            updateTrackingAreas()
        }
        for subview in subviews { subview.layoutSubtreeIfNeeded() }
    }

    open func resizeSubviews(withOldSize oldSize: CGSize) {
        for subview in subviews where !subview.autoresizingMask.isEmpty {
            var resized = subview.frame
            if subview.autoresizingMask.contains(.width) { resized.size.width += frame.width - oldSize.width }
            if subview.autoresizingMask.contains(.height) { resized.size.height += frame.height - oldSize.height }
            subview.frame = resized
        }
    }

    open func draw(_ dirtyRect: CGRect) {}

    /// Off for a view that draws what it holds itself (SwiftUI's host).
    package var rendersSubviews = true

    // MARK: Layers

    /// The layer the view is drawn in: made by `makeBackingLayer()` when `wantsLayer` is set; one given is used as it
    /// is (a layer-hosting view).
    open var wantsLayer = false {
        didSet {
            guard wantsLayer, layer == nil else { return }
            layer = makeBackingLayer()
        }
    }

    open var layer: CALayer? {
        didSet {
            oldValue?._onChange = nil
            if layer != nil { wantsLayer = true }
            layer?._onChange = { [weak self] in
                // (a layer's change is drawn in the next frame of its view's window; one the view makes as it draws is
                //  drawn in that frame. Core Animation lets a layer change on any thread)
                guard let rendering = self?.renderingLayer, !rendering.on.load(ordering: .relaxed) else { return }
                let mark = { @MainActor [weak self] in self?.needsDisplay = true }
                if Thread.isMainThread { MainActor.assumeIsolated(mark) } else { Task { @MainActor in mark() } }
            }
            needsDisplay = true
        }
    }

    open func makeBackingLayer() -> CALayer { CALayer() }
    open var wantsUpdateLayer: Bool { false }
    open func updateLayer() {}

    /// The view's backing layer, kept to the view: its bounds, and its geometry turned over as the view's is (unseen on
    /// the Mac: tasks/mac.md asks).
    private func syncLayer(_ layer: CALayer) {
        if layer.bounds != bounds { layer.bounds = bounds }
        if layer.anchorPoint != .zero { layer.anchorPoint = .zero }
        if layer.position != frame.origin { layer.position = frame.origin }
        if layer.isGeometryFlipped != isFlipped { layer.isGeometryFlipped = isFlipped }
    }

    /// On while the view updates and draws its layer: what changes then is drawn in this frame.
    private let renderingLayer = Flag()

    /// A flag read on any thread.
    private final class Flag: Sendable { let on = Atomic(false) }

    /// Draws the view, then what it holds over it, into `context`. A layer-backed view is drawn as its layer: the
    /// layer's background, the view's own drawing, the layer's sublayers, its border; then the subviews over all of it
    /// (on the Mac, subviews' layers are among the sublayers, in the order they were added), clipped as the sublayers are
    /// when the layer masks to its bounds.
    package func render(into context: CGContext) {
        guard !isHidden else { return }
        drawnFrame = window?.frames ?? 0
        needsDisplay = false
        let box = boxFromTop
        if let layer {
            renderingLayer.on.store(true, ordering: .relaxed)
            defer { renderingLayer.on.store(false, ordering: .relaxed) }
            syncLayer(layer)
            if wantsUpdateLayer { updateLayer() }
            context.saveGState()
            // (the layer's unturned space is y up from the view's bottom left; it turns itself as the view is flipped)
            context.concatenate((1, 0, 0, -1, box.minX, box.maxY))
            layer._render(in: context) { context in
                guard !self.wantsUpdateLayer else { return }
                self.drawOwn(into: context)
            }
            context.restoreGState()
        } else {
            context.saveGState()
            context.concatenate(
                isFlipped ? (1, 0, 0, 1, box.minX, box.minY) : (1, 0, 0, -1, box.minX, box.maxY))
            drawOwn(into: context)
            context.restoreGState()
        }
        guard rendersSubviews else { return }
        context.saveGState()
        if clipsToBounds { context.clip(to: box) }
        if let layer, layer.masksToBounds {
            // (the rounded bounds placed as the layer was drawn above, without turning the subviews' space)
            let placed = layer.ownFlip.concatenating(
                CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: box.minX, ty: box.maxY))
            context.addPath(layer.roundedBounds().copy(using: placed))
            context.clip()
        }
        for subview in subviews { subview.render(into: context) }
        context.restoreGState()
    }

    /// `draw(_:)` into the context, in the view's space.
    private func drawOwn(into context: CGContext) {
        let outer = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: isFlipped)
        let depth = context.depth
        draw(bounds)
        context.restore(toDepth: depth)
        NSGraphicsContext.current = outer
    }

    // MARK: Tracking

    public func addTrackingArea(_ area: NSTrackingArea) { trackingAreas.append(area) }
    public func removeTrackingArea(_ area: NSTrackingArea) { trackingAreas.removeAll { $0 === area } }
    open func updateTrackingAreas() {}

    /// Whether a point of the window's is this view's to follow among those it holds: SwiftUI's host says no for one
    /// that a sheet, or another of its parts, lies over there.
    open func _shows(_ subview: NSView, at point: CGPoint) -> Bool { true }

    /// The tracking areas of this view, and of what it holds, that have a point of the window's in them. As on a Mac,
    /// one view lying over another does not take the pointer from the other's areas.
    func tracked(at point: CGPoint, into found: inout [NSWindow.Tracked]) {
        guard !isHidden else { return }
        if !trackingAreas.isEmpty {
            let local = convert(point, from: nil)
            for area in trackingAreas
            where (area.options.contains(.inVisibleRect) ? visibleRect : area.rect).contains(local) {
                found.append(.init(area: area, view: self))
            }
        }
        for subview in subviews where _shows(subview, at: point) { subview.tracked(at: point, into: &found) }
    }
}
