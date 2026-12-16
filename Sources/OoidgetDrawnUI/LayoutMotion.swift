import Foundation

// A view that the layout around it moves or resizes in an animated change goes there by that animation. Layout itself is
// made at once, as SwiftUI makes it: only what draws is shown on its way.
//
// As SwiftUI's, places are a parent's: a stack or a list's row keeps what is in it relative to itself, and is moved
// with all of it. What comes into one that is on its way so comes where the rest of it is.

/// Where the views that draw were put, by identity, and those still on their way there.
struct LayoutMotions {
    /// Which view: by its path, and for a container by how many are around it (a stack that holds only a stack is at
    /// its path), for a list's row by its tag too. (No string is made of these: it would be made for every row at every
    /// frame, and `1` and "1" would be one.)
    struct Key: Hashable {
        let path: String
        var level = 0
        var tag: AnyHashable?
    }

    /// What a view's motion takes in.
    enum Kind {
        /// Its place and size.
        case view
        /// Its place only, and only if it held something: what draws in it has its own size's.
        case container
        /// A scroll view, which is also what it shows: its place and size, and only if it was somewhere.
        case viewport

        var isSized: Bool { self != .container }
    }

    /// The places of this frame and the last, each in the nearest container as that is shown.
    private var now: [(key: Key, rect: CGRect)] = []
    private var before: [(key: Key, rect: CGRect)] = []
    /// `before` by identity: made only for a frame with an animation.
    private var earlier: [Key: CGRect]?
    private var moving: [Key: (wave: Wave, asked: Int)] = [:]
    /// How many of them were placed in this frame.
    private var placed = 0
    /// The waves this frame's changes began, one for all that change alike.
    private var begun: [Wave.Change: Wave] = [:]
    private var frame = 0
    private var container = Container()

    /// Where places are counted from, and how far the containers around have been moved.
    struct Container {
        var origin = CGPoint.zero
        var shift = CGPoint.zero
        /// How far the scroll views inside the container have moved what is being placed: a scroll, or an offset that
        /// goes with a change, is never taken for the layout's.
        var scrolled = CGPoint.zero
        var depth = 0
    }

    var isMoving: Bool { !moving.isEmpty }
    var shift: CGPoint { container.shift }
    var scrolled: CGPoint {
        get { container.scrolled }
        set { container.scrolled = newValue }
    }

    mutating func begin() {
        frame += 1
        swap(&now, &before)
        now.removeAll(keepingCapacity: true)
        earlier = nil
        begun = [:]
        placed = 0
        container = Container()
    }

    /// What was not placed in this frame is on its way no longer.
    mutating func end() {
        if placed != moving.count { moving = moving.filter { $0.value.asked == frame } }
    }

    /// Where the view `key`, laid out in `rect`, is shown at `time`. A change without an animation moves where it is
    /// going, and what is left of the way there stays as it was.
    mutating func shown(_ key: String, in rect: CGRect, by animation: Animation?, at time: Double) -> CGRect {
        shown(Key(path: key), .view, in: rect, by: animation, at: time)
    }

    private mutating func shown(
        _ key: Key, _ kind: Kind, in rect: CGRect, by animation: Animation?, at time: Double
    ) -> CGRect {
        let place = CGRect(
            x: rect.minX - container.origin.x - container.scrolled.x,
            y: rect.minY - container.origin.y - container.scrolled.y, width: rect.width, height: rect.height)
        now.append((key, place))
        if animation == nil, moving.isEmpty { return rect }
        let offset = offset(of: key, kind, at: place, by: animation, at: time)
        if offset == .zero { return rect }
        return CGRect(
            x: rect.minX + offset.x, y: rect.minY + offset.y, width: max(0, rect.width + offset.z),
            height: max(0, rect.height + offset.w))
    }

    /// How far the view is from its place, as a change of x, y, width and height.
    private mutating func offset(
        of key: Key, _ kind: Kind, at place: CGRect, by animation: Animation?, at time: Double
    ) -> SIMD4<Double> {
        let index = moving.index(forKey: key)
        var wave = index.map { moving.values[$0].wave }
        // (a container that had nothing in it was nowhere: what comes into it comes where it belongs)
        if let animation, let old = earlierPlace(of: key), kind == .view || !old.isEmpty {
            // (to a 1024th of a point: all moved alike then share a wave, and a sum that does not come out even is no
            //  move)
            func part(_ new: CGFloat, _ old: CGFloat) -> Double { (Double(new - old) * 1024).rounded() / 1024 }
            var change = SIMD4(part(place.minX, old.minX), part(place.minY, old.minY), 0, 0)
            if kind.isSized { (change.z, change.w) = (part(place.width, old.width), part(place.height, old.height)) }
            if change != .zero { wave = self.wave(Wave.Change(from: wave, by: change, animation), at: time) }
        }
        guard let wave else { return .zero }
        let offset = wave.offset(at: time, frame: frame)
        if !wave.isMoving {
            moving[key] = nil
        } else if let index, moving.values[index].wave === wave {
            if moving.values[index].asked != frame { placed += 1 }
            moving.values[index].asked = frame
        } else {
            if index.map({ moving.values[$0].asked != frame }) ?? true { placed += 1 }
            moving[key] = (wave, frame)
        }
        return offset
    }

