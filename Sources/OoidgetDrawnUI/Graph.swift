import Foundation
import OoidgetAppKit

/// What lasts between renders, each for as long as a render finds its view: state, the tasks started, the values
/// `onChange` last saw, what is to run when a view goes.
@MainActor final class Graph {
    private var states: [String: AnyObject] = [:]
    private var running: [String: Task<Void, Never>] = [:]
    private var seen: [String: Any] = [:]
    private var present: [String: @MainActor () -> Void] = [:]
    /// The keys this render asked for.
    private var visited: Set<String> = []
    /// Tasks started and not yet over, for `ViewHost.settle` to wait for.
    private(set) var unfinished: [UUID: Task<Void, Never>] = [:]
    /// Actions found during a render, run after it: they may change state.
    var afterRender: [@MainActor () -> Void] = []
    private(set) var changes = 0 { didSet { changed?() } }
    var changed: (@MainActor () -> Void)?
    /// The time of the frame being made, on a clock that only goes forward.
    var now = 0.0
    /// Frames made so far: on the first, nothing comes in.
    private var renders = 0
    /// Values on their way, each with the frame that last asked for it, and views with a transition.
    private var motions: [String: Kept] = [:]
    /// Counts the frames begun.
    private var asking = 0
    private var presences: [String: Presence] = [:]
    /// Where views with a transition began to come in this frame: those inside come with them.
    private var entering: [String] = []
    /// `matchedGeometryEffect`'s sources by name: where each is shown this frame and was the last, and which are here.
    private var matched: [String: [String: CGRect]] = [:]
    private var matchedBefore: [String: [String: CGRect]] = [:]
    private var sources: [String: Set<String>] = [:]
    /// Names a view looked for before their source had been placed.
    private var sought: Set<String> = []
    /// Where `.animation(_:value:)` found its value changed this frame, and with what.
    private var scopes: [(path: String, animation: Animation?)] = []

    func invalidate() { changes += 1 }

    private struct Kept {
        var motion: Motion
        /// For a colour, what the motion was last sent to, in sRGB: it moves in another space than it is given in.
        var color: _RGBA?
        var asked: Int
    }

    /// Whether anything is still moving, so that another frame is wanted.
    var isAnimating: Bool {
        motions.values.contains { $0.motion.isMoving } || presences.values.contains { $0.leaving || $0.motion.isMoving }
    }

    /// Where the value kept as `key` is now on its way to `target`, going by `animation` if that is new.
    func value(_ key: String, going target: [Double], by animation: Animation?) -> [Double] {
        guard !measuring else { return target }
        // (nearly every value is at rest where it was: found once, and nothing made)
        if let index = motions.index(forKey: key), !motions.values[index].motion.isMoving,
            motions.values[index].motion.target == target
        {
            motions.values[index].asked = asking
            return target
        }
        var kept = motions[key] ?? Kept(motion: Motion(target), asked: asking)
        kept.motion.go(to: target, by: animation, at: now)
        kept.asked = asking
        let value = kept.motion.value(at: now)
        motions[key] = kept
        return value
    }

    /// `value` for a colour.
    func color(_ key: String, going target: _RGBA, by animation: Animation?) -> _RGBA {
        guard !measuring else { return target }
        if let index = motions.index(forKey: key), !motions.values[index].motion.isMoving,
            motions.values[index].color == target
        {
            motions.values[index].asked = asking
            return target
        }
        let components = value(key, going: ColorMix.components(target), by: animation)
        motions[key]?.color = target
        return motions[key]?.motion.isMoving == true ? ColorMix.color(components) : target
    }

    /// A view with a transition is there this frame: new since the last, it comes in; on its way out, it turns back. One
    /// inside another that is coming in just comes with it, as SwiftUI plays only the outer one's. `scope` is the path the
    /// view's own content is under.
    func appear(_ key: String, in scope: String, _ transition: AnyTransition, by animation: Animation?) {
        guard !measuring else { return }
        visited.insert(key)
        var presence = presences[key] ?? Presence(transition: transition, scope: scope, born: asking)
        if presences[key] == nil, renders > 0, let animation, !entering.contains(where: { scope.isWithin($0) }) {
            // (those inside were found first, as the content is resolved before its view)
            for (other, inner) in presences where inner.born == asking && inner.scope.isWithin(scope) {
                presences[other]?.motion = Motion([1])
            }
            presence.motion = Motion([0])
            presence.motion.go(to: [1], by: animation, at: now)
            entering.append(scope)
        }
        if presence.leaving { presence.motion.go(to: [1], by: animation, at: now) }
        presence.transition = transition
        presence.leaving = false
        // (only what is drawn this frame can be shown going)
        presence.likeness = nil
        presences[key] = presence
    }

    /// The transition of a view that is there, and how far it has come.
    func transition(of key: String) -> (AnyTransition, Double)? {
        guard !measuring, var presence = presences[key] else { return nil }
        let value = presence.motion.value(at: now)[0]
        presences[key] = presence
        return (presence.transition, value)
    }

