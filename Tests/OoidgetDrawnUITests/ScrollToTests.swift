import Foundation
import Testing

@testable import OoidgetDrawnUI

// `ScrollViewProxy.scrollTo`: where the view asked for ends up, read from the boxes the frame names.

private let size = CGSize(width: 200, height: 300)

@MainActor private final class Reader {
    var proxy: ScrollViewProxy?
    func keep(_ proxy: ScrollViewProxy) { self.proxy = proxy }
}

extension View {
    /// Names the box this view is put in.
    fileprivate func probe(_ name: String) -> some View {
        around { node, rect, canvas in
            canvas.element("probe", name, rect)
            node.place(rect, &canvas)
        }
    }
}

/// A hundred rows 40 high with no space between, in a scroll view.
private struct Rows: View {
    let reader: Reader
    var body: some View {
        ScrollViewReader { proxy in
            let _ = reader.keep(proxy)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(0..<100, id: \.self) { Text("row \($0)").frame(height: 40).probe("row \($0)") }
                    Color.clear.frame(height: 1).probe("end").id("end")
                }
            }
        }
    }
}

private struct Listed: View {
    let reader: Reader
    var body: some View {
        ScrollViewReader { proxy in
            let _ = reader.keep(proxy)
            List {
                ForEach(0..<100, id: \.self) { Text("item \($0)") }
            }
        }
    }
}

/// Tango's way: the arrows choose, and the change of the selection is scrolled to.
private struct Choosing: View {
    @State private var chosen: Int? = 0
    var body: some View {
        ScrollViewReader { proxy in
            List(selection: $chosen) {
                ForEach(0..<100, id: \.self) { Text("item \($0)").tag($0).id($0) }
            }
            .onChange(of: chosen) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }
}

/// A row of chips that scrolls sideways, far down a page that scrolls.
private struct Nested: View {
    let reader: Reader
    var body: some View {
        ScrollViewReader { proxy in
            let _ = reader.keep(proxy)
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 500)
                    ScrollView(.horizontal) {
                        HStack(spacing: 0) {
                            ForEach(0..<20, id: \.self) {
                                Text("chip \($0)").frame(width: 50, height: 40).probe("chip \($0)")
                            }
                        }
                    }
                    .frame(height: 40)
                    Color.clear.frame(height: 500)
                }
            }
        }
    }
}

private struct Sectioned: View {
    let reader: Reader
    let form: Bool
    var parts: some View {
        ForEach(0..<10, id: \.self) { part in
            Section("part \(part)") {
                ForEach(0..<4, id: \.self) { Text("row \(part).\($0)") }
            }
        }
    }
    var body: some View {
        ScrollViewReader { proxy in
            let _ = reader.keep(proxy)
            if form { Form { parts }.formStyle(.grouped) } else { List { parts } }
        }
    }
}

@MainActor private final class Clock {
    var now = 100.0
}

@MainActor private struct Stage<Root: View> {
    let driven: Driven<Root>
    let clock = Clock()
    let reader = Reader()

    init(_ root: (Reader) -> Root) throws {
        driven = try Driven(root(reader), size: size)
        driven.host.clock = { [clock] in clock.now }
        _ = driven.frame
    }

