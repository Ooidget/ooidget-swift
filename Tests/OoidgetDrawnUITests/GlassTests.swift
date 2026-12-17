import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
import Testing

@testable import OoidgetDrawnUI

/// One surface of the recipe: how it is asked for, and the numbers the draw list must carry for it, in the order of
/// `Backdrop.numbers`: sigma, wide, lift, mix, black, slope, saturation, curve, floor, cap, bend, width, early, displayP3.
private struct Row: Sendable, CustomTestStringConvertible {
    enum Surface: Sendable {
        case regular(Double)
        case clear(Double)
        case material(_MaterialKind)
    }
    let surface: Surface
    let dark: Bool
    let numbers: [Double]
    var testDescription: String { "\(surface) \(dark ? "dark" : "light")" }
}

/// G8's blur radius 5, lighten or darken 0.9, blur opacity 0.4 and black points; G9's heights; the rest as measured on
/// the Mac (`Backdrop`).
private let rows: [Row] = [
    Row(surface: .regular(44), dark: false, numbers: [5, 18, 0.9, 0.4, 0.52, 0.42, 2.2, 0, 0, 1, 11, 11, 0, 1]),
    Row(surface: .regular(80), dark: false, numbers: [5, 18, 0.9, 0.4, 0.52, 0.42, 2.2, 0, 0, 1, 15, 20, 0, 1]),
    // (dark: white comes out at 0.706, 0.604 and 0.447, so the curve is 0.08 + 1.045 less that)
    Row(surface: .regular(44), dark: true, numbers: [5, 18, -0.9, 0.4, 0.08, 1.045, 1.1, 0.419, 0, 1, 11, 11, 0, 1]),
    Row(surface: .regular(80), dark: true, numbers: [5, 18, -0.9, 0.4, 0.08, 1.045, 1.1, 0.521, 0, 1, 15, 20, 0, 1]),
    Row(surface: .regular(140), dark: true, numbers: [5, 18, -0.9, 0.4, 0.08, 1.045, 1.1, 0.678, 0, 1, 15, 20, 0, 1]),
    Row(surface: .clear(80), dark: false, numbers: [12, 22, 0, 0.3, 0.28, 0.675, 1.33, 0, 0, 1, 26.667, 20, 0, 1]),
    Row(surface: .clear(30), dark: true, numbers: [12, 22, 0, 0.3, 0.0975, 0.7125, 1.33, 0, 0, 1, 10, 15, 0, 1]),
    Row(surface: .material(.ultraThin), dark: false, numbers: [60, 0, 0, 0, 0.348, 0.637, 1.7, 0, 0, 1, 0, 0, 1, 1]),
    Row(surface: .material(.thin), dark: false, numbers: [60, 0, 0, 0, 0.463, 0.521, 1.9, 0, 0, 0.961, 0, 0, 1, 1]),
    Row(surface: .material(.regular), dark: false, numbers: [60, 0, 0, 0, 0.583, 0.395, 2, 0, 0, 0.945, 0, 0, 1, 1]),
    Row(surface: .material(.thick), dark: false, numbers: [60, 0, 0, 0, 0.694, 0.281, 2.1, 0, 0, 0.929, 0, 0, 1, 1]),
    Row(
        surface: .material(.ultraThick), dark: false,
        numbers: [60, 0, 0, 0, 0.812, 0.156, 2.2, 0, 0, 0.914, 0, 0, 1, 1]),
    Row(
        surface: .material(.ultraThin), dark: true, numbers: [60, 0, 0, 0, 0.074, 0.578, 1.6, 0, 0.074, 1, 0, 0, -1, 1]),
    Row(surface: .material(.regular), dark: true, numbers: [60, 0, 0, 0, 0.107, 0.376, 2.1, 0, 0.107, 1, 0, 0, -1, 1]),
    Row(
        surface: .material(.ultraThick), dark: true,
        numbers: [60, 0, 0, 0, 0.139, 0.176, 2.4, 0, 0.139, 1, 0, 0, -1, 1]),
    Row(surface: .material(.bar), dark: false, numbers: [0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0]),
    Row(surface: .material(.popover), dark: false, numbers: [30, 0, 0, 0, 0.58, 0.4, 1, 0, 0, 0.945, 0, 0, 1, 1]),
    Row(surface: .material(.menu), dark: true, numbers: [30, 0, 0, 0, 0.121, 0.276, 1, 0, 0.121, 1, 0, 0, -1, 1]),
]

private struct Shown: View {
    let surface: Row.Surface

    var body: some View {
        switch surface {
        case .regular(let side): Text("On").frame(width: 200, height: side).glassEffect(.regular, in: .capsule)
        case .clear(let side): Text("On").frame(width: 200, height: side).glassEffect(.clear, in: .capsule)
        case .material(let kind): Text("On").frame(width: 200, height: 40).background(Material(kind))
        }
    }
}

