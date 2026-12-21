import Foundation
import OoidgetAppKit

/// A value on its way: where it is going, and the animations still running toward it, oldest first.
///
/// As in SwiftUI, a change made while others run starts from the value they give, as it goes on changing, and ends at
/// the new one. A spring instead takes them in: it goes on from where the value is, with the speed of the spring that
/// was running.
struct Motion {
    private(set) var target: [Double]
    private var runs: [Run] = []

    init(_ value: [Double]) { target = value }

    var isMoving: Bool { !runs.isEmpty }

    /// The value goes to `new`, by `animation`, or at once with none. A repeating animation goes on whatever happens.
    mutating func go(to new: [Double], by animation: Animation?, at now: Double) {
        guard new != target else { return }
        guard new.count == target.count else {
            self = Motion(new)
            return
        }
        var change = zip(new, target).map { $0 - $1 }
        guard let animation else {
            target = new
            return runs.removeAll { !$0.animation.repeatsForever }
        }
        let left = advance(to: now)
        target = new
        guard animation.takesOver else {
            return runs.append(Run(animation, delta: change, at: now))
        }
        for index in change.indices { change[index] += left[index] }
        // (the spring running keeps its place and speed; what the later runs add to its distance is given to it)
        guard var spring = runs.first(where: { $0.isSpring }) else {
            runs = [Run(animation, delta: change, at: now)]
            return
        }
        let own = spring.remaining(at: now, after: change.map { _ in 0 }) ?? change.map { _ in 0 }
        for index in change.indices { change[index] -= own[index] }
        spring.take(change, by: animation)
        runs = [spring]
    }

    /// The value now. Runs that are over are let go.
    mutating func value(at now: Double) -> [Double] {
        zip(target, advance(to: now)).map { $0 - $1 }
    }

    /// How far the value still is from its target. A run that is over leaves nothing of those before it to go.
    private mutating func advance(to now: Double) -> [Double] {
        var left = target.map { _ in 0.0 }
        var kept: [Run] = []
        for var run in runs {
            if let next = run.remaining(at: now, after: left) {
                left = next
                kept.append(run)
            } else {
                left = target.map { _ in 0 }
                kept = []
            }
        }
        runs = kept
        return left
    }
}

/// What a view's values are moved by: the one kept under its name, and the animation in effect where it was made. It
/// may be asked while the view is resolved or later, as it is drawn.
@MainActor struct Mover {
    let graph: Graph
    let key: String
    let animation: Animation?

    /// Where the value now is on its way to `target`.
    func value(_ target: [Double]) -> [Double] {
        graph.value(key, going: target, by: animation)
    }

    func value(_ target: Double) -> Double { value([target])[0] }

    func color(_ target: _RGBA) -> _RGBA { graph.color(key, going: target, by: animation) }
}

extension Context {
    /// The animation a change found now goes by: that of `.animation(_:value:)` or `.transaction` where they say, else
    /// that of `withAnimation`.
    var animation: Animation? {
        if let transaction = environment.transaction { return transaction.effective }
        return pass.animation
    }

    func mover(_ name: String) -> Mover { Mover(graph: graph, key: path + "/~" + name, animation: animation) }
}

/// What a change is made with.
public struct Transaction: @unchecked Sendable {
    public var animation: Animation?
    public var disablesAnimations = false
    public var dismissBehavior: DismissBehavior = .interactive
    public var isContinuous = false
    public var scrollContentOffsetAdjustmentBehavior: ScrollContentOffsetAdjustmentBehavior = .automatic
    public var scrollPositionUpdatePreservesVelocity = false
    public var scrollTargetAnchor: UnitPoint?
    public var tracksVelocity = false
    var custom: [ObjectIdentifier: Any] = [:]
    public init() {}
    public init(animation: Animation?) { self.animation = animation }
    public init(_ transaction: Transaction) { self = transaction }

    var effective: Animation? { disablesAnimations ? nil : animation }
}

/// A host that can draw what has changed in it at once.
@MainActor protocol ChangeDrawing: AnyObject {
    /// Makes a frame, if anything changed since the last, going by the animation in force.
    func drawChanges()
}

/// The animation in force, which is what the changes being made go by.
///
/// A frame cannot tell which of its changes were made under which animation. So before another animation comes into
/// force, and again before it goes, the hosts draw what has changed so far, each batch under its own.
@MainActor enum Transactions {
    private(set) static var animation: Animation?
    private struct Held { weak var host: (any ChangeDrawing)? }
    private static var hosts: [Held] = []

    static func add(_ host: any ChangeDrawing) {
        hosts.removeAll { $0.host == nil }
        hosts.append(Held(host: host))
    }

    static func run<Result>(_ new: Animation?, _ body: () throws -> Result) rethrows -> Result {
        let before = animation
        guard new != before else { return try body() }
        drawChanges()
        animation = new
        defer {
            drawChanges()
            animation = before
        }
        return try body()
    }

    private static func drawChanges() {
        for held in hosts { held.host?.drawChanges() }
    }
}

/// The changes `body` makes are animated.
@MainActor public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows
    -> Result
{
    try Transactions.run(animation, body)
}

@MainActor public func withTransaction<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows
    -> Result
{
    try Transactions.run(transaction.effective, body)
}

/// A change to one member of the transaction in force while `body` makes its changes.
@MainActor public func withTransaction<Result, T>(
    _ keyPath: WritableKeyPath<Transaction, T>, _ value: T, _ body: () throws -> Result
) rethrows -> Result {
    var transaction = Transaction(animation: Transactions.animation)
    transaction[keyPath: keyPath] = value
    return try Transactions.run(transaction.effective, body)
}

/// `.animation(_:value:)`: where the value is not what it was at the last frame, what is under goes by this animation.
struct Animating<Content: View, Value: Equatable>: Primitive {
    let content: Content
    let animation: Animation?
    let value: Value

    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("animation")
        if let before = context.graph.replace(inner.path, with: value), before != value {
            var transaction = Transaction(animation: animation)
            transaction.disablesAnimations = animation == nil
            inner.environment.transaction = transaction
            context.graph.animatedHere(inner.path, animation)
        }
        return inner.resolve(content)
    }
}

/// `.transaction`: what is under goes by the transaction as `change` leaves it, the views that go from it among them.
struct Transacting<Content: View>: Primitive {
    let content: Content
    let change: (inout Transaction) -> Void

    func nodes(_ context: Context) -> [Node] {
        var inner = context.child("transaction")
        var transaction = context.environment.transaction ?? Transaction(animation: context.pass.animation)
        change(&transaction)
        inner.environment.transaction = transaction
        context.graph.animatedHere(inner.path, transaction.effective)
        let nodes = inner.resolve(content)
        // (a view that comes or goes has this said of it too, seen from where it is held)
        for node in nodes {
            let (outer, within) = (change, node.traits?.change)
            node.traits = Traits(ownWay: node.traits?.ownWay ?? false) {
                outer(&$0)
                within?(&$0)
            }
        }
        return nodes
    }
}

extension View {
    public func animation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        Animating(content: self, animation: animation, value: value)
    }
    public func transaction(_ body: @escaping (inout Transaction) -> Void) -> some View {
        Transacting(content: self, change: body)
    }
}
