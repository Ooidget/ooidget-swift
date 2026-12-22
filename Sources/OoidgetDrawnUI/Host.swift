public import Foundation
import Observation
public import OoidgetAppKit
public import OoidgetKit
public import OoidgetUTType

/// A frame as it was drawn.
public struct RenderedFrame {
    /// The draw list (the host's DrawList.h).
    public let bytes: [UInt8]
    public let elements: [Element]
    /// Geometry apart from the elements, for comparing with a reference: each run of words ("text"), label ("label"),
    /// box of a grouped form ("group") and switch's drawn box ("switch").
    public let boxes: [Element]
    /// The words shown, top-level first.
    public let texts: [String]
    /// Each line of words drawn, with its face: what a reference's widths are explained by.
    public let lines: [TextLine]
    public let missingSymbols: [String]
    public let title: String
    /// The names of the pictures the list draws (`_CGPictures`).
    public var pictures: Set<String> = []
    var natives: [NativeSpan] = []

    /// The last part shown (the one on top) of this role whose words are, or else start with, `label`.
    public func element(_ label: String, role: String? = nil) -> Element? {
        let fitting = elements.filter { role == nil || $0.role == role }
        return fitting.last { $0.label == label } ?? fitting.last { $0.label.hasPrefix(label) }
    }
}

/// A view tree kept alive at a size: draws it as a draw list, takes the input that falls on that, and keeps its state.
@MainActor public final class ViewHost<Root: View>: ChangeDrawing {
    var root: Root { didSet { change() } }
    /// The view that holds the AppKit views among the parts: the `NSHostingView` that shows this, if one does.
    weak var surface: NSView? {
        didSet { if surface == nil { surface = ownSurface } }
    }
    private lazy var ownSurface = SurfaceView(frame: CGRect(origin: .zero, size: size))
    private let graph = Graph()
    private let interaction = Interaction()
    /// Whether a notch of a mouse's wheel moves a scroll view over a moment, as it does in a window that is shown.
    public var easesWheel: Bool {
        get { interaction.easesWheel }
        set { interaction.easesWheel = newValue }
    }
    private let measure: TextMeasuring
    private var regions: [Region] = []
    private var layers = 0
    private var escapes: [@MainActor () -> Void] = []
    private var captured: Region?
    /// The last point in the pressed part's own space that its handlers were given, which a release behind the eye is told.
    private var lastLocal: CGPoint?
    private var saidUnsettled = false
    private var rendering = false
    /// Whether state or an observed object changed since the last frame was begun.
    private var unseen = false
    private var observed = Mark()
    /// Whether a wheel moved a scroll view since.
    private var turned = false
    /// The last frame's tree, while the next can differ from it only in how far its scroll views are.
    private var kept: Kept?
    private struct Kept {
        let node: Node
        let pass: Pass
        /// What the pass held once the views were resolved, before they were placed.
        let parts: Pass.Parts
    }
    /// A frame is being made this moment, and the animation asked for it to go by once another can be.
    private var passing = false
    private var deferred: Animation?
    private var closed = false
    /// What animations are timed by. A test gives its own.
    var clock: @MainActor () -> Double = { ProcessInfo.processInfo.systemUptime }
    /// Something changed while the last pass was being made: its frame does not show all.
    private var stale = false
    /// Frames in a row that were.
    private var staleFrames = 0
    /// Read by every frame's tracking and bumped before the next, so the tracker of a frame gone by fires and goes
    /// rather than waits for the objects to change.
    private let frames = FrameCount()
    /// The same for the last frame's tree placed again, which reads what it makes as it is placed.
    private let placements = FrameCount()
    private var placed = Mark()
    /// Called when the window may show something else now: state, an observed object or the pointer changed.
    var changed: (@MainActor () -> Void)?
    /// Told after each frame whether something in it is still moving, and so another is wanted at the display's pace.
    var moving: (@MainActor (Bool) -> Void)?
    public var size: CGSize { didSet { if size != oldValue { wasChanged() } } }
    public var isDark: Bool { didSet { if isDark != oldValue { wasChanged() } } }
    /// Whether the window that shows this view has the desktop's focus: a control that is filled with the accent while
    /// its window is key is grey while it is not, as the Mac draws it.
    public var appearsActive = true { didSet { if appearsActive != oldValue { wasChanged() } } }
    /// Whether each frame also measures the size the view takes of the one it is given (`fittingDrawn`): for a window
    /// of its content's size.
    var measuresFitting = false { didSet { wasChanged() } }
    /// The size the view took in the last frame made, when `measuresFitting`.
    private(set) var fittingDrawn: CGSize?
    /// Whether something in the last frame made is still on its way.
    var isAnimating: Bool { graph.isAnimating }
    /// Whether the view paints the window's color under itself: not where there is a material to show through.
    var paintsBackground = true
    /// Whether the view asked to be dismissed.
    public private(set) var isDismissed = false
    /// How long the pointer rests before a tooltip shows is the window's to say (`showTooltip`).
    var hoveredTooltip: ((_ id: String?) -> Void)?
    /// Renders after which actions queued by a render still changed something: a loop in the view.
    private static var settleLimit: Int { 8 }