    func drew(_ key: String, _ likeness: Likeness) {
        presences[key]?.likeness = likeness
    }

    func animatedHere(_ path: String, _ animation: Animation?) {
        scopes.append((path, animation))
    }

    /// The views that were not found this frame, though they were before: those whose change is animated go, and are
    /// given as they were drawn, with how much of them is left. Asked once all that is there has been placed.
    func leaving(by passAnimation: Animation?) -> [(Likeness, AnyTransition, Double)] {
        guard !measuring else { return [] }
        var going: [(Likeness, AnyTransition, Double)] = []
        // (an outer view's likeness holds the inner ones': those say nothing of their own. Outer ones come first)
        var gone: [String] = []
        for key in presences.keys.sorted(by: { ($0.count, $0) < ($1.count, $1) }) where !visited.contains(key) {
            guard var presence = presences[key] else { continue }
            let within = gone.contains { presence.scope.isWithin($0) }
            if !presence.leaving {
                let scope = scopes.filter { key.hasPrefix($0.path + "/") }.max { $0.path.count < $1.path.count }
                let animation = scope.map(\.animation) ?? passAnimation
                if let animation, !within {
                    presence.leaving = true
                    presence.motion.go(to: [0], by: animation, at: now)
                }
            }
            gone.append(presence.scope)
            let value = presence.motion.value(at: now)[0]
            guard presence.leaving, presence.motion.isMoving, let likeness = presence.likeness else {
                presences[key] = nil
                continue
            }
            presences[key] = presence
            going.append((likeness, presence.transition, value))
        }
        return going
    }

    /// A source of a name is among this frame's views.
    func source(_ name: String, _ key: String) {
        guard !measuring else { return }
        sources[name, default: []].insert(key)
    }

    /// Where a source shows, on its way to its own box. One that is new where another of the name has gone takes that
    /// one's motion over, and so moves from where it was.
    func show(_ name: String, _ key: String, in rect: CGRect, by animation: Animation?) -> CGRect {
        guard !measuring else { return rect }
        if motions[key] == nil {
            let here = sources[name] ?? []
            if let gone = matchedBefore[name]?.keys.filter({ !here.contains($0) }).min() {
                motions[key] = motions.removeValue(forKey: gone)
            }
        }
        let at = value(key, going: [rect.minX, rect.minY, rect.width, rect.height], by: animation)
        let shown = CGRect(x: at[0], y: at[1], width: at[2], height: at[3])
        matched[name, default: [:]][key] = shown
        return shown
    }

    /// Where the source of a name shows, for a view that follows it.
    func box(of name: String) -> CGRect? {
        guard !measuring else { return nil }
        let found = matched[name] ?? matchedBefore[name]
        if matched[name] == nil { sought.insert(name) }
        return found?.min { $0.key < $1.key }?.value
    }

    /// Set while a view is only measured: nothing appears, starts, changes or is forgotten for it.
    var measuring = false

    func storage<Value>(_ key: String, initial: @autoclosure () -> Value) -> Storage<Value> {
        visited.insert(key)
        if let kept = states[key] as? Storage<Value> { return kept }
        let made = Storage(initial()) { [weak self] in self?.invalidate() }
        states[key] = made
        return made
    }

    /// What is kept for the views under `path` is kept through a render that does not ask for them.
    func keep(under path: String) {
        for keys in [Array(states.keys), Array(running.keys), Array(present.keys), Array(seen.keys)] {
            visited.formUnion(keys.filter { $0.hasPrefix(path + "/") || $0.hasPrefix(path + ".") })
        }
    }

    func startOnce(_ key: String, _ action: @escaping @MainActor () async -> Void) {
        visited.insert(key)
        guard !measuring, running[key] == nil else { return }
        let id = UUID()
        // (it runs on this actor, so not before it is noted below)
        let task = Task { @MainActor [weak self] in
            await action()
            self?.unfinished[id] = nil
        }
        running[key] = task
        unfinished[id] = task
    }

    /// `appeared` once when `key` first shows; `disappeared`, as last given, when a render no longer finds it.
    func presence(_ key: String, appeared: (@MainActor () -> Void)?, disappeared: (@MainActor () -> Void)?) {
        visited.insert(key)
        guard !measuring else { return }
        if present[key] == nil, let appeared { afterRender.append(appeared) }
        present[key] = disappeared ?? {}
    }

    /// The value `key` had at the render before, now `value`.
    func replace<Value>(_ key: String, with value: Value) -> Value? {
        visited.insert(key)
        defer { if !measuring { seen[key] = value } }
        // (nothing kept is not a kept nil: an optional's cast would make it one)
        guard let kept = seen[key] else { return nil }
        return kept as? Value
    }

    func beginRender() {
        asking += 1
        visited = []
        scopes = []
        entering = []
        matched = [:]
        sources = [:]
        sought = []
    }

