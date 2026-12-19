import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// A fade is of each view of a container by itself, as on the Mac (tango tasks/linux/oracle, h2_fade_*).
@MainActor @Suite struct FadeTests {
    private var pair: some View {
        ZStack {
            Color.red.frame(width: 120, height: 80)
            Color.yellow.frame(width: 50, height: 40)
        }
    }
    private func list(_ view: some View) throws -> [Drawn] {
        Drawn.read(try Driven(view, size: CGSize(width: 360, height: 280)).frame.bytes)
    }
    /// How much is seen of the boxes of the pair, and whether a group fades them.
    private func seen(_ view: some View) throws -> (alphas: [UInt32], groups: Int) {
        let list = try list(view)
        let sizes = [CGSize(width: 120, height: 80), CGSize(width: 50, height: 40)]
        let alphas = list.fills.filter { sizes.contains($0.0.size) }.compactMap { fill -> UInt32? in
            if case .solid(let colour) = fill.1 { colour & 0xff } else { nil }
        }
        return (alphas, list.filter { if case .pushOpacity = $0 { true } else { false } }.count)
    }

    @Test func eachViewIsFadedByItselfThroughWhatIsRoundIt() throws {
        for seen in [
            try seen(pair.opacity(0.5)), try seen(pair.clipShape(.circle).opacity(0.5)),
            try seen(pair.rotationEffect(.degrees(30)).opacity(0.5)), try seen(pair.scaleEffect(1.5).opacity(0.5)),
            try seen(pair.rotation3DEffect(.degrees(40), axis: (x: 0, y: 1, z: 0)).opacity(0.5)),
            try seen(pair.blur(radius: 3).opacity(0.5)),
        ] {
            #expect(seen.alphas.count == 2 && seen.alphas.allSatisfy { (127...128).contains($0) }, "\(seen)")
            #expect(seen.groups == 0)
        }
        let twice = try seen(pair.opacity(0.5).opacity(0.5))
        #expect(twice.alphas.allSatisfy { (63...64).contains($0) } && twice.groups == 0)
        // (and what is beside it not at all)
        let beside = try seen(
            VStack {
                Color.red.frame(width: 120, height: 80).opacity(0.5)
                Color.yellow.frame(width: 50, height: 40)
            })
        #expect(beside.alphas.last == 255 && beside.groups == 0)
    }

    @Test func aCompositingGroupIsFadedAsOne() throws {
        let seen = try seen(pair.compositingGroup().opacity(0.5))
        #expect(seen.alphas == [255, 255] && seen.groups == 1)
    }

    @Test func aControlIsFadedAsOne() throws {
        let toggle = Toggle("", isOn: .constant(true)).labelsHidden().toggleStyle(.switch)
        #expect(try seen(toggle.opacity(0.5)).groups == 1)
    }

    @Test func aViewAndItsShadowAreFadedAsOneAndAClipsShadowIsOfWhatIsFaded() throws {
        let box = Color.red.frame(width: 120, height: 80)
        func order(_ view: some View) throws -> [String] {
            try list(view).compactMap {
                switch $0 {
                case .pushShadow: "shadow"
                case .pushOpacity: "fade"
                default: nil
                }
            }
        }
        // (a view and its shadow are faded as one picture, whichever was asked for first)
        for view in [AnyView(box.opacity(0.5).shadow(radius: 4)), AnyView(box.shadow(radius: 4).opacity(0.5))] {
            #expect(try order(view) == ["fade", "shadow"])
            #expect(try seen(view).alphas == [255])
        }
        #expect(try order(box.shadow(radius: 4).scaleEffect(1.5).opacity(0.5)) == ["fade", "shadow"])
        // (a clip casts as one, and each view in it is faded by itself: the shadow shows through them)
        let clipped = pair.clipShape(.circle)
        for view in [AnyView(clipped.opacity(0.5).shadow(radius: 4)), AnyView(clipped.shadow(radius: 4).opacity(0.5))] {
            #expect(try order(view) == ["shadow"])
            #expect(try seen(view).alphas.allSatisfy { (127...128).contains($0) })
        }
    }

    @Test func wordsAndSymbolsTakeTheFadeWithNoGroup() throws {
        let row = HStack {
            Image(systemName: "chevron.right")
            Text("Two words")
        }
        #expect(try seen(row.opacity(0.5)).groups == 0)
        // (an emoji is a picture, which the text's colour does not fade)
        #expect(try seen(Text("Done \u{1F600}").opacity(0.5)).groups == 1)
        // (with a shadow the words and it are one picture)
        #expect(try seen(Text("Two words").shadow(radius: 4).opacity(0.5)).groups == 1)
    }

    @Test func whatComesAfterAFadeInAClipIsNotFaded() throws {
        let view = VStack(spacing: 0) {
            Color.red.frame(width: 120, height: 80).clipShape(.circle).opacity(0.5)
            Color.yellow.frame(width: 50, height: 40)
        }
        let seen = try seen(view.clipShape(.rect(cornerRadius: 8)))
        #expect(seen.alphas.count == 2 && (127...128).contains(seen.alphas[0]) && seen.alphas[1] == 255)
    }
}