    public init(_ application: Application, view root: Root, size: CGSize, dark: Bool = false) {
        self.root = root
        self.size = size
        isDark = dark
        measure = HostTextMeasure(application)
        later = { [weak application] seconds, done in
            do {
                let ms = max(1, Int((seconds * 1000).rounded(.up)))
                let timer = try application?.startTimer(ms: ms) { MainActor.assumeIsolated(done) }
                return { timer?.cancel() }
            } catch {
                _Desktop._report("a scroll view is not told its scrolling is over: \(error)")
                return {}
            }
        }
        graph.changed = { [weak self] in self?.wasChanged() }
        interaction.changed = { [weak self] in self?.wasChanged() }
        interaction.turned = { [weak self] in self?.wasTurned() }
        interaction.chooseFiles = { types, multiple, done in
            Self.choose(application, types, multiple, done)
        }
        Transactions.add(self)
    }

    func drawChanges() {
        guard unseen || turned || observed.isSet || placed.isSet, !closed else { return }
        // (asked for from within a frame, as an `updateNSView` may: the next one takes it)
        guard !passing else {
            deferred = Transactions.animation
            return
        }
        let wasRendering = rendering
        rendering = true
        // (within a frame under way it is that frame's time)
        if !wasRendering { graph.now = clock() }
        _ = pass()
        rendering = wasRendering
        // (this frame is not shown: another is asked for, which finds the values on their way)
        changed?()
        moving?(graph.isAnimating)
    }

    private static func choose(
        _ application: Application, _ types: [UTType], _ multiple: Bool,
        _ done: @escaping @MainActor (Result<[URL], any Error>?) -> Void
    ) {
        // (a package is a folder here: where folders or packages may be chosen, the desktop's folder dialog)
        let folders = types.contains { $0.conforms(to: .directory) }
        do {
            let request = FileDialogRequest(kind: folders ? .folder : .open, title: "Choose", multiple: multiple)
            try application.fileDialog(request) { answer in
                switch answer {
                case .chosen(let paths, _): done(.success(paths.map { URL(fileURLWithPath: $0) }))
                case .cancelled(let reason): done(reason.map { .failure(OoidgetError(description: $0)) })
                case .unavailable:
                    // (said here too: a view may pay the failure no heed)
                    _Desktop._report("this system has no dialog to choose files with")
                    done(.failure(OoidgetError(description: "this system has no dialog to choose files with")))
                }
            }
        } catch {
            _Desktop._report("no file dialog: \(error)")
            done(.failure(error))
        }
    }

    private func dismiss() {
        isDismissed = true
        change()
    }

    /// Something beside where the scroll views are is another: the next frame is made anew.
    private func change() {
        kept = nil
        changed?()
    }

    /// A wheel moved a scroll view: all that the next frame need find out is where things are.
    private func wasTurned() {
        turned = true
        if rendering { stale = true } else { changed?() }
    }

