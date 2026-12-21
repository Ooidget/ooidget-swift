public import Foundation
public import OpenCombine

// Objects that tell of their changes (`ObservableObject`, over OpenCombine) and the views that follow them.

/// What a view keeps of an object it follows: a subscription that asks for another frame when the object will change.
@MainActor private final class Following {
    var object: AnyObject?
    var cancellable: AnyCancellable?

    func follow<O: ObservableObject>(_ object: O, _ changed: @escaping @MainActor () -> Void) {
        guard self.object !== object else { return }
        self.object = object
        // (the change is told before it is made: the frame it asks for is made after, by the host's loop)
        cancellable = object.objectWillChange.sink { _ in
            if Thread.isMainThread {
                MainActor.assumeIsolated { changed() }
            } else {
                DispatchQueue.main.async { MainActor.assumeIsolated { changed() } }
            }
        }
    }
}

/// An object owned elsewhere, followed: the view is made again when it changes.
@propertyWrapper @MainActor public struct ObservedObject<ObjectType: ObservableObject>: _LinkedDynamicProperty {
    @dynamicMemberLookup @MainActor public struct Wrapper {
        let object: ObjectType
        public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<ObjectType, Subject>)
            -> Binding<Subject>
        {
            let object = object
            return Binding(get: { object[keyPath: keyPath] }, set: { object[keyPath: keyPath] = $0 })
        }
    }

    public var wrappedValue: ObjectType
    public init(wrappedValue: ObjectType) { self.wrappedValue = wrappedValue }
    public init(initialValue: ObjectType) { self.wrappedValue = initialValue }
    public var projectedValue: Wrapper { Wrapper(object: wrappedValue) }

    func link(_ context: Context, name: String) {
        let following = context.graph.storage(context.path + "." + name, initial: Following()).value
        let graph = context.graph
        following.follow(wrappedValue) { graph.invalidate() }
    }
}

/// An object the view makes once and keeps for as long as its place does, followed.
@propertyWrapper @MainActor public struct StateObject<ObjectType: ObservableObject>: _LinkedDynamicProperty {
    @MainActor private final class Slot {
        var make: (() -> ObjectType)?
        var object: ObjectType?
    }
    @MainActor private final class Kept {
        var object: ObjectType?
        let following = Following()
    }
    private let slot = Slot()

    public init(wrappedValue thunk: @autoclosure @escaping () -> ObjectType) { slot.make = thunk }

    public var wrappedValue: ObjectType {
        if let object = slot.object { return object }
        // (read before the view was placed: made now, and kept only as long as this copy is)
        let object = slot.make!()
        slot.object = object
        return object
    }
    public var projectedValue: ObservedObject<ObjectType>.Wrapper { .init(object: wrappedValue) }

    func link(_ context: Context, name: String) {
        let kept = context.graph.storage(context.path + "." + name, initial: Kept()).value
        if kept.object == nil { kept.object = slot.object ?? slot.make?() }
        slot.object = kept.object
        let graph = context.graph
        if let object = kept.object { kept.following.follow(object) { graph.invalidate() } }
    }
}

/// What a view keeps of the publisher it listens to.
@MainActor private final class Listening {
    var cancellable: AnyCancellable?
    /// The action of the last frame, which the view's state at that frame is in.
    var action: ((Any) -> Void)?
}

extension View {
    /// `action` for each value the publisher sends, from the first frame on.
    public func onReceive<P: Publisher>(_ publisher: P, perform action: @escaping @MainActor (P.Output) -> Void)
        -> some View where P.Failure == Never
    {
        attached("onReceive") { context in
            let listening: Listening = context.graph.storage(context.path + "/receive", initial: Listening()).value
            listening.action = { value in if let value = value as? P.Output { action(value) } }
            // (a view that is not there hears nothing, though what it keeps may be kept)
            context.graph.presence(context.path + "/receive gone", appeared: nil) { listening.cancellable = nil }
            guard listening.cancellable == nil else { return }
            listening.cancellable = publisher.sink { [weak listening] value in
                let deliver: @MainActor () -> Void = { listening?.action?(value) }
                if Thread.isMainThread {
                    MainActor.assumeIsolated { deliver() }
                } else {
                    DispatchQueue.main.async { MainActor.assumeIsolated { deliver() } }
                }
            }
        }
    }
}

// MARK: View modifiers

/// The view a modifier is given to change.
public struct _ViewModifier_Content<Modifier: ViewModifier>: Primitive {
    let view: AnyView
    func nodes(_ context: Context) -> [Node] { context.child("content").resolve(view) }
}

/// A change to a view that an app writes as a type.
@MainActor @preconcurrency public protocol ViewModifier {
    associatedtype Body: View
    typealias Content = _ViewModifier_Content<Self>
    @ViewBuilder func body(content: Content) -> Body
}
extension ViewModifier where Body == Never {
    public func body(content: Content) -> Body { fatalError("\(Self.self) has no body") }
}

struct ModifiedView<Base: View, Modifier: ViewModifier>: Primitive {
    let base: Base
    let modifier: Modifier
    func nodes(_ context: Context) -> [Node] {
        // (the modifier's own state and environment are its, as a view's are)
        let own = context.child("modifier")
        context.link(modifier, own)
        if let composed = modifier as? any _ComposedModifier {
            return composed._nodes(base: AnyView(base), in: own.child("body"))
        }
        return own.child("body").resolve(modifier.body(content: _ViewModifier_Content(view: AnyView(base))))
    }
}

extension View {
    public func modifier<T>(_ modifier: T) -> ModifiedContent<Self, T> {
        ModifiedContent(content: self, modifier: modifier)
    }
}
