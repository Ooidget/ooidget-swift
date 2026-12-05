/// What lasts between renders, each for as long as a render finds its view: state, the tasks started, the values
/// `onChange` last saw.
@MainActor final class Graph {
    private var states: [String: AnyObject] = [:]
    private var running: [String: Task<Void, Never>] = [:]
    private var seen: [String: Any] = [:]
    /// The keys this render asked for.
    private var visited: Set<String> = []
    /// Tasks started and not yet waited for (`ViewHost.settle`).
    var tasks: [Task<Void, Never>] = []
    /// Actions found during a render, run after it: they may change state.
    var afterRender: [() -> Void] = []
    private(set) var changes = 0 { didSet { changed?() } }
    var changed: (@MainActor () -> Void)?

    func storage<Value>(_ key: String, initial: Value) -> Storage<Value> {
        visited.insert(key)
        if let kept = states[key] as? Storage<Value> { return kept }
        let made = Storage(initial) { [weak self] in self?.changes += 1 }
        states[key] = made
        return made
    }

    func startOnce(_ key: String, _ action: @escaping @MainActor () async -> Void) {
        visited.insert(key)
        guard running[key] == nil else { return }
        let task = Task { @MainActor in await action() }
        running[key] = task
        tasks.append(task)
    }

    /// The value `key` had at the render before, now `value`.
    func replace<Value>(_ key: String, with value: Value) -> Value? {
        visited.insert(key)
        defer { seen[key] = value }
        return seen[key] as? Value
    }

    func beginRender() { visited = [] }

    /// What the last render did not ask for is forgotten, its task cancelled: a view that comes back starts afresh.
    func endRender() {
        for (key, task) in running where !visited.contains(key) {
            task.cancel()
            running[key] = nil
        }
        states = states.filter { visited.contains($0.key) }
        seen = seen.filter { visited.contains($0.key) }
    }

    func cancelTasks() {
        for task in running.values { task.cancel() }
    }
}

/// Where a view is being resolved: its identity, its environment and the graph.
@MainActor struct Context {
    let graph: Graph
    var path = "root"
    var environment: EnvironmentValues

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
        return resolveBody(view)
    }

    private func resolveBody<V: View>(_ view: V) -> [Node] {
        let own = child("\(V.self)")
        for field in Mirror(reflecting: view).children {
            (field.value as? any DynamicProperty)?.link(own, name: field.label ?? "")
        }
        return own.child("body").resolve(view.body)
    }

    /// A view's nodes as one: stacked vertically when it comes to several.
    func single(_ view: any View) -> Node {
        let nodes = resolve(view)
        return nodes.count == 1 ? nodes[0] : StackNode(axis: .vertical, spacing: 0, alignment: .center, children: nodes)
    }
}