    /// A change is told at once, or, while a frame is being made, once it has been.
    private func wasChanged() {
        unseen = true
        if rendering { stale = true } else { changed?() }
    }

    private var focused = FocusedValues()
    private var menuItems: [MenuItem] = []

    /// The menu item a key is the shortcut of, done; false when there is none, or it is disabled.
    func performShortcut(_ code: Int, ctrl: Bool, shift: Bool, alt: Bool, editingText: Bool = false) -> Bool {
        // A button's own comes first: the one on top, under a sheet or not. (Under a sheet, an alert or a popover the
        // menus' keys are not the window's behind it.)
        let typing =
            editingText || topLayer.contains { $0.id == interaction.focus && $0.keys?.type != nil }
        let own = topLayer.last {
            guard let shortcut = $0.shortcut.map({ MenuShortcut(key: $0.key.code, modifiers: $0.modifiers) }) else {
                return false
            }
            return shortcut.matches(code, ctrl: ctrl, shift: shift, alt: alt) && !(typing && shortcut.edits)
        }
        if let press = own?.press {
            press()
            change()
            return true
        }
        guard layers == 0 else { return false }
        guard
            let item = menuItems.flatMap(\.withSubitems).first(where: {
                $0.shortcut?.matches(code, ctrl: ctrl, shift: shift, alt: alt) == true
            }), item.enabled, !(typing && (item.yieldsToText || item.shortcut?.edits == true)), let action = item.action
        else { return false }
        action()
        change()
        return true
    }

    var hasMenu: Bool { interaction.menu != nil }

    func show(_ items: [MenuItem], at point: CGPoint, closed: @escaping @MainActor () -> Void) {
        interaction.menu = OpenMenu(items: items, origin: point, closed: closed)
        change()
    }

    /// The frame at the size and appearance of the view that is drawing it.
    func render(size: CGSize, isDark: Bool) -> RenderedFrame {
        rendering = true
        self.size = size
        self.isDark = isDark
        return render()
    }

    /// The view as it is now, drawn at the host's size.
    @discardableResult public func render() -> RenderedFrame {
        closed = false
        rendering = true
        // (read once: passes at times of their own would find what moves ever somewhere new, and never settle)
        graph.now = clock()
        let frame = settled()
        rendering = false
        askForWhatWasMissed()
        moving?(graph.isAnimating)
        return frame
    }

    /// A frame that does not show all that changed asks for another, unless every frame is such.
    private func askForWhatWasMissed() {
        guard stale else {
            staleFrames = 0
            return
        }
        staleFrames += 1
        if staleFrames <= Self.settleLimit { change() } else { sayUnsettled() }
    }

    private func sayUnsettled() {
        guard !saidUnsettled else { return }
        saidUnsettled = true
        _Desktop._report("the view changes itself every frame (an onChange, onAppear or updateNSView loop)")
    }

    /// The size the view asks for when none is proposed to it.
    func idealSize() -> CGSize {
        fittingSize(Proposal(width: nil, height: nil))
    }

    /// The size the view takes of a proposed one: within its least and its most, the proposed one.
    func fittingSize(_ proposal: Proposal) -> CGSize {
        // (what the last frame's tree goes by is asked for anew here)
        kept = nil
        let pass = Pass(graph: graph, interaction: interaction, surface: surface ?? ownSurface)
        pass.measure = measure
        var environment = EnvironmentValues()
        environment.colorScheme = isDark ? .dark : .light
        environment.appearsActive = appearsActive
        environment.container = ContainerSize(Proposal(size))
        let pending = graph.afterRender.count
        graph.measuring = true
        defer { graph.measuring = false }
        graph.beginRender()
        let node = Context(pass: pass, environment: environment).single(root)
        let asked = node.size(proposal, measure)
        graph.endRender()
        // (what measuring asked to have run after a frame is not run: there was none)
        graph.afterRender.removeLast(graph.afterRender.count - pending)
        pass.finish()
        return asked
    }