    private mutating func wave(_ change: Wave.Change, at time: Double) -> Wave {
        if let wave = begun[change] { return wave }
        var motion = change.from?.motion ?? Motion([0, 0, 0, 0])
        let target = motion.target
        motion.go(to: target.indices.map { target[$0] + change.by[$0] }, by: change.animation, at: time)
        let wave = Wave(motion)
        begun[change] = wave
        return wave
    }

    private mutating func earlierPlace(of key: Key) -> CGRect? {
        if earlier == nil { earlier = Dictionary(before.map { ($0.key, $0.rect) }, uniquingKeysWith: { $1 }) }
        return earlier?[key]
    }

    /// The container `path`, laid out in `rect`: where it is shown, which is where its content is to be laid out from,
    /// and what to give `leave` after that.
    mutating func enter(
        _ path: String, tag: AnyHashable?, _ kind: Kind, in rect: CGRect, by animation: Animation?, at time: Double
    ) -> (rect: CGRect, outside: Container) {
        let key = Key(path: path, level: container.depth + 1, tag: tag)
        let at = shown(key, kind, in: rect, by: animation, at: time)
        let by = CGPoint(x: at.minX - rect.minX, y: at.minY - rect.minY)
        let outside = container
        let shift = CGPoint(x: outside.shift.x + by.x, y: outside.shift.y + by.y)
        container = Container(origin: at.origin, shift: shift, depth: outside.depth + 1)
        return (at, outside)
    }

    /// Places are counted from `origin`, with nothing moved around: for what has a motion of its own to be there.
    mutating func anchor(at origin: CGPoint) -> Container {
        defer { container = Container(origin: origin, depth: container.depth) }
        return container
    }

    mutating func leave(_ outside: Container) { container = outside }
}

/// One motion for all that changed alike at once: how far they are from their places.
private final class Wave {
    /// What begins a wave: the one the view was on, how its place changed, and by what.
    struct Change: Hashable {
        let from: Wave?
        let by: SIMD4<Double>
        let animation: Animation

        init(from: Wave?, by: SIMD4<Double>, _ animation: Animation) {
            self.from = from
            self.by = by
            self.animation = animation
        }

        static func == (a: Change, b: Change) -> Bool {
            a.from === b.from && a.by == b.by && a.animation == b.animation
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(from.map(ObjectIdentifier.init))
            hasher.combine(by)
        }
    }

    /// Its target is the sum of the changes made, negated by the way still to go.
    private(set) var motion: Motion
    private var value = SIMD4<Double>.zero
    private var frame = 0

    init(_ motion: Motion) { self.motion = motion }

    var isMoving: Bool { motion.isMoving }

    /// Asked once a frame, however many are on it.
    func offset(at time: Double, frame: Int) -> SIMD4<Double> {
        if self.frame != frame {
            self.frame = frame
            let now = motion.value(at: time)
            let target = motion.target
            value = SIMD4(now[0] - target[0], now[1] - target[1], now[2] - target[2], now[3] - target[3])
        }
        return value
    }
}

extension Context {
    /// What the layout motion of a view that is the only one at this path to draw goes by. (No name is added to the
    /// path: this is made for every control at every frame.)
    var placing: Mover { Mover(graph: graph, key: path, animation: animation) }
}

extension Mover {
    /// Where this view, laid out in `rect`, is shown now.
    func frame(_ rect: CGRect) -> CGRect {
        guard !graph.measuring else { return rect }
        return graph.layout.shown(key, in: rect, by: animation, at: graph.now)
    }

    /// `body` lays this container's content out where the container is shown: in `rect`'s size, from the origin it
    /// is given; a `viewport` is given the size it is shown at too. `tag` tells a list's rows apart.
    func container(
        _ rect: CGRect, _ canvas: inout PaintCanvas, tag: AnyHashable? = nil, as kind: LayoutMotions.Kind = .container,
        _ body: (_ shown: CGRect, inout PaintCanvas) -> Void
    ) {
        guard !graph.measuring else { return body(rect, &canvas) }
        let (shown, outside) = graph.layout.enter(
            key, tag: tag, kind, in: rect, by: animation, at: graph.now)
        let shift = canvas.shift
        canvas.shift = graph.layout.shift
        body(shown, &canvas)
        canvas.shift = shift
        graph.layout.leave(outside)
    }
}

/// A control, shown where its layout motion has it.
final class MovedNode: Wrapper {
    private let mover: Mover

    init(_ content: Node, _ mover: Mover) {
        self.mover = mover
        super.init(content)
    }

    override func place(_ rect: CGRect, _ canvas: inout PaintCanvas) { content.place(mover.frame(rect), &canvas) }
}
