import Foundation
public import OoidgetAppKit

/// What an `NSViewRepresentable` is told as it makes and updates its view.
public struct _PlatformViewRepresentableLayoutOptions: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static var bounds: _PlatformViewRepresentableLayoutOptions { .init(rawValue: 1 << 0) }
}

@MainActor public struct NSViewRepresentableContext<View: NSViewRepresentable> {
    public let coordinator: View.Coordinator
    public let environment: EnvironmentValues
    public var transaction: Transaction { Transaction() }
    public func animate(changes: () -> Void, completion: (() -> Void)? = nil) {
        changes()
        completion?()
    }
}

/// An AppKit view as a part of a SwiftUI view.
@MainActor @preconcurrency public protocol NSViewRepresentable: View where Body == Never {
    associatedtype NSViewType: NSView
    associatedtype Coordinator = Void
    typealias Context = NSViewRepresentableContext<Self>

    func makeNSView(context: Context) -> NSViewType
    func updateNSView(_ nsView: NSViewType, context: Context)
    func makeCoordinator() -> Coordinator
    static func dismantleNSView(_ nsView: NSViewType, coordinator: Coordinator)
}

extension NSViewRepresentable {
    public var body: Never { fatalError("\(Self.self) is an AppKit view and has no body") }
    public static func dismantleNSView(_ nsView: NSViewType, coordinator: Coordinator) {}
}

extension NSViewRepresentable {
    public typealias LayoutOptions = _PlatformViewRepresentableLayoutOptions
    public func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSViewType, context: Context) -> CGSize? { nil }
}
extension NSViewRepresentable where Coordinator == Void {
    public func makeCoordinator() -> Coordinator { () }
}

/// A view made once for its place in the SwiftUI view, with its coordinator.
@MainActor private final class Mounted<Representable: NSViewRepresentable> {
    let coordinator: Representable.Coordinator
    let view: Representable.NSViewType

    init(_ representable: Representable, _ environment: EnvironmentValues) {
        coordinator = representable.makeCoordinator()
        view = representable.makeNSView(context: .init(coordinator: coordinator, environment: environment))
    }
}

extension NSViewRepresentable {
    /// The view brought up to this value, made first if its place is new, taken down once its place has gone.
    func mounted(_ context: OoidgetDrawnUI.Context) -> [Node] {
        context.link(self, context)
        let kept = context.graph.storage(context.path + ".native", initial: Mounted(self, context.environment)).value
        updateNSView(kept.view, context: .init(coordinator: kept.coordinator, environment: context.environment))
        context.graph.presence(context.path + ".native.presence", appeared: nil) {
            Self.dismantleNSView(kept.view, coordinator: kept.coordinator)
            kept.view.removeFromSuperview()
        }
        return [
            NativeNode(
                view: kept.view, id: context.path, surface: context.pass.surface, mover: context.placing,
                resized: context.graph.invalidate)
        ]
    }
}

/// An AppKit view's place: it takes the room offered, or its own where it says what that is.
final class NativeNode: Node {
    private let view: NSView
    private let id: String
    private let surface: NSView
    private let resized: () -> Void
    private let mover: Mover
    /// The view's own size as it was measured.
    private var own: CGSize?

    init(view: NSView, id: String, surface: NSView, mover: Mover, resized: @escaping () -> Void) {
        self.mover = mover
        self.view = view
        self.id = id
        self.surface = surface
        self.resized = resized
    }

    /// The view's own size, a side that is no number being none (a number never equals itself: it would be measured
    /// again at every frame).
    private var intrinsic: CGSize { Self.intrinsic(of: view) }

    static func intrinsic(of view: NSView) -> CGSize {
        let size = view.intrinsicContentSize
        let none = NSView.noIntrinsicMetric
        return CGSize(width: size.width.isFinite ? size.width : none, height: size.height.isFinite ? size.height : none)
    }