    /// What the last pass's scroll views have to tell their callbacks.
    private var scrollObservations: [@MainActor () -> Void] = []
    /// The callbacks never came to rest.
    private(set) var saidScrollUnsettled = false

    /// Runs something after some seconds, and gives what calls that off. (A test puts its own in.)
    var later: (@MainActor (Double, @escaping @MainActor () -> Void) -> @MainActor () -> Void)?
    /// The frame asked for when the first turning wheel is due to rest.
    private var wheelRest: (due: Double, cancel: @MainActor () -> Void)?

    /// One frame when a wheel's scrolling is over, for its callbacks to be told: none are drawn until then.
    private func awaitWheelRest() {
        let due = interaction.wheeled.values.min()
        guard due != wheelRest?.due else { return }
        wheelRest?.cancel()
        wheelRest = nil
        guard let due, let later else { return }
        let cancel = later(due - graph.now) { [weak self] in
            self?.wheelRest = nil
            self?.changed?()
        }
        wheelRest = (due, cancel)
    }

    private func settled() -> RenderedFrame {
        var frame = pass()
        // (whether the last callbacks told changed something, so that there is more to tell them)
        var restless = false
        for _ in 0..<Self.settleLimit where !graph.afterRender.isEmpty || !scrollObservations.isEmpty {
            // (the scroll callbacks wait for what the frame asked to have run, which may scroll: they hear of a
            //  frame that stands)
            let told = graph.afterRender.isEmpty
            let pending = told ? scrollObservations : graph.afterRender
            if told { scrollObservations = [] } else { graph.afterRender = [] }
            let before = graph.changes
            for action in pending { action() }
            if told { restless = graph.changes != before }
            if graph.changes != before { frame = pass() }
        }
        if !graph.afterRender.isEmpty { sayUnsettled() }
        if restless, !scrollObservations.isEmpty, !saidScrollUnsettled {
            saidScrollUnsettled = true
            _Desktop._report("a scroll callback's action tried to update multiple times per frame")
        }
        return frame
    }

    private func pass() -> RenderedFrame {
        passing = true
        defer { passing = false }
        stale = false
        let again = keptTree()
        kept = nil
        let pass = again?.pass ?? Pass(graph: graph, interaction: interaction, surface: surface ?? ownSurface)
        if let again {
            pass.parts = again.parts
        } else {
            pass.measure = measure
            pass.focusedBefore = focused
        }
        var environment = EnvironmentValues()
        environment.colorScheme = isDark ? .dark : .light
        environment.appearsActive = appearsActive
        environment.container = ContainerSize(Proposal(size))
        environment.dismiss = DismissAction { [weak self] in self?.dismiss() }
        var canvas = PaintCanvas(
            measure: measure, appearance: isDark ? ._dark : ._light, interaction: interaction, size: size)
        // (what the views read of observed objects: a change to any asks for another frame)
        if again == nil {
            frames.count += 1
            unseen = false
            // (a mark of this frame's own: a tracker of one gone by sets only its)
            observed = Mark()
        }
        turned = false
        placements.count += 1
        placed = Mark()
        let (drawn, number) = (frames.count, placements.count)
        let reused = again != nil
        let signal = ChangeSignal(mark: reused ? placed : observed) { [weak self] in
            guard let self, self.frames.count == drawn, !reused || self.placements.count == number else { return }
            self.changed?()
        }
        if again == nil { pass.animation = deferred ?? Transactions.animation }
        deferred = nil
        if again == nil { graph.beginRender() } else { graph.beginAgain() }
        interaction.seeking = interaction.scrollRequests
        interaction.scrollRequests = []
        var made: Kept?
        withObservationTracking {
            _ = again == nil ? frames.count : placements.count
            made = draw(pass, environment, &canvas, again)
        } onChange: {
            signal.raise()
        }
        // (what was for a scroll view that was not placed is for none)
        interaction.scrollAnimations = [:]
        // (a scroll view asked to move is drawn where it was: the frame is made again)
        if interaction.meetScrollRequests(canvas.scrollTargets) {
            graph.afterRender.append { [graph] in graph.invalidate() }
        }
        interaction.seeking = []
        scrollObservations = canvas.scrollObservations
        // (a scroll view that went while a wheel turned it has no more to say)
        interaction.wheeled = interaction.wheeled.filter { $0.value.isFinite && $0.value > graph.now }
        awaitWheelRest()
        graph.drewFrame(canvas.painter.bytes, canvas.pictures)
        if again == nil { graph.endRender() } else { graph.endAgain() }
        // (menus read what was focused a frame ago: another frame when what is published has changed)
        let changedFocus = Set(pass.focused.values.keys) != Set(focused.values.keys)
        focused = pass.focused
        menuItems = pass.menuItems
        if changedFocus { stale = true }
        regions = canvas.regions
        followStop()
        layers = pass.presentations.count
        escapes = pass.presentations.map(\.cancel)
        let title = pass.title ?? pass.documentTitle ?? ""
        // (an AppKit view among the parts may come to another size by itself, and a sheet's are not in the tree)
        if !closed, !stale, !interaction.scrolls.isEmpty || canvas.regions.contains(where: { $0.scroll != nil }),
            pass.animation == nil, pass.presentations.isEmpty, canvas.natives.isEmpty, interaction.menu == nil,
            graph.onlyScrolls
        {
            kept = made
        }
        pass.finish()
        return RenderedFrame(
            bytes: canvas.painter.bytes, elements: canvas.elements, boxes: canvas.boxes, texts: canvas.texts,
            lines: canvas.lines,
            missingSymbols: canvas.missingSymbols, title: title, pictures: canvas.pictures, natives: canvas.natives)
    }

