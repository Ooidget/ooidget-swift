public import Foundation

/// A size a view's constraint holds: only a width or height kept at a constant (`widthAnchor.constraint(equalToConstant:)`)
/// is understood, by the views that lay out their children by it (`NSSplitView`).
@MainActor public final class NSLayoutDimension: NSObject {
    fileprivate unowned let view: NSView
    fileprivate let isWidth: Bool
    fileprivate init(_ view: NSView, isWidth: Bool) {
        self.view = view
        self.isWidth = isWidth
    }
    public func constraint(equalToConstant constant: CGFloat) -> NSLayoutConstraint {
        let made = NSLayoutConstraint(constant: constant)
        made._view = view
        made._isWidth = isWidth
        return made
    }
    public func constraint(greaterThanOrEqualToConstant constant: CGFloat) -> NSLayoutConstraint {
        constraint(equalToConstant: constant)
    }
    public func constraint(lessThanOrEqualToConstant constant: CGFloat) -> NSLayoutConstraint {
        constraint(equalToConstant: constant)
    }
}

extension NSView {
    public var widthAnchor: NSLayoutDimension { NSLayoutDimension(self, isWidth: true) }
    public var heightAnchor: NSLayoutDimension { NSLayoutDimension(self, isWidth: false) }
}

/// One pane of a split view controller: a view controller, and how its width is kept.
@MainActor open class NSSplitViewItem: NSObject {
    public static let unspecifiedDimension: CGFloat = -1
    public enum Behavior: Int, Sendable { case `default`, sidebar, contentList, inspector }

    open private(set) var viewController: NSViewController
    open var minimumThickness: CGFloat = 0 { didSet { relayout() } }
    open var maximumThickness: CGFloat = -1 { didSet { relayout() } }
    open var holdingPriority = NSLayoutConstraint.Priority(250) { didSet { relayout() } }
    open var canCollapse = false
    open var canCollapseFromWindowResize = false
    open var isCollapsed = false {
        didSet {
            guard isCollapsed != oldValue else { return }
            viewController.view.isHidden = isCollapsed
            relayout()
        }
    }
    open var behavior = Behavior.default
    fileprivate weak var split: NSSplitView?

    public init(viewController: NSViewController) {
        self.viewController = viewController
        super.init()
    }
    public convenience init(sidebarWithViewController viewController: NSViewController) {
        self.init(viewController: viewController)
        behavior = .sidebar
        canCollapse = true
    }
    /// Nothing is animated: the change is made at once.
    open func animator() -> NSSplitViewItem { self }
    fileprivate func relayout() { split?.needsLayout = true }
}

/// Views side by side (or one over another) with thin dividers between them.
@MainActor open class NSSplitView: NSView {
    public enum DividerStyle: Int, Sendable {
        case thick = 1
        case thin = 2
        case paneSplitter = 3
    }
    open var isVertical = false
    open var dividerStyle = DividerStyle.thick
    open var dividerThickness: CGFloat { dividerStyle == .thin ? 1 : (dividerStyle == .thick ? 9 : 10) }
    open var arrangedSubviews: [NSView] { arranged }
    fileprivate var arranged: [NSView] = []
    fileprivate var items: [NSSplitViewItem] = []
    fileprivate weak var controller: NSSplitViewController?

    open override var isFlipped: Bool { true }
    public required init?(coder: NSCoder) { nil }
    public override init(frame: CGRect) { super.init(frame: frame) }

    open func addArrangedSubview(_ view: NSView) {
        arranged.append(view)
        addSubview(view)
        needsLayout = true
    }

    /// The width a pane keeps: the constant of the width constraint on its view that is on, else none.
    private func kept(_ view: NSView) -> CGFloat? { view._widthKeep?.constant }

