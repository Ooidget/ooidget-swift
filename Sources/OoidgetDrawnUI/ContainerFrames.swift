public import Foundation

// `containerRelativeFrame`, a size that is a share of the scroll view's or the window's, and `contentMargins`, the room
// a scroll view keeps around what it shows. The rules are macOS 27.2's: tango's oracle, the `h7_relative_*`,
// `h7_margins_*` and `h7_inset_*` cases.

/// How large the container around a view is: a scroll view's says it as it is laid out, before what it holds.
@MainActor final class ContainerSize {
    var size: Proposal
    /// A view goes by it, so the sizes found for another are not to be kept.
    var isAsked = false
    /// What of its width is not for what it holds: a list's, at its rows' two ends.
    var inset = 0.0
    init(_ size: Proposal) { self.size = size }

    /// Its size from now on. What was found of the node in it for another is forgotten, if it went by that.
    func become(_ size: Proposal, around node: Node) {
        let size = Proposal(width: size.width.map { max(0, $0 - inset) }, height: size.height)
        guard self.size != size else { return }
        self.size = size
        if isAsked { node.forgetSizes() }
    }
}

final class ContainerFrameNode: Wrapper {
    private let container: ContainerSize
    private let axes: Axis.Set
    private let alignment: Alignment
    private let length: (CGFloat, Axis) -> CGFloat
    private var made: (size: Proposal, frame: FrameNode)?

    init(
        _ content: Node, in container: ContainerSize, _ axes: Axis.Set, _ alignment: Alignment,
        _ length: @escaping (CGFloat, Axis) -> CGFloat
    ) {
        self.container = container
        self.axes = axes
        self.alignment = alignment
        self.length = length
        container.isAsked = true
        super.init(content)
    }

    /// The frame the container's size comes to.
    private var frame: FrameNode {
        if let made, made.size == container.size { return made.frame }
        func limit(_ axis: Axis, _ isSet: Bool) -> FrameNode.Limit {
            guard isSet, let room = container.size.along(axis), room.isFinite else { return FrameNode.Limit() }
            return FrameNode.Limit(fixed: max(0, Double(length(CGFloat(room), axis))))
        }
        let frame = FrameNode(
            content, width: limit(.horizontal, axes.contains(.horizontal)),
            height: limit(.vertical, axes.contains(.vertical)), alignment: alignment)
        made = (container.size, frame)
        return frame
    }

    override func measured(_ proposal: Proposal, _ measure: any TextMeasuring) -> CGSize {
        frame.size(proposal, measure)
    }
    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { frame.place(rect, &canvas) }
    override func baseline(_ size: CGSize, _ measure: any TextMeasuring) -> Double { frame.baseline(size, measure) }
    override func lastBaseline(_ size: CGSize, _ measure: any TextMeasuring) -> Double {
        frame.lastBaseline(size, measure)
    }
    override func guide(_ key: GuideKey, _ size: CGSize, _ measure: any TextMeasuring) -> Double? {
        frame.said(key, size, measure)
    }
    override func spacing(_ edge: Edge) -> [EdgeSpacing] { frame.spacing(edge) }
}

/// What of a scroll view margins are for.
public struct ContentMarginPlacement: Sendable {
    let isOfContent: Bool
    public static let automatic = ContentMarginPlacement(isOfContent: true)
    public static let scrollContent = ContentMarginPlacement(isOfContent: true)
    /// (no scroll indicators are drawn here)
    public static let scrollIndicators = ContentMarginPlacement(isOfContent: false)
}

extension View {
    /// As large as the scroll view around it, less its margins, or the window where there is none.
    public func containerRelativeFrame(_ axes: Axis.Set, alignment: Alignment = .center) -> some View {
        containerRelativeFrame(axes, alignment: alignment) { length, _ in length }
    }

    /// As large as `span` of the `count` parts the container makes with `spacing` between them.
    public func containerRelativeFrame(
        _ axes: Axis.Set, count: Int, span: Int = 1, spacing: CGFloat, alignment: Alignment = .center
    ) -> some View {
        containerRelativeFrame(axes, alignment: alignment) { length, _ in
            let part = (length - spacing * CGFloat(count - 1)) / CGFloat(max(count, 1))
            return part * CGFloat(span) + spacing * CGFloat(span - 1)
        }
    }

    /// As large as `length` makes of the container's.
    public func containerRelativeFrame(
        _ axes: Axis.Set, alignment: Alignment = .center, _ length: @escaping (CGFloat, Axis) -> CGFloat
    ) -> some View {
        wrapped { node, context in
            guard let container = context.environment.container else { return node }
            return ContainerFrameNode(node, in: container, axes, alignment, length)
        }
    }

    /// Room around what the scroll view shows, that scrolls with it.
    public func contentMargins(
        _ edges: Edge.Set = .all, _ length: CGFloat?, for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        let length = length ?? 0
        return contentMargins(
            edges, EdgeInsets(top: length, leading: length, bottom: length, trailing: length), for: placement)
    }
    public func contentMargins(
        _ edges: Edge.Set = .all, _ insets: EdgeInsets, for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        environment(changing: {
            guard placement.isOfContent else { return }
            if edges.contains(.top) { $0.scrolling.margins.top = insets.top }
            if edges.contains(.leading) { $0.scrolling.margins.leading = insets.leading }
            if edges.contains(.bottom) { $0.scrolling.margins.bottom = insets.bottom }
            if edges.contains(.trailing) { $0.scrolling.margins.trailing = insets.trailing }
        })
    }
    public func contentMargins(_ length: CGFloat, for placement: ContentMarginPlacement = .automatic) -> some View {
        contentMargins(.all, length, for: placement)
    }
}

/// Whether the app's windows are in use.
public enum ScenePhase: Comparable, Hashable, Sendable {
    case background, inactive, active
    public static func < (a: ScenePhase, b: ScenePhase) -> Bool {
        switch (a, b) {
        case (.background, .inactive), (.background, .active), (.inactive, .active): true
        default: false
        }
    }
}