    override func measured(_ proposal: Proposal, _ measure: TextMeasuring) -> CGSize {
        let own = intrinsic
        self.own = own
        func side(_ intrinsic: CGFloat, _ offered: Double?) -> Double {
            if intrinsic >= 0 { return Double(intrinsic) }
            return offered.flatMap { $0.isFinite ? $0 : nil } ?? 0
        }
        return CGSize(width: side(own.width, proposal.width), height: side(own.height, proposal.height))
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) {
        if view.superview !== surface { surface.addSubview(view) }
        let place = rect
        let rect = mover.frame(place)
        // (the surface is flipped: SwiftUI's places are its own)
        if view.frame.size != rect.size { view.setFrameSize(rect.size) }
        view.frame = rect
        view.layoutSubtreeIfNeeded()
        let drawn = Self.drawing(view, on: surface)
        canvas.pictures.formUnion(drawn.pictures)
        // (a view that learns its own size as it is laid out: another frame gives it that)
        // (not on the way to its place, where every frame is another size: at the end of it)
        if rect == place, let own, intrinsic != own { resized() }
        canvas.clipped(rect) {
            // (the fades round it are outside its span, which is drawn anew without the rest)
            $0.asOne {
                let start = $0.painter.bytes.count
                $0.painter.append(drawn.bytes, reaching: rect)
                $0.natives.append(
                    NativeSpan(bytes: start..<$0.painter.bytes.count, view: view, intrinsic: Self.intrinsic(of: view)))
            }
        }
        canvas.region(id, rect) { $0.native = view }
    }

    /// An AppKit view's own drawing, in the surface's space, and the pictures it names.
    static func drawing(_ view: NSView, on surface: NSView) -> (bytes: [UInt8], pictures: Set<String>) {
        let context = CGContext()
        let origin = surface.boxFromTop.origin
        context.concatenate((1, 0, 0, 1, -origin.x, -origin.y))
        view.render(into: context)
        context.finish()
        return (context.painter.bytes, context.pictureNames)
    }
}

/// Where an AppKit view's drawing sits among a frame's bytes: it can be drawn again there with the rest as it was.
struct NativeSpan {
    let bytes: Range<Int>
    let view: NSView
    /// The size the view said was its own when the frame was laid out around it.
    let intrinsic: CGSize
}

/// What holds the AppKit views of a SwiftUI view that no `NSHostingView` shows.
final class SurfaceView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: View controllers

/// What an `NSViewControllerRepresentable` is told as it makes and updates its controller.
@MainActor public struct NSViewControllerRepresentableContext<ViewController: NSViewControllerRepresentable> {
    public let coordinator: ViewController.Coordinator
    public let environment: EnvironmentValues
    public var transaction: Transaction { Transaction() }
    public func animate(changes: () -> Void, completion: (() -> Void)? = nil) {
        changes()
        completion?()
    }
}

/// An AppKit view controller as a part of a SwiftUI view: its view is shown, as `NSViewRepresentable`'s is.
@MainActor @preconcurrency public protocol NSViewControllerRepresentable: View where Body == Never {
    associatedtype NSViewControllerType: NSViewController
    associatedtype Coordinator = Void
    typealias Context = NSViewControllerRepresentableContext<Self>

    func makeNSViewController(context: Context) -> NSViewControllerType
    func updateNSViewController(_ nsViewController: NSViewControllerType, context: Context)
    func makeCoordinator() -> Coordinator
    static func dismantleNSViewController(_ nsViewController: NSViewControllerType, coordinator: Coordinator)
}

extension NSViewControllerRepresentable {
    public var body: Never { fatalError("\(Self.self) is an AppKit view controller and has no body") }
    public static func dismantleNSViewController(_ nsViewController: NSViewControllerType, coordinator: Coordinator) {}
}

extension NSViewControllerRepresentable {
    public typealias LayoutOptions = _PlatformViewRepresentableLayoutOptions
    public func sizeThatFits(
        _ proposal: ProposedViewSize, nsViewController: NSViewControllerType, context: Context
    ) -> CGSize? { nil }
}
extension NSViewControllerRepresentable where Coordinator == Void {
    public func makeCoordinator() -> Coordinator { () }
}

