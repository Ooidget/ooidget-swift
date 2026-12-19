import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// A shadow is cast by what a view draws, with the radius as the Gaussian's standard deviation (pictures of the Mac: tango
/// tasks/linux/oracle, h2_shadow_*).
@MainActor @Suite struct ShadowTests {
    private func list(_ view: some View) throws -> [Drawn] {
        Drawn.read(try Driven(view, size: CGSize(width: 360, height: 280)).frame.bytes)
    }
    private func places(_ list: [Drawn], _ is: (Drawn) -> Bool) -> [Int] { list.indices.filter { `is`(list[$0]) } }
    private func isPush(_ drawn: Drawn) -> Bool { if case .pushShadow = drawn { true } else { false } }
    private func isFade(_ drawn: Drawn) -> Bool { if case .pushOpacity = drawn { true } else { false } }

    @Test func aViewIsDrawnOnceInAGroupThatCastsItsShadow() throws {
        let list = try list(
            Circle().fill(.red).frame(width: 90, height: 90).shadow(color: .black, radius: 8, x: 3, y: 4))
        let start = try #require(places(list, isPush).first)
        let end = try #require(list.firstIndex(of: .popShadow))
        guard case .pushShadow(let area, let sigma, let dx, let dy, let colour) = list[start] else { return }
        #expect(sigma == 8 && dx == 3 && dy == 4 && colour == 0x0000_00ff)
        let box = try #require(Array(list[start..<end]).fills.first?.0)
        #expect(list.fills.filter { $0.0 == box }.count == 1)
        // (the host keeps a picture of the area: the view, its blur, and that moved)
        #expect(area.contains(box.insetBy(dx: -24, dy: -24)))
        #expect(area.contains(box.insetBy(dx: -24, dy: -24).offsetBy(dx: 3, dy: 4)))
        #expect(area.width < box.width + 56 && area.height < box.height + 56)
    }

    @Test func aShadowOfAShadowHoldsTheFirst() throws {
        let list = try list(Color.red.frame(width: 100, height: 70).shadow(radius: 8).shadow(radius: 5, x: 30, y: 20))
        let pushes = places(list, isPush)
        try #require(pushes.count == 2)
        guard case .pushShadow(let outer, let sigma, _, _, _) = list[pushes[0]],
            case .pushShadow(let inner, _, _, _, _) = list[pushes[1]]
        else { return }
        #expect(sigma == 5 && outer.contains(inner.offsetBy(dx: 30, dy: 20)) && outer.contains(inner))
    }

    @Test func eachViewInAContainerCastsItsOwnShadow() throws {
        // (on those before it, as the Mac draws a text on a background or a badge on a card)
        let stack = ZStack {
            Color.red.frame(width: 120, height: 80)
            Text("two\nlines")
        }
        let list = try list(stack.shadow(radius: 8))
        let pushes = places(list, isPush)
        let pops = places(list) { $0 == .popShadow }
        try #require(pushes.count == 2 && pops.count == 2)
        #expect(pops[0] < pushes[1] && Array(list[pushes[0]...pops[0]]).texts.isEmpty)
        #expect(Array(list[pushes[1]...pops[1]]).texts.count == 2)
        // (what a clip leaves casts as one, and nothing in it a shadow of its own)
        let clipped = try self.list(stack.clipShape(.rect(cornerRadius: 12)).shadow(radius: 8))
        let push = try #require(places(clipped, isPush).first)
        #expect(places(clipped, isPush).count == 1)
        guard case .clip = clipped[push + 1] else {
            Issue.record("the clip is not what casts")
            return
        }
    }

    @Test func aShadowRoundAScaledViewIsNotScaledAndOneRoundATurnedViewIsOfAllOfIt() throws {
        let stack = ZStack {
            Color.red.frame(width: 80, height: 60)
            Color.yellow.frame(width: 30, height: 20)
        }
        let scaled = try list(stack.scaleEffect(1.6).shadow(radius: 8, x: 4, y: 12))
        let pushes = places(scaled, isPush)
        #expect(pushes.count == 2)
        for at in pushes {
            guard case .pushShadow(_, let sigma, let dx, let dy, _) = scaled[at] else { continue }
            #expect(abs(sigma * 1.6 - 8) < 0.001 && abs(dx * 1.6 - 4) < 0.001 && abs(dy * 1.6 - 12) < 0.001)
        }
        // (what comes after the scaled view has the shadow it was given)
        let beside = try list(
            VStack {
                Color.red.frame(width: 40, height: 30).scaleEffect(1.6)
                Color.yellow.frame(width: 30, height: 20)
            }.shadow(radius: 8))
        guard case .pushShadow(_, let sigma, _, _, _)? = places(beside, isPush).last.map({ beside[$0] }) else {
            Issue.record("no shadow")
            return
        }
        #expect(sigma == 8)
        #expect(places(try list(stack.rotationEffect(.degrees(30)).shadow(radius: 8)), isPush).count == 1)
    }