    /// Panes in a row: those with a width they keep have it (within their limits); the first takes the rest, and where the
    /// room is short the panes held least firmly give up width down to their minimum.
    open override func layout() {
        super.layout()
        guard isVertical else { return layoutColumn() }
        let open = items.indices.filter { !items[$0].isCollapsed }
        let gaps = CGFloat(max(0, open.count - 1)) * dividerThickness
        var widths: [Int: CGFloat] = [:]
        func limits(_ index: Int) -> (CGFloat, CGFloat) {
            let item = items[index]
            return (
                item.minimumThickness, item.maximumThickness >= 0 ? item.maximumThickness : .greatestFiniteMagnitude
            )
        }
        for index in open {
            let (low, high) = limits(index)
            if index != open.first, let keep = kept(arranged[index]) {
                widths[index] = min(max(keep, low), high)
            }
        }
        // (the first open pane has no width kept: it takes what is left)
        if let first = open.first {
            let others = widths.values.reduce(0, +)
            widths[first] = max(limits(first).0, min(limits(first).1, bounds.width - gaps - others))
        }
        var excess = widths.values.reduce(0, +) + gaps - bounds.width
        if excess > 0.01 {
            for index in open.sorted(by: { items[$0].holdingPriority < items[$1].holdingPriority }) {
                let room = (widths[index] ?? 0) - limits(index).0
                let take = min(max(room, 0), excess)
                widths[index, default: 0] -= take
                excess -= take
                if excess <= 0.01 { break }
            }
        }
        var x: CGFloat = 0
        for (position, index) in open.enumerated() {
            let width = widths[index] ?? 0
            arranged[index].frame = CGRect(x: x, y: 0, width: width, height: bounds.height)
            x += width + (position < open.count - 1 ? dividerThickness : 0)
        }
        controller?.splitViewDidResizeSubviews(
            Notification(name: NSSplitView.didResizeSubviewsNotification, object: self))
    }

    private func layoutColumn() {
        let open = items.indices.filter { !items[$0].isCollapsed }
        guard !open.isEmpty else { return }
        let each = (bounds.height - CGFloat(open.count - 1) * dividerThickness) / CGFloat(open.count)
        var y: CGFloat = 0
        for index in open {
            arranged[index].frame = CGRect(x: 0, y: y, width: bounds.width, height: each)
            y += each + dividerThickness
        }
    }

    open override func draw(_ dirtyRect: CGRect) {
        guard dividerStyle == .thin, let context = NSGraphicsContext.current?.cgContext else { return }
        context.setFillColor(NSColor.separatorColor.cgColor)
        let open = items.indices.filter { !items[$0].isCollapsed }
        for index in open.dropLast() {
            let edge = arranged[index].frame
            context.fill(
                isVertical
                    ? CGRect(x: edge.maxX, y: 0, width: dividerThickness, height: bounds.height)
                    : CGRect(x: 0, y: edge.maxY, width: bounds.width, height: dividerThickness))
        }
    }

    public static let didResizeSubviewsNotification = Notification.Name("NSSplitViewDidResizeSubviewsNotification")

    fileprivate func attach(_ item: NSSplitViewItem, _ view: NSView) {
        items.append(item)
        item.split = self
        view.isHidden = item.isCollapsed
        addArrangedSubview(view)
    }
}

/// A controller of a split view of panes, one view controller to a pane.
@MainActor open class NSSplitViewController: NSViewController {
    open private(set) var splitViewItems: [NSSplitViewItem] = []
    private var splitLoaded = false
    open var splitView: NSSplitView {
        get {
            if let own = _split { return own }
            let made = NSSplitView(frame: .zero)
            made.controller = self
            _split = made
            return made
        }
        set {
            newValue.controller = self
            _split = newValue
        }
    }
    private var _split: NSSplitView?

    public override init(nibName: String?, bundle: Bundle?) { super.init() }
    public override init() { super.init() }

    open override func loadView() { view = splitView }

    open func addSplitViewItem(_ item: NSSplitViewItem) { insertSplitViewItem(item, at: splitViewItems.count) }
    open func insertSplitViewItem(_ item: NSSplitViewItem, at index: Int) {
        loadViewIfNeeded()
        addChild(item.viewController)
        splitViewItems.insert(item, at: min(max(index, 0), splitViewItems.count))
        splitView.attach(item, item.viewController.view)
    }
    open func splitViewDidResizeSubviews(_ notification: Notification) {}
}