    /// The last frame's tree, if nothing but its scroll views' places is another since: placed again it is this frame, with
    /// nothing resolved or measured anew.
    private func keptTree() -> Kept? {
        guard kept != nil, turned || graph.isAnimating, !unseen, !observed.isSet, !placed.isSet,
            interaction.scrollRequests.isEmpty, interaction.menu == nil,
            deferred == nil,
            Transactions.animation == nil
        else { return nil }
        return kept
    }

    private func draw(
        _ pass: Pass, _ environment: EnvironmentValues, _ canvas: inout PaintCanvas, _ again: Kept?
    ) -> Kept {
        let node = again?.node ?? Context(pass: pass, environment: environment).single(root)
        let kept = again ?? Kept(node: node, pass: pass, parts: pass.parts)
        let all = CGRect(origin: .zero, size: size)
        // (a Mac's window materials take their tint from the desktop behind the window, which a Wayland client cannot
        //  see: these are the opaque colors the Mac showed, over its own desktop, in tango tasks/mac/windows/r9. The
        //  default window is white in light and (34,37,39) in dark; the thick material is (35,36,39) in dark.)
        if paintsBackground {
            if let style = pass.windowBackground {
                if let material = style._material {
                    let dark = environment.colorScheme == .dark
                    let rgb: UInt32 = dark ? (material == .thick ? 0x232427 : 0x222527) : 0xffffff
                    canvas.fill(all, canvas.pick((rgb, 1), (rgb, 1)))
                } else {
                    canvas.paint(all, style, radius: 0)
                }
            } else {
                canvas.fill(all, canvas.pick((0xffffff, 1), (0x222527, 1)))
            }
        }
        if measuresFitting { fittingDrawn = node.size(Proposal(size), canvas.measure) }
        node.placeAligned(in: all, .center, &canvas)
        for (index, presentation) in pass.presentations.enumerated() {
            canvas.layer = index + 1
            drawPresentation(presentation, &canvas)
        }
        canvas.drawLeaving(pass.graph.leaving(by: pass.animation))
        canvas.layer = pass.presentations.count
        if let menu = interaction.menu {
            canvas.layer = pass.presentations.count + 1
            drawMenu(menu, &canvas)
        }
        // (an open menu has the window: the tooltip of what opened it does not lie over it)
        if interaction.menu == nil, let tip = interaction.tooltip { drawTooltip(tip.text, at: tip.at, &canvas) }
        return kept
    }