    @Test func whatIsOffTheWindowIsDrawnWhileItsShadowIsOnIt() throws {
        func marks(_ view: some View) throws -> Int {
            try list(view).count {
                switch $0 {
                case .text, .fill, .stroke: true
                default: false
                }
            }
        }
        // (more than the window itself draws)
        let bare = try marks(Color.clear)
        func inked(_ view: some View) throws -> Bool { try marks(view) > bare }
        for (x, y) in [(900.0, 0.0), (0, 900)] {
            #expect(try inked(Text("Away").offset(x: -x, y: -y).shadow(radius: 4, x: x, y: y)))
            #expect(try !inked(Text("Away").offset(x: -x, y: -y).shadow(radius: 4)))
            #expect(try inked(Image(systemName: "plus").offset(x: -x, y: -y).shadow(radius: 4, x: x, y: y)))
            #expect(try !inked(Image(systemName: "plus").offset(x: -x, y: -y).shadow(radius: 4)))
        }
        // (a shadow round a turned and a scaled view is as long as it says out there, and not in there)
        let turned = Text("Away").offset(x: -4500).scaleEffect(0.2).rotationEffect(.degrees(45))
        #expect(try inked(turned.shadow(radius: 4, x: 640, y: 640)))
        #expect(try !inked(turned.shadow(radius: 4)))
    }

    @Test func aFadedViewFadesWithItsShadow() throws {
        let faded = try list(Color.red.frame(width: 100, height: 70).opacity(0.5).shadow(radius: 8))
        let fade = try #require(places(faded, isFade).first)
        #expect(fade < (try #require(places(faded, isPush).first)))
        // (a colour seen through is not a faded view: its shadow shows through it)
        let clear = try list(Color.red.opacity(0.5).frame(width: 100, height: 70).shadow(radius: 8))
        #expect(places(clear, isFade).isEmpty && places(clear, isPush).count == 1)
    }

    @Test func aShadowOfNoColourAndOneOfNothingCostNothing() throws {
        #expect(
            places(try list(Color.red.frame(width: 100, height: 70).shadow(color: .clear, radius: 8)), isPush).isEmpty)
        let empty = try list(Color.red.frame(width: 100, height: 70).opacity(0).shadow(radius: 8))
        #expect(places(empty, isPush).isEmpty)
        // (a view whose shadow has no colour is drawn all the same)
        let uncast = try list(Color.red.frame(width: 100, height: 70).shadow(color: .clear, radius: 8))
        #expect(uncast.fills.contains { $0.0.size == CGSize(width: 100, height: 70) })
    }

    @Test func aShadowTakesTheChangesOfColourRoundItAndNotThoseInIt() throws {
        func colour(_ view: some View) throws -> UInt32? {
            let list = try list(view)
            guard case .pushShadow(_, _, _, _, let colour)? = places(list, isPush).first.map({ list[$0] }) else {
                return nil
            }
            return colour
        }
        let box = Color.white.frame(width: 100, height: 70)
        #expect(try colour(box.colorInvert().shadow(color: .black, radius: 8)) == 0x0000_00ff)
        #expect(try colour(box.shadow(color: .black, radius: 8).colorInvert()) == 0xffff_ffff)
    }

    @Test func aReaderOfTheGeometryIsAContainerAndAControlIsOneThing() throws {
        let reader = GeometryReader { _ in
            ZStack {
                Color.red.frame(width: 120, height: 80)
                Color.yellow.frame(width: 50, height: 40)
            }
        }
        #expect(places(try list(reader.shadow(radius: 4)), isPush).count == 2)
        let toggle = Toggle("", isOn: .constant(true)).labelsHidden()
        #expect(places(try list(toggle.toggleStyle(.switch).shadow(radius: 4)), isPush).count == 1)
        #expect(places(try list(toggle.toggleStyle(.checkbox).shadow(radius: 4)), isPush).count == 1)
        let field = TextField("Name", text: .constant("Ada")).textFieldStyle(.roundedBorder)
        #expect(places(try list(field.shadow(radius: 4)), isPush).count == 1)
    }
}
