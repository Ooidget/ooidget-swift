import Foundation

/// How large a sheet is, among the sizes it may take.
public struct PresentationDetent: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case medium, large
        case fraction(CGFloat)
        case height(CGFloat)
        case custom(String)
    }
    let kind: Kind
    public static let medium = PresentationDetent(kind: .medium)
    public static let large = PresentationDetent(kind: .large)
    public static func fraction(_ fraction: CGFloat) -> PresentationDetent {
        PresentationDetent(kind: .fraction(fraction))
    }
    public static func height(_ height: CGFloat) -> PresentationDetent { PresentationDetent(kind: .height(height)) }
    public static func custom<T: CustomPresentationDetent>(_ type: T.Type) -> PresentationDetent {
        PresentationDetent(kind: .custom(String(describing: type)))
    }

    /// What a detent of the app's, and its environment, are asked.
    @dynamicMemberLookup public struct Context {
        public var maxDetentValue: CGFloat
        let values: EnvironmentValues
        public init(maxDetentValue: CGFloat = 0) {
            self.maxDetentValue = maxDetentValue
            values = EnvironmentValues()
        }
        init(maxDetentValue: CGFloat, values: EnvironmentValues) {
            self.maxDetentValue = maxDetentValue
            self.values = values
        }
        public subscript<T>(dynamicMember keyPath: KeyPath<EnvironmentValues, T>) -> T { values[keyPath: keyPath] }
    }
}

/// A size a presentation's sheet takes of its own, given its place.
public protocol CustomPresentationDetent {
    static func height(in context: Self.Context) -> CGFloat?
}
extension CustomPresentationDetent {
    public typealias Context = PresentationDetent.Context
}

extension View {
    public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View {
        environment(changing: { _ in })
    }
    public func presentationDetents(_ detents: Set<PresentationDetent>, selection: Binding<PresentationDetent>)
        -> some View
    {
        environment(changing: { _ in })
    }
}

/// Where a popover hangs from: a point of the unit square, or a rectangle the view's layout found.
public enum PopoverAttachmentAnchor: Sendable {
    case rect(Anchor<CGRect>.Source)
    case point(UnitPoint)
}

/// A value found in a view's layout (its bounds or a point in them), for something anchored to another view.
public struct Anchor<Value> {
    public struct Source: Hashable, Sendable {
        enum Kind: Hashable, Sendable {
            case bounds, point, rect, topLeading, top, topTrailing, leading, center, trailing, bottomLeading, bottom
            case bottomTrailing
            case array(Int)
            case optional(Bool)
        }
        let kind: Kind
        init(_ kind: Kind) { self.kind = kind }
    }
    public let source: Source
    init(_ source: Source) { self.source = source }
    init() { source = Source(.bounds) }
}
extension Anchor: Equatable where Value: Equatable {
    public static func == (lhs: Anchor<Value>, rhs: Anchor<Value>) -> Bool { lhs.source == rhs.source }
}
extension Anchor: Hashable where Value: Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(source) }
}

extension Anchor.Source where Value == CGRect {
    public static var bounds: Anchor<CGRect>.Source { Anchor<CGRect>.Source(.bounds) }
    public static func rect(_ rect: CGRect) -> Anchor<Value>.Source { Anchor<Value>.Source(.rect) }
}
extension Anchor.Source where Value == CGPoint {
    public static var topLeading: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.topLeading) }
    public static var top: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.top) }
    public static var topTrailing: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.topTrailing) }
    public static var leading: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.leading) }
    public static var center: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.center) }
    public static var trailing: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.trailing) }
    public static var bottomLeading: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.bottomLeading) }
    public static var bottom: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.bottom) }
    public static var bottomTrailing: Anchor<CGPoint>.Source { Anchor<CGPoint>.Source(.bottomTrailing) }
    public static func point(_ point: CGPoint) -> Anchor<Value>.Source { Anchor<Value>.Source(.point) }
}
extension Anchor.Source {
    public init<T>(_ array: [Anchor<T>.Source]) where Value == [T] {
        self.init(.array(array.count))
    }
    public init<T>(_ anchor: Anchor<T>.Source?) where Value == T? {
        self.init(.optional(anchor != nil))
    }
}