    private func drawTooltip(_ text: String, at: CGPoint, _ canvas: inout PaintCanvas) {
        let font = Font(size: 11)
        let node = TextNode(
            spans: [Span(text: text)],
            environment: {
                var e = EnvironmentValues()
                e.font = font
                return e
            }())
        let inner = node.size(Proposal(width: 260, height: nil), canvas.measure)
        let x = max(4, min(Double(at.x), Double(size.width - inner.width) - 16))
        let y = min(Double(at.y) + 18, Double(size.height - inner.height) - 12)
        let box = CGRect(x: x, y: y, width: Double(inner.width) + 12, height: Double(inner.height) + 8)
        canvas.shadow(box, radius: 5, alpha: 0.2, blur: 8, y: 2)
        canvas.fill(box, canvas.pick((0xf6f6f6, 1), (0x2f2f31, 1)), radius: 5)
        canvas.border(box, canvas.pick((0x000000, 0.12), (0xffffff, 0.15)), radius: 5, width: 0.5)
        node.place(box.insetBy(dx: 6, dy: 4), &canvas)
    }

    /// Waits for the tasks the view started (`.task`), and those they led to.
    public func settle() async {
        render()
        while !graph.unfinished.isEmpty {
            for task in graph.unfinished.values { await task.value }
            // (a button's own `Task` is not the graph's: let what is queued run)
            for _ in 0..<4 { await Task.yield() }
            render()
        }
    }

    /// The view going: tasks cancelled, `onDisappear`s run.
    public func close() {
        closed = true
        kept = nil
        graph.close()
        interaction.wheeled = [:]
        awaitWheelRest()
        moving?(false)
    }

    // MARK: Input

    /// The regions under a point, topmost first, down to the first that blocks.
    private func under(_ point: CGPoint) -> [Region] {
        var found: [Region] = []
        for region in regions.reversed() where region.contains(point) {
            found.append(region)
            if region.blocks { break }
        }
        return found
    }

    private func hover(_ point: CGPoint) {
        interaction.pointer = point
        let now = under(point)
        let ids = Set(now.map(\.id))
        for region in now { if let moved = region.moved, let at = region.local(point) { moved(at) } }
        guard ids != interaction.hovered else { return }
        let before = interaction.hovered
        interaction.hovered = ids
        for region in regions where region.hover != nil && ids.contains(region.id) != before.contains(region.id) {
            region.hover?(ids.contains(region.id))
        }
        interaction.tooltip = nil
        hoveredTooltip?(now.first { $0.tooltip != nil }?.id)
        change()
    }

    /// The ids of the parts of the last frame that have a tooltip.
    var tooltipParts: [String] { regions.filter { $0.tooltip != nil }.map(\.id) }

    /// The tooltip of the part with this id, if the pointer is still on it.
    func showTooltip(_ id: String) {
        guard interaction.hovered.contains(id),
            let text = regions.last(where: { $0.id == id && $0.tooltip != nil })?.tooltip
        else { return }
        interaction.tooltip = (id, text, interaction.pointer)
        change()
    }

    private func down(_ point: CGPoint) -> Bool {
        hover(point)
        interaction.tooltip = nil
        let hit = under(point).first { $0.down != nil || $0.press != nil || $0.blocks }
        captured = hit
        lastLocal = nil
        interaction.pressed = hit?.id
        // (a click elsewhere takes the focus from a field; buttons do not take it)
        let atStop = stop != nil && stop?.id == interaction.focus
        if let hit, hit.keys != nil {
            interaction.focus = hit.id
        } else if atStop || (hit?.press == nil && hit?.down == nil) {
            // (a press on nothing that does anything gives the keys to the focusable view around it, if there is one)
            interaction.focus = holder(at: point)
        }
        // (where the press is on the part is kept whatever it handles, for an up that ends behind the eye)
        if let hit, let at = hit.local(point) {
            lastLocal = at
            hit.down?(at)
        }
        change()
        return hit != nil
    }