@MainActor private final class MountedController<Representable: NSViewControllerRepresentable> {
    let coordinator: Representable.Coordinator
    let controller: Representable.NSViewControllerType

    init(_ representable: Representable, _ environment: EnvironmentValues) {
        coordinator = representable.makeCoordinator()
        controller = representable.makeNSViewController(
            context: .init(coordinator: coordinator, environment: environment))
    }
}

extension NSViewControllerRepresentable {
    func mounted(_ context: OoidgetDrawnUI.Context) -> [Node] {
        context.link(self, context)
        let kept = context.graph.storage(
            context.path + ".native", initial: MountedController(self, context.environment)
        ).value
        updateNSViewController(
            kept.controller, context: .init(coordinator: kept.coordinator, environment: context.environment))
        context.graph.presence(context.path + ".native.presence", appeared: nil) {
            Self.dismantleNSViewController(kept.controller, coordinator: kept.coordinator)
            kept.controller.view.removeFromSuperview()
        }
        return [
            NativeNode(
                view: kept.controller.view, id: context.path, surface: context.pass.surface, mover: context.placing,
                resized: context.graph.invalidate)
        ]
    }
}

// MARK: Hosting a SwiftUI view in a controller

/// How a hosting controller's size follows its content: kept, for the app asks for none.
public struct NSHostingSizingOptions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let minSize = NSHostingSizingOptions(rawValue: 1)
    public static let intrinsicContentSize = NSHostingSizingOptions(rawValue: 2)
    public static let maxSize = NSHostingSizingOptions(rawValue: 4)
    public static let preferredContentSize = NSHostingSizingOptions(rawValue: 8)
    public static let standardBounds: NSHostingSizingOptions = [.minSize, .intrinsicContentSize, .maxSize]
}

/// A SwiftUI view as a view controller's: its view is the hosting view.
@MainActor
open class NSHostingController<Content: View>: NSViewController, NSCoding, NSEditor,
    NSExtensionRequestHandling, NSSeguePerforming, NSStandardKeyBindingResponding, NSTouchBarProvider,
    NSUserActivityRestoring, NSUserInterfaceItemIdentification
{
    private let hosting: NSHostingView<Content>
    open var sizingOptions: NSHostingSizingOptions = .standardBounds
    open var safeAreaRegions: SafeAreaRegions = .all
    open var sceneBridgingOptions: NSHostingSceneBridgingOptions = .all
    open var identifier: NSUserInterfaceItemIdentifier?
    open var preferredContentSize: NSSize = .zero
    open var rootView: Content {
        get { hosting.rootView }
        set { hosting.rootView = newValue }
    }

    public init(rootView: Content) {
        hosting = NSHostingView(rootView: rootView)
        super.init()
        view = hosting
    }
    public required init?(coder: NSCoder, rootView: Content) {
        hosting = NSHostingView(rootView: rootView)
        super.init()
        view = hosting
    }
    public nonisolated required init?(coder: NSCoder) {
        fatalError("NSHostingController requires a root view")
    }
    public nonisolated func encode(with coder: NSCoder) {}
    open func sizeThatFits(in size: CGSize) -> CGSize {
        let fitting = hosting.intrinsicContentSize
        if fitting.width.isFinite && fitting.height.isFinite && fitting.width > 0 && fitting.height > 0 {
            return fitting
        }
        return size
    }
    open override func loadView() { view = hosting }
}

@MainActor
open class NSHostingMenu<Content: View>: NSMenu, NSAccessibilityElementProtocol, NSAccessibilityProtocol,
    NSAppearanceCustomization, NSCoding, NSCopying, NSUserInterfaceItemIdentification
{
    open var rootView: Content
    public init(rootView: Content) {
        self.rootView = rootView
        super.init(title: "")
    }
    public nonisolated required init?(coder: NSCoder) { nil }
    public nonisolated func encode(with coder: NSCoder) {}
    public nonisolated func copy(with zone: NSZone? = nil) -> Any {
        MainActor.assumeIsolated { NSHostingMenu(rootView: rootView) }
    }
}