    var proxy: ScrollViewProxy { get throws { try #require(reader.proxy) } }

    func box(_ name: String) throws -> CGRect {
        try driven.element(name, role: name.hasPrefix("item") ? "row" : "probe").frame
    }
}

@MainActor @Suite struct ScrollToTests {
    @Test(arguments: [(UnitPoint.top, 0.0), (.center, 130), (.bottom, 260)])
    func theAnchorOfTheViewIsPutOnTheAnchorOfTheScrollView(anchor: UnitPoint, top: Double) throws {
        let stage = try Stage { Rows(reader: $0) }
        try stage.proxy.scrollTo(80, anchor: anchor)
        #expect(abs(try stage.box("row 80").minY - top) < 0.5)
    }

    @Test func aListRowIsPutAtTheTop() throws {
        let stage = try Stage { Listed(reader: $0) }
        try stage.proxy.scrollTo(80, anchor: .top)
        #expect(abs(try stage.box("item 80").minY) < 0.5)
        try stage.proxy.scrollTo(40, anchor: .bottom)
        #expect(abs(try stage.box("item 40").maxY - size.height) < 0.5)
    }

    @Test func withNoAnchorItGoesAsLittleAsShowsTheView() throws {
        let stage = try Stage { Rows(reader: $0) }
        try stage.proxy.scrollTo(80)
        #expect(abs(try stage.box("row 80").maxY - size.height) < 0.5)
        // (in view already: nothing moves)
        try stage.proxy.scrollTo(77)
        #expect(abs(try stage.box("row 80").maxY - size.height) < 0.5)
        try stage.proxy.scrollTo(10)
        #expect(abs(try stage.box("row 10").minY) < 0.5)
    }

    @Test func theContentsEndsAreNotPassed() throws {
        let stage = try Stage { Rows(reader: $0) }
        try stage.proxy.scrollTo(99, anchor: .top)
        #expect(abs(try stage.box("end").maxY - size.height) < 0.5)
        try stage.proxy.scrollTo(0, anchor: .bottom)
        #expect(abs(try stage.box("row 0").minY) < 0.5)
    }

    @Test func aViewByItsOwnIdIsFound() throws {
        let stage = try Stage { Rows(reader: $0) }
        try stage.proxy.scrollTo("end", anchor: .bottom)
        #expect(abs(try stage.box("end").maxY - size.height) < 0.5)
    }

    @Test(arguments: [false, true]) func aSectionIsScrolledToByItsId(form: Bool) throws {
        let stage = try Stage { Sectioned(reader: $0, form: form) }
        try stage.proxy.scrollTo(5, anchor: .top)
        let header = try #require(stage.driven.frame.lines.first { $0.words == "part 5" })
        #expect(header.frame.minY >= -0.5 && header.frame.minY < 20)
    }

    @Test func anIdNoViewHasDoesNothing() throws {
        let stage = try Stage { Rows(reader: $0) }
        try stage.proxy.scrollTo(20, anchor: .top)
        _ = stage.driven.frame
        try stage.proxy.scrollTo(200, anchor: .top)
        try stage.proxy.scrollTo("nowhere")
        #expect(abs(try stage.box("row 20").minY) < 0.5)
    }

    @Test func theWheelGoesOnFromThere() throws {
        let stage = try Stage { Rows(reader: $0) }
        try stage.proxy.scrollTo(20, anchor: .top)
        _ = stage.driven.frame
        stage.driven.host.handle(.wheel(x: 100, y: 100, w: 200, h: 300, dx: 0, dy: 1, modifiers: .init()))
        #expect(abs(try stage.box("row 20").minY - 40) < 0.5)
    }

    @Test(arguments: [Animation.linear(duration: 1), .easeInOut(duration: 1), .snappy(duration: 0.5)])
    func insideWithAnimationItGoesAlongTheAnimation(animation: Animation) throws {
        let stage = try Stage { Rows(reader: $0) }
        let proxy = try stage.proxy
        withAnimation(animation) { proxy.scrollTo(7, anchor: .top) }
        var motion = Motion([0])
        motion.go(to: [280], by: animation, at: 100)
        // (row 7 is 280 down, in sight all the way: it is as far up as the scroll has gone)
        for time in [100.0, 100.05, 100.1, 100.25, 100.5, 100.75] {
            stage.clock.now = time
            #expect(abs(280 - (try stage.box("row 7").minY) - motion.value(at: time)[0]) <= 2.8, "at \(time)")
        }
        stage.clock.now = 110
        #expect(abs(try stage.box("row 7").minY) < 0.5)
    }

    @Test func theSelectionMovedByTheArrowsStaysInView() throws {
        let view = try Driven(Choosing(), size: size)
        view.click(try view.element("item 0", role: "row"))
        for _ in 0..<30 {
            view.press(VirtualKey.down)
            _ = view.frame
        }
        let row = try view.element("item 30", role: "row")
        #expect(row.selected)
        #expect(abs(row.frame.maxY - size.height) < 0.5)
    }

    @Test func everyScrollViewAroundItShowsIt() throws {
        let stage = try Stage { Nested(reader: $0) }
        try stage.proxy.scrollTo(15, anchor: .center)
        let chip = try stage.box("chip 15")
        #expect(abs(chip.midX - size.width / 2) < 0.5)
        #expect(abs(chip.midY - size.height / 2) < 0.5)
    }
}
