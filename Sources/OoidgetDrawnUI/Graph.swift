import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics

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
    /// Views moved or resized by layout alone.
    var layout = LayoutMotions()
    /// Where views with a transition began to come in this frame: those inside come with them.
    private var entering: [String] = []

    // The default fade. An `if`, a `ForEach` or an `.id()` is a site, and what it holds are its members: only their
    // names are kept from frame to frame. A fade is made when a member comes or goes in an animated change.
    private var members: [String: [String]] = [:]
    private var membersBefore: [String: [String]] = [:]
    private var fades: [Member: Fade] = [:]
    /// Where each member's nodes were drawn, in this frame and the last, and the last frame itself: the copy of a view
    /// that goes is cut from it.
    private var drawn: [Drawing] = []
    private var drawnBefore: [Drawing] = []
    private var lastFrame: (bytes: [UInt8], pictures: Set<String>) = ([], [])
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
            || fades.values.contains { $0.motion.isMoving } || layout.isMoving
    }

    /// Set while what a `GeometryReader` holds is made, which is as it is placed.
    var makesPlaced = false
    /// Something in one has state, a task or an end of its own: a view that goes from it is let go of by a whole render.
    private var livesPlaced = false
    func lives() { if makesPlaced { livesPlaced = true } }

    /// Whether what moves is only how far scroll views are, which is found as they are placed, and no change made in the last
    /// frame went by an animation: that frame's tree can be placed again.
    var onlyScrolls: Bool {
        !livesPlaced && scopes.isEmpty && fades.isEmpty && !layout.isMoving
            && !presences.values.contains { $0.leaving || $0.motion.isMoving }
            && !motions.contains { $0.value.motion.isMoving && !$0.key.hasSuffix(ScrollNode.offsetKey) }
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
    /// view's own content is under. Says whether it began to come in.
    func appear(_ key: String, in scope: String, _ transition: AnyTransition, by animation: Animation?) -> Bool {
        guard !measuring else { return false }
        lives()
        var began = false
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
            began = true
        }
        if presence.leaving { presence.motion.go(to: [1], by: animation, at: now) }
        presence.transition = transition
        presence.leaving = false
        // (only what is drawn this frame can be shown going)
        presence.likeness = nil
        presences[key] = presence
        return began
    }

    /// A view inside one that fades in comes with it.
    func comesWithAnother(_ key: String) {
        guard !measuring, presences[key]?.born == asking else { return }
        presences[key]?.motion = Motion([1])
    }

    /// What a site holds this frame. Members gone since the last begin to fade out; the new ones are given back, for
    /// `comes`.
    func holds(_ site: String, _ now: [String], by animation: Animation?) -> Set<String> {
        guard !measuring else { return [] }
        let before = membersBefore[site]
        members[site] = now
        guard renders > 0, let before, before != now else { return [] }
        let gone = Set(before).subtracting(now)
        if !gone.isEmpty { goes(gone, from: site, by: animation) }
        return Set(now).subtracting(before)
    }

    /// A new member fades in, or one on its way out turns back.
    func comes(_ member: Member, by animation: Animation?) {
        var fade = fades[member] ?? Fade(motion: Motion([0]), born: asking)
        if fades[member] == nil, animation == nil { return }
        fade.motion.go(to: [1], by: animation, at: now)
        fade.copies = []
        fades[member] = fade
    }

    /// The member comes with a view around it, which has a transition of its own.
    func staysWithAnother(_ member: Member) {
        if fades[member]?.born == asking { fades[member] = nil }
    }

    private func goes(_ gone: Set<String>, from site: String, by animation: Animation?) {
        var found: [String: [Drawing]] = [:]
        for drawing in drawnBefore where drawing.member.site == site && gone.contains(drawing.member.name) {
            found[drawing.member.name, default: []].append(drawing)
        }
        for name in gone {
            let member = Member(site: site, name: name)
            // (only what was drawn can be shown going; its own `.transaction` has the last word)
            guard let drawings = found[name], let animation = drawings[0].traits.animation(animation) else {
                fades[member] = nil
                continue
            }
            var fade = fades[member] ?? Fade(motion: Motion([1]), born: asking)
            fade.born = asking
            fade.motion.go(to: [0], by: animation, at: now)
            fade.copies = drawings.map {
                Likeness(
                    bytes: Array(lastFrame.bytes[$0.bytes]), range: $0.bytes, pictures: lastFrame.pictures,
                    rect: $0.rect, visible: $0.visible, layer: $0.layer)
            }
            fades[member] = fade
        }
    }

    /// How much of a member is seen, when it is on its way.
    func fading(_ member: Member) -> Double? {
        if fades.isEmpty || measuring { return nil }
        return fades[member]?.motion.value(at: now)[0]
    }

    func drew(_ drawing: Drawing) {
        drawn.append(drawing)
    }

    func drewFrame(_ bytes: [UInt8], _ pictures: Set<String>) {
        lastFrame = (bytes, pictures)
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
        // (what begins to fade out this frame holds what is drawn inside it; a transition around it holds it)
        let fading = fades.values.filter { $0.born == asking }.flatMap { $0.copies.map(\.range) }
        var asked: [Range<Int>] = []
        for key in presences.keys.sorted(by: { ($0.count, $0) < ($1.count, $1) }) where !visited.contains(key) {
            guard var presence = presences[key] else { continue }
            let within = gone.contains { presence.scope.isWithin($0) }
            if !presence.leaving {
                let scope = scopes.filter { key.hasPrefix($0.path + "/") }.max { $0.path.count < $1.path.count }
                let animation = scope.map(\.animation) ?? passAnimation
                // (`.identity` leaves at once)
                let range = presence.likeness?.range
                let held = range.map { range in fading.contains { $0 != range && $0.holds(range) } } ?? false
                // (however a view with a transition goes, `.identity` among the ways, no default fade shows it too)
                if let range, !held { asked.append(range) }
                if let animation, !within, !held, !presence.transition.removal.isEmpty {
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
        for member in fades.keys.sorted(by: { ($0.site, $0.name) < ($1.site, $1.name) }) {
            guard var fade = fades[member], !fade.copies.isEmpty else { continue }
            if fade.born == asking {
                fade.copies.removeAll { copy in asked.contains { $0.holds(copy.range) } }
            }
            let value = fade.motion.value(at: now)[0]
            // (a copy goes with its site: a container that goes takes what was fading in it)
            guard fade.motion.isMoving, !fade.copies.isEmpty, members[member.site] != nil else {
                fades[member] = nil
                continue
            }
            fades[member] = fade
            going += fade.copies.map { ($0, .opacity, value) }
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
        lives()
        if let kept = states[key] as? Storage<Value> { return kept }
        let made = Storage(initial()) { [weak self] in self?.invalidate() }
        states[key] = made
        return made
    }

    /// What is kept for the views under `path` is kept through a render that does not ask for them; unless they are
    /// `alive`, their tasks end, they disappear and their AppKit views are taken down all the same.
    func keep(under path: String, alive: Bool = true) {
        let living = alive ? [Array(running.keys), Array(present.keys)] : []
        for keys in [Array(states.keys), Array(seen.keys)] + living {
            visited.formUnion(
                keys.filter {
                    ($0.hasPrefix(path + "/") || $0.hasPrefix(path + ".")) && (alive || !$0.hasSuffix(".native"))
                })
        }
    }

    func startOnce(_ key: String, _ action: @escaping @MainActor () async -> Void) {
        visited.insert(key)
        lives()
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
        lives()
        guard !measuring else { return }
        if present[key] == nil, let appeared { afterRender.append(appeared) }
        present[key] = disappeared ?? {}
    }

    /// The value `key` had at the render before, now `value`.
    func replace<Value>(_ key: String, with value: Value) -> Value? {
        lives()
        visited.insert(key)
        defer { if !measuring { seen[key] = value } }
        // (nothing kept is not a kept nil: an optional's cast would make it one)
        guard let kept = seen[key] else { return nil }
        return kept as? Value
    }

    func beginRender() {
        asking += 1
        if !measuring { layout.begin() }
        visited = []
        livesPlaced = false
        scopes = []
        entering = []
        members = [:]
        drawn = []
        drawn.reserveCapacity(drawnBefore.count)
        matched = [:]
        sources = [:]
        sought = []
    }

    /// The last render's tree is placed again: all that is found as views are resolved stands.
    func beginAgain() {
        layout.begin()
        entering = []
        drawn = []
        drawn.reserveCapacity(drawnBefore.count)
        matched = [:]
        sought = []
    }

    func endAgain() {
        layout.end()
        endPlaces()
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
        layout.end()
        // (a transition moves on whether or not its view was drawn, or one out of sight would never be over)
        for key in presences.keys where visited.contains(key) {
            _ = presences[key]?.motion.value(at: now)
        }
        // (one that has come is at rest: nothing is kept for it)
        if !fades.isEmpty {
            for member in Array(fades.keys) {
                _ = fades[member]?.motion.value(at: now)
                if fades[member]?.motion.isMoving == false { fades[member] = nil }
            }
        }
        membersBefore = members
        endPlaces()
        renders += 1
    }

    private func endPlaces() {
        // (a source placed after what follows it, or moved since: that is shown again, by where it now is)
        if sought.contains(where: { matched[$0] != nil && matched[$0] != matchedBefore[$0] }) {
            afterRender.append { [weak self] in self?.invalidate() }
        }
        drawnBefore = drawn
        matchedBefore = matched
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
        layout = LayoutMotions()
        presences = [:]
        fades = [:]
        membersBefore = [:]
        drawnBefore = []
        lastFrame = ([], [])
        matchedBefore = [:]
    }
}

extension Range where Bound == Int {
    fileprivate func holds(_ other: Range<Int>) -> Bool {
        lowerBound <= other.lowerBound && upperBound >= other.upperBound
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
    var surface: NSView { heldSurface ?? NSView() }
    /// (which holds the view's host, and that the last frame's tree)
    private weak var heldSurface: NSView?
    /// For what is asked of a view's words before the views are laid out.
    var measure: any TextMeasuring = Unmeasured()
    var presentations: [Presentation] = []
    var title: String?
    /// The window's document's name: the title where the views give none.
    var documentTitle: String?
    /// What the scene gave `containerBackground(_:for: .window)`: the window's own fill, behind the views.
    var windowBackground: AnyShapeStyle?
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
        heldSurface = surface
    }

    /// What the views said to the window and the pass as they were resolved.
    struct Parts {
        fileprivate var presentations: [Presentation]
        fileprivate var title, documentTitle: String?
        fileprivate var toolbar: [ToolbarEntry]
        fileprivate var removedToolbarItems: Set<ToolbarDefaultItemKind.Kind>
        fileprivate var sidebarSearch: Node?
        fileprivate var focused: FocusedValues
        fileprivate var menuItems: [MenuItem]
    }
    var parts: Parts {
        get {
            Parts(
                presentations: presentations, title: title, documentTitle: documentTitle, toolbar: toolbar,
                removedToolbarItems: removedToolbarItems, sidebarSearch: sidebarSearch, focused: focused,
                menuItems: menuItems)
        }
        set {
            (presentations, title, documentTitle) = (newValue.presentations, newValue.title, newValue.documentTitle)
            (toolbar, removedToolbarItems) = (newValue.toolbar, newValue.removedToolbarItems)
            (sidebarSearch, focused, menuItems) = (newValue.sidebarSearch, newValue.focused, newValue.menuItems)
        }
    }

    /// What is made here says nothing to the window: it is not shown.
    func unseen(_ make: () -> Void) {
        let before = (title, toolbar, removedToolbarItems, sidebarSearch, presentations)
        make()
        (title, toolbar, removedToolbarItems, sidebarSearch, presentations) = before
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
            (field.value as? any _LinkedDynamicProperty)?.link(context, name: field.label ?? "")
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
