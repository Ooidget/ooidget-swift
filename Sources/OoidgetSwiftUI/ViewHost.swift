public import OoidgetKit

/// The text widths of the host that draws: its interface face.
@MainActor public struct HostTextMeasure: TextMeasuring {
    let application: Application
    public init(_ application: Application) { self.application = application }
    public func width(_ text: String, size: Double, weight: Int) -> Double {
        Double(application.textWidth(text, family: "", size: Float(size), weight: weight))
    }
}

/// A view tree kept alive at a size: renders it, takes the commands its bundle sends, and keeps its state.
@MainActor public final class ViewHost<Root: View> {
    private let root: Root
    private let graph = Graph()
    private let measure: TextMeasuring
    private var actions: [String: RenderedScene.Action] = [:]
    private var places = ChildPlaces()
    /// Called when the view's state changed: its next render may differ.
    var stateChanged: (@MainActor () -> Void)? {
        get { graph.changed }
        set { graph.changed = newValue }
    }
    public let size: CGSize
    /// Whether the view asked to be dismissed.
    public private(set) var isDismissed = false
    /// Renders after which `onChange` actions still changed something: a loop in the view.
    private static var settleLimit: Int { 8 }

    public init(_ root: Root, size: CGSize, measure: TextMeasuring) {
        self.root = root
        self.size = size
        self.measure = measure
    }

    private func dismiss() {
        isDismissed = true
        graph.cancelTasks()
        // (asked outside a command - from a task -: whoever shows the view has to hear of it)
        stateChanged?()
    }

    /// The view as it is now, laid out and centred in the host's size.
    public func render() -> RenderedScene {
        var scene = pass()
        for _ in 0..<Self.settleLimit where !graph.afterRender.isEmpty {
            let pending = graph.afterRender
            graph.afterRender = []
            let before = graph.changes
            for action in pending { action() }
            if graph.changes != before { scene = pass() }
        }
        actions = scene.actions
        return scene
    }

    private func pass() -> RenderedScene {
        var environment = EnvironmentValues()
        environment.dismiss = DismissAction { [weak self] in self?.dismiss() }
        graph.beginRender()
        defer { graph.endRender() }
        let node = Context(graph: graph, environment: environment).single(root)
        var scene = RenderedScene(measure: measure)
        let fitted = node.size(Proposal(width: Double(size.width), height: Double(size.height)), measure)
        node.place(
            CGRect(
                x: (size.width - fitted.width) / 2, y: (size.height - fitted.height) / 2, width: fitted.width,
                height: fitted.height), &scene)
        return scene
    }

    /// The bundle showing `render()`; its root is `SceneBundle.root`. Each part keeps its place from one bundle to the
    /// next, so a window given them in turn (`Window.replaceBundle`) keeps its focus and edits.
    public func bundle() -> String {
        let scene = render()
        return SceneBundle.bundle(scene, size: size, places: &places)
    }

    /// Waits for the tasks the view started (`.task`), and those they led to.
    public func settle() async {
        _ = render()
        while !graph.tasks.isEmpty {
            let running = graph.tasks
            graph.tasks = []
            for task in running { await task.value }
            // (a button's own `Task` is not the graph's: let what is queued run)
            for _ in 0..<4 { await Task.yield() }
            _ = render()
        }
    }

    /// A command from the bundle's controls, as a window or the host's driver tells it. False when it is not one of
    /// theirs, or names a control the last render did not have.
    @discardableResult public func send(_ method: String, _ params: JSON) -> Bool {
        guard let id = params["id"]?.string, let action = actions[id] else { return false }
        switch (method, action) {
        case ("sui.press", .press(let press)): press()
        case ("sui.edit", .edit(let edit)):
            guard let value = params["value"]?.string else { return false }
            edit(value)
        case ("sui.pick", .pick(let pick)):
            guard let item = params["item"]?.string else { return false }
            pick(item)
        default: return false
        }
        return true
    }

    /// A line the host's driver observed ("sui.press {...}"), as `send`.
    @discardableResult public func send(observed line: String) -> Bool {
        let parts = line.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, let params = JSON(text: String(parts[1])) else { return false }
        return send(String(parts[0]), params)
    }
}