    /// What the last render did not ask for is forgotten, its task cancelled: a view that comes back starts afresh.
    func endRender() {
        guard !measuring else { return }
        for (key, task) in running where !visited.contains(key) {
            task.cancel()
            running[key] = nil
        }
        for (key, disappeared) in present where !visited.contains(key) {
            present[key] = nil
            afterRender.append(disappeared)
        }
        states = states.filter { visited.contains($0.key) }
        seen = seen.filter { visited.contains($0.key) }
        motions = motions.filter { $0.value.asked == asking }
        // (a transition moves on whether or not its view was drawn, or one out of sight would never be over)
        for key in presences.keys where visited.contains(key) {
            _ = presences[key]?.motion.value(at: now)
        }
        // (a source placed after what follows it, or moved since: that is shown again, by where it now is)
        if sought.contains(where: { matched[$0] != nil && matched[$0] != matchedBefore[$0] }) {
            afterRender.append { [weak self] in self?.invalidate() }
        }
        matchedBefore = matched
        renders += 1
    }

    /// Everything goes: tasks cancelled, `onDisappear`s run.
    func close() {
        for task in running.values { task.cancel() }
        // (a view that comes back after this starts its tasks afresh)
        running = [:]
        let leaving = present.values
        present = [:]
        for disappeared in leaving { disappeared() }
        motions = [:]
        presences = [:]
        matchedBefore = [:]
    }
}

extension String {
    /// Whether this path is under another.
    fileprivate func isWithin(_ other: String) -> Bool { hasPrefix(other + "/") }
}

/// One render: where views put what is not a node of their own place (sheets over the window, the title and toolbar),
/// and the state of the interaction they may read.
@MainActor final class Pass {
    let graph: Graph
    let interaction: Interaction
    /// Where the AppKit views among the view's parts are held.
    let surface: NSView
    var presentations: [Presentation] = []
    var title: String?
    var toolbar: [ToolbarEntry] = []
    var removedToolbarItems: Set<ToolbarDefaultItemKind.Kind> = []
    /// A sidebar's search field: its place is above all of the sidebar, whatever is laid over what asked for it.
    var sidebarSearch: Node?
    /// What the window's parts publish as focused, what they published last frame, and the menu bar's items.
    var focused = FocusedValues()
    var focusedBefore = FocusedValues()
    var menuItems: [MenuItem] = []
    /// What `withAnimation` asked for since the last frame.
    var animation: Animation?

    init(graph: Graph, interaction: Interaction, surface: NSView) {
        self.graph = graph
        self.interaction = interaction
        self.surface = surface
    }

    /// The frame is made: the parts the pass held are let go. Some of them hold their context, and so the pass, which
    /// would keep every frame's tree.
    func finish() {
        presentations = []
        toolbar = []
        removedToolbarItems = []
        sidebarSearch = nil
        menuItems = []
    }
}

/// Where a view is being resolved: its identity, its environment and the pass.
@MainActor struct Context {
    let pass: Pass
    var path = "root"
    var environment: EnvironmentValues

    var graph: Graph { pass.graph }
    var interaction: Interaction { pass.interaction }

    /// A name as one step of a path: no "/" of its own, and "%" escaped first so that no two names come to one step
    /// (`"/"` and `"%2F"` stay apart).
    static func step(_ name: String) -> String {
        name.replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "/", with: "%2F")
    }

    func child(_ name: String) -> Context {
        var copy = self
        copy.path += "/" + name
        return copy
    }

    func with(_ change: (inout EnvironmentValues) -> Void) -> Context {
        var copy = self
        change(&copy.environment)
        return copy
    }

    /// The nodes a view comes to: its own, for the adapter's views; else those of its body.
    func resolve(_ view: any View) -> [Node] {
        if let primitive = view as? any Primitive { return primitive.nodes(self) }
        if let native = view as? any NSViewRepresentable { return native.mounted(child("\(type(of: native))")) }
        if let native = view as? any NSViewControllerRepresentable {
            return native.mounted(child("\(type(of: native))"))
        }
        return resolveBody(view)
    }

    private func resolveBody<V: View>(_ view: V) -> [Node] {
        let own = child("\(V.self)")
        link(view, own)
        return own.child("body").resolve(view.body)
    }

    func link(_ value: Any, _ context: Context) {
        for field in Mirror(reflecting: value).children {
            (field.value as? any DynamicProperty)?.link(context, name: field.label ?? "")
        }
    }

    /// A view's nodes as one: stacked vertically when it comes to several.
    func single(_ view: any View) -> Node {
        let nodes = resolve(view)
        return nodes.count == 1 ? nodes[0] : StackNode(axis: .vertical, spacing: 8, alignment: .center, children: nodes)
    }

    /// The buttons among a menu's, an alert's or a dialog's contents, with no line at either end or twice running.
    func items(_ view: any View) -> [MenuItem] {
        let found = with { $0.collectsItems = true }.resolve(view).flatMap { $0.findAll(ItemNode.self).map(\.item) }
        var items: [MenuItem] = []
        for item in found where !(item.isDivider && items.last?.isDivider != false) { items.append(item) }
        if items.last?.isDivider == true { items.removeLast() }
        return items
    }
}