    /// The pressed part as the frame last rendered has it: a view that turns or moves during the drag is followed, not
    /// taken as it was at the press. The press's own if the part is gone.
    private func current(_ pressed: Region) -> Region {
        guard let now = regions.last(where: { $0.id == pressed.id }) else { return pressed }
        var part = pressed
        part.unmap = now.unmap
        part.windowVisible = now.windowVisible
        return part
    }

    private func up(_ point: CGPoint) -> Bool {
        hover(point)
        let pressed = captured.map(current)
        captured = nil
        interaction.pressed = nil
        // (a release behind the eye still ends the press, at the last point the part was given)
        if let pressed, let up = pressed.up { up(pressed.local(point) ?? lastLocal ?? point) }
        // (the part as the last frame has it, if it is still the one under the pointer: its action is the view's as it
        //  is now, and a part gone or covered since the press does nothing)
        if let pressed, let now = under(point).first(where: { $0.press != nil || $0.blocks }), now.id == pressed.id {
            now.press?()
        }
        change()
        return pressed != nil
    }

    private func wheel(_ point: CGPoint, _ dx: Double, _ dy: Double) -> Bool {
        interaction.tooltip = nil
        return under(point).contains { $0.scroll?(dx, dy) == true || $0.blocks }
    }

    private func context(_ point: CGPoint) -> Bool {
        hover(point)
        let found = hasContext(at: point)
        under(point).first { $0.context != nil }?.context?(point)
        change()
        return found
    }

    /// The AppKit view shown frontmost at a point, if the pointer there is one's.
    func nativeView(at point: CGPoint) -> NSView? {
        under(point).first { $0.native != nil || $0.press != nil || $0.down != nil || $0.keys != nil || $0.blocks }?
            .native
    }

    /// Whether a sheet, an alert or a menu lies over the view, with the AppKit view `view` no part of it: it takes
    /// no keys then.
    func covers(_ view: NSView) -> Bool {
        (layers > 0 || interaction.menu != nil)
            && !topLayer.contains { region in region.native.map { view.isDescendant(of: $0) } ?? false }
    }

    /// Whether the secondary button does anything at a point.
    func hasContext(at point: CGPoint) -> Bool { under(point).contains { $0.context != nil || $0.blocks } }

    /// The keys gone elsewhere: nothing of the view's has them.
    func blur() {
        guard interaction.focus != nil else { return }
        interaction.focus = nil
        change()
    }

    /// The button or view Tab last came to, and where it was.
    private var stop: (id: String, at: CGPoint)?

    /// A button that is gone, or off, after it was pressed by the keyboard leaves the keys to the focusable view round
    /// it, as a press beside everything does.
    private func followStop() {
        guard let focus = interaction.focus else {
            stop = nil
            return
        }
        if let now = regions.last(where: { $0.id == focus && $0.keys != nil }) {
            stop = now.keys?.stop == true ? (focus, CGPoint(x: now.frame.midX, y: now.frame.midY)) : nil
        } else if let gone = stop, gone.id == focus {
            stop = nil
            interaction.focus = holder(at: gone.at)
            stale = true
            change()
        }
    }

    /// The focusable view at a point that a click there gives the keys to.
    private func holder(at point: CGPoint) -> String? {
        under(point).first { $0.keys != nil && $0.keys?.stop != true }?.id
    }

    private var topLayer: [Region] {
        let top = interaction.menu != nil ? layers + 1 : layers
        return regions.filter { $0.layer == top }
    }

    private func moveFocus(_ step: Int) -> Bool {
        // (as a Mac without full keyboard access: Tab goes between fields and lists)
        var ids: [String] = []
        for region in topLayer where region.keys?.tabs == true && !ids.contains(region.id) { ids.append(region.id) }
        guard !ids.isEmpty else { return false }
        let now = interaction.focus.flatMap { ids.firstIndex(of: $0) }
        interaction.focus = ids[now.map { ($0 + step + ids.count) % ids.count } ?? (step > 0 ? 0 : ids.count - 1)]
        if let focus = interaction.focus { interaction.edits[focus] = nil }
        change()
        return true
    }

