import Foundation
public import OoidgetAppKit

/// What an `NSViewRepresentable` is told as it makes and updates its view.
@MainActor public struct NSViewRepresentableContext<Representable: NSViewRepresentable> {
    public let coordinator: Representable.Coordinator
    public let environment: EnvironmentValues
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

extension NSViewRepresentable where Coordinator == Void {
    public func makeCoordinator() {}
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
                view: kept.view, id: context.path, surface: context.pass.surface, resized: context.graph.invalidate)
        ]
    }
}

/// An AppKit view's place: it takes the room offered, or its own where it says what that is.
final class NativeNode: Node {
    private let view: NSView
    private let id: String
    private let surface: NSView
    private let resized: () -> Void
    /// The view's own size as it was measured.
    private var own: CGSize?

    init(view: NSView, id: String, surface: NSView, resized: @escaping () -> Void) {
        self.view = view
        self.id = id
        self.surface = surface
        self.resized = resized
    }

    /// The view's own size, a side that is no number being none (a number never equals itself: it would be measured
    /// again at every frame).
    private var intrinsic: CGSize {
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

    override func place(_ rect: CGRect, _ canvas: inout Canvas) {
        if view.superview !== surface { surface.addSubview(view) }
        // (the surface is flipped: SwiftUI's places are its own)
        view.frame = rect
        view.layoutSubtreeIfNeeded()
        let context = CGContext()
        let origin = surface.boxFromTop.origin
        context.concatenate((1, 0, 0, 1, -origin.x, -origin.y))
        view.render(into: context)
        context.finish()
        // (a view that learns its own size as it is laid out: another frame gives it that)
        if let own, intrinsic != own { resized() }
        canvas.clipped(rect) { $0.painter.append(context.painter.bytes) }
        canvas.region(id, rect) { $0.native = view }
    }
}

/// What holds the AppKit views of a SwiftUI view that no `NSHostingView` shows.
final class SurfaceView: NSView {
    override var isFlipped: Bool { true }
}