private struct Blurred: View {
    var body: some View { Color.red.frame(width: 100, height: 40).blur(radius: 8) }
}

private final class Block: NSView {
    override func draw(_ dirtyRect: CGRect) {
        NSColor.black.setFill()
        bounds.fill()
    }
}

private struct Native: NSViewRepresentable {
    func makeNSView(context: NSViewRepresentableContext<Native>) -> Block { Block() }
    func updateNSView(_ view: Block, context: NSViewRepresentableContext<Native>) {}
}

private struct BlurredNative: View {
    var body: some View { Native().frame(width: 60, height: 40).blur(radius: 4) }
}

@MainActor @Suite struct GlassTests {
    @Test(arguments: rows) fileprivate func theDrawListCarriesTheRecipe(_ row: Row) throws {
        let driven = try Driven(Shown(surface: row.surface))
        let list = Drawn.read(driven.host.render(size: CGSize(width: 360, height: 320), isDark: row.dark).bytes)
        let at = try #require(list.firstIndex { if case .glass = $0 { true } else { false } })
        guard case .glass(_, let numbers) = list[at] else { return }
        try #require(numbers.count == row.numbers.count)
        for (index, (found, expected)) in zip(numbers, row.numbers).enumerated() {
            #expect(abs(Double(found) - expected) < 0.001, "number \(index): \(found), not \(expected)")
        }
        // (the view's own words are drawn over it)
        let words = list.firstIndex { if case .text(_, _, _, _, _, "On") = $0 { true } else { false } }
        #expect(try #require(words) > at)
    }

    /// The real popover and menu of macOS 27 over flat black, gray and white (tango tasks/mac/windows/glass/onscreen,
    /// panel-popover-* and panel-menu-*): what the recipe gives a gray backdrop, whatever the blurs.
    @Test(arguments: [
        (_MaterialKind.popover, false, [0.278, 0.616, 0.949]), (.popover, true, [0.098, 0.451, 0.804]),
        (.menu, false, [0.533, 0.796, 0.996]), (.menu, true, [0.125, 0.455, 0.478]),
    ]) func aPanelsFlatBackdropsComeOutWhereTheMacsDo(kind: _MaterialKind, dark: Bool, expected: [Double]) {
        let panel = Backdrop.panel(kind, dark: dark)
        #expect(panel.displayP3 == 1)
        for (gray, want) in zip([0.0, 0.5, 1.0], expected) {
            let made = panel.black + panel.slope * gray - panel.curve * gray * gray
            #expect(abs(min(max(made, 0), 1) - want) < 0.01, "\(kind) \(dark ? "dark" : "light") \(gray): \(made)")
        }
    }

    /// An open menu's panel is drawn with the recipe fitted to the real `NSMenu`, in both looks.
    @Test(arguments: [false, true]) func anOpenMenuIsDrawnWithThePanelRecipe(dark: Bool) throws {
        let driven = try Driven(Text("under"))
        driven.host.show(
            [MenuItem(title: "One", action: {}), MenuItem(title: "Two", action: {})], at: CGPoint(x: 20, y: 20),
            closed: {})
        let list = Drawn.read(driven.host.render(size: CGSize(width: 360, height: 320), isDark: dark).bytes)
        let at = try #require(list.firstIndex { if case .glass = $0 { true } else { false } })
        guard case .glass(_, let numbers) = list[at] else { return }
        let expected = Backdrop.panel(.menu, dark: dark).numbers
        try #require(numbers.count == expected.count)
        for (index, (found, want)) in zip(numbers, expected).enumerated() {
            #expect(abs(Double(found) - want) < 0.001, "number \(index): \(found), not \(want)")
        }
    }

    @Test func aBlurAroundAnAppKitViewAloneReachesIt() throws {
        let list = Drawn.read(try Driven(BlurredNative()).frame.bytes)
        let start = try #require(list.firstIndex { if case .pushBlur = $0 { true } else { false } })
        guard case .pushBlur(let area, _) = list[start] else { return }
        // (its 60 by 40 and as far as a blur of 4 carries)
        #expect(area.width >= 84 && area.height >= 64, "\(area)")
    }

    @Test func aBlurredViewIsDrawnAsOneGroupAsFarAsTheBlurReaches() throws {
        let list = Drawn.read(try Driven(Blurred()).frame.bytes)
        let start = try #require(list.firstIndex { if case .pushBlur = $0 { true } else { false } })
        let end = try #require(list.firstIndex(of: .popBlur))
        guard case .pushBlur(let area, let sigma) = list[start] else { return }
        // (the radius is the standard deviation)
        #expect(sigma == 8)
        let box = try #require(Array(list[start..<end]).fills.first?.0)
        #expect(area.contains(box.insetBy(dx: -24, dy: -24)))
    }
}