    /// Whether the key was the view's. A menu, a sheet or an alert over it keeps every key.
    private func key(_ key: Int, shift: Bool, ctrl: Bool) -> Bool {
        if interaction.menu != nil {
            if key == VirtualKey.escape {
                interaction.menu = nil
                change()
            }
            return true
        }
        // (under a sheet or an alert Tab stays: it does not go on to what lies under)
        if key == VirtualKey.tab { return moveFocus(shift ? -1 : 1) || layers > 0 }
        let top = topLayer
        if let focus = interaction.focus, let taker = top.last(where: { $0.id == focus && $0.keys != nil })?.keys,
            taker.take(key, shift: shift, ctrl: ctrl)
        {
            return true
        }
        if !ctrl, let shortcut = top.last(where: { $0.shortcut?.key.code == key && $0.shortcut?.modifiers == [] }) {
            shortcut.press?()
            change()
            return true
        }
        guard layers > 0 else { return false }
        if key == VirtualKey.escape {
            escapes[layers - 1]()
            change()
        }
        return true
    }

    private func type(_ text: String) -> Bool {
        guard interaction.menu == nil, let focus = interaction.focus,
            let taker = topLayer.last(where: { $0.id == focus && $0.keys != nil })?.keys
        else { return interaction.menu != nil || layers > 0 }
        if taker.textHandlers.contains(where: { $0(text) }) { return true }
        guard let type = taker.type else { return layers > 0 }
        type(text)
        return true
    }

    /// The primary button pressed and released at a point of the frame last rendered.
    public func click(_ point: CGPoint) {
        _ = down(point)
        render()
        _ = up(point)
    }

    /// Input on the frame last rendered, as the host gives a slot's. False: nothing of the view's took it, and it is
    /// whatever holds the view's.
    @discardableResult public func handle(_ event: SlotEvent) -> Bool {
        switch event {
        case .move(let x, let y, _, _, _):
            hover(CGPoint(x: x, y: y))
            let point = CGPoint(x: x, y: y)
            if let captured {
                let part = current(captured)
                if let at = part.local(point) {
                    lastLocal = at
                    part.drag?(at)
                }
            }
            return captured != nil
        case .down(let x, let y, _, _, let modifiers):
            interaction.modifiers = modifiers
            return down(CGPoint(x: x, y: y))
        case .up(let x, let y, _, _, _): return up(CGPoint(x: x, y: y))
        case .context(let x, let y, _, _, _): return context(CGPoint(x: x, y: y))
        case .wheel(let x, let y, _, _, let dx, let dy, _): return wheel(CGPoint(x: x, y: y), dx, dy)
        case .key(let code, let modifiers): return key(code, shift: modifiers.shift, ctrl: modifiers.ctrl)
        case .char(let text, let modifiers): return !modifiers.ctrl && type(text)
        case .leave:
            hover(CGPoint(x: -1, y: -1))
            return true
        case .cancel:
            captured = nil
            interaction.pressed = nil
            change()
            return true
        case .keyup, .unknown: return false
        }
    }
}

@Observable private final class FrameCount {
    var count = 0
}

/// A change to an observed object, told on the main thread.
private struct ChangeSignal: Sendable {
    /// Set as the change is made.
    let mark: Mark
    let tell: @MainActor @Sendable () -> Void
    init(mark: Mark, _ tell: @escaping @MainActor @Sendable () -> Void) {
        self.mark = mark
        self.tell = tell
    }
    func raise() {
        mark.set()
        // (observation says so before the value is there: the frame is asked for once the change is made)
        let tell = tell
        Task { @MainActor in tell() }
    }
}

/// Set once, from whatever thread changes the object.
private final class Mark: @unchecked Sendable {
    private let lock = NSLock()
    private var made = false
    var isSet: Bool { lock.withLock { made } }
    func set() { lock.withLock { made = true } }
}
