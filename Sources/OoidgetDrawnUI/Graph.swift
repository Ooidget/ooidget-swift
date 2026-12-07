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

    func invalidate() { changes += 1 }

    /// Set while a view is only measured: nothing appears, starts, changes or is forgotten for it.
    var measuring = false

    func storage<Value>(_ key: String, initial: @autoclosure () -> Value) -> Storage<Value> {
        visited.insert(key)
        if let kept = states[key] as? Storage<Value> { return kept }
        let made = Storage(initial()) { [weak self] in self?.invalidate() }
        states[key] = made
        return made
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

    func beginRender() { visited = [] }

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
    }

    /// Everything goes: tasks cancelled, `onDisappear`s run.
    func close() {
        for task in running.values { task.cancel() }
        // (a view that comes back after this starts its tasks afresh)
        running = [:]
        let leaving = present.values
        present = [:]
        for disappeared in leaving { disappeared() }
    }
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
    var toolbar: [Node] = []
    /// A sidebar's search field: its place is above all of the sidebar, whatever is laid over what asked for it.
    var sidebarSearch: Node?
    /// What the window's parts publish as focused, what they published last frame, and the menu bar's items.
    var focused = FocusedValues()
    var focusedBefore = FocusedValues()
    var menuItems: [MenuItem] = []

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

    /// The buttons among a menu's, an alert's or a dialog's contents.
    func items(_ view: any View) -> [MenuItem] {
        with { $0.collectsItems = true }.resolve(view).flatMap { $0.findAll(ItemNode.self).map(\.item) }
    }
}
