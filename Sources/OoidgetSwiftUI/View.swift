@_exported public import Foundation

/// A piece of interface, as SwiftUI's: its body says what it is made of.
@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder var body: Body { get }
}

extension Never: View {
    public var body: Never { fatalError("Never has no body") }
}

/// A view this module makes nodes of itself, rather than through a body.
protocol Primitive: View where Body == Never {
    func nodes(_ context: Context) -> [Node]
}

extension Primitive {
    public var body: Never { fatalError("\(Self.self) is drawn by the adapter and has no body") }
}

@resultBuilder @MainActor public enum ViewBuilder {
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock<each Content: View>(_ content: repeat each Content) -> TupleView<
        (repeat each Content)
    > {
        var parts: [any View] = []
        for part in repeat each content { parts.append(part) }
        return TupleView(parts)
    }
    public static func buildIf<Content: View>(_ content: Content?) -> Content? { content }
    public static func buildEither<First: View, Second: View>(first: First) -> _ConditionalContent<First, Second> {
        _ConditionalContent(branch: .first(first))
    }
    public static func buildEither<First: View, Second: View>(second: Second) -> _ConditionalContent<First, Second> {
        _ConditionalContent(branch: .second(second))
    }
}

/// Several views in a row of a builder; its container lays them out.
public struct TupleView<T>: Primitive {
    let parts: [any View]
    init(_ parts: [any View]) { self.parts = parts }
    func nodes(_ context: Context) -> [Node] {
        parts.enumerated().flatMap { context.child("\($0.offset)").resolve($0.element) }
    }
}

public struct _ConditionalContent<First: View, Second: View>: Primitive {
    enum Branch {
        case first(First)
        case second(Second)
    }
    let branch: Branch
    func nodes(_ context: Context) -> [Node] {
        // (each branch has an identity of its own, so its state does not pass to the other)
        switch branch {
        case .first(let view): context.child("first").resolve(view)
        case .second(let view): context.child("second").resolve(view)
        }
    }
}

extension Optional: View where Wrapped: View {
    public var body: Never { fatalError("Optional is drawn by the adapter and has no body") }
}

extension Optional: Primitive where Wrapped: View {
    func nodes(_ context: Context) -> [Node] { map { context.child("some").resolve($0) } ?? [] }
}

public struct EmptyView: Primitive {
    public init() {}
    func nodes(_ context: Context) -> [Node] { [] }
}

public struct AnyView: Primitive {
    let view: any View
    public init<V: View>(_ view: V) { self.view = view }
    func nodes(_ context: Context) -> [Node] { context.child("any").resolve(view) }
}

/// One view for each element, each keeping its state by the element's id.
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: Primitive {
    let data: Data
    let id: (Data.Element) -> ID
    let content: (Data.Element) -> Content

    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content)
    {
        self.data = data
        self.id = { $0[keyPath: id] }
        self.content = content
    }

    /// An element's step in a view's path: its id as it would be written in code (distinct for distinct values of the
    /// usual id types), with no "/" of its own.
    private static func name(_ id: ID) -> String {
        String(reflecting: id).replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "/", with: "%2F")
    }

    func nodes(_ context: Context) -> [Node] {
        data.flatMap { context.child(Self.name(id($0))).resolve(content($0)) }
    }
}

extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID {
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.init(data, id: \.id, content: content)
    }
}
