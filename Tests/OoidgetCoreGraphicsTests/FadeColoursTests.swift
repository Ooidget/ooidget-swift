import Foundation
import Testing

@testable import OoidgetCoreGraphics

/// Each command of its own colours takes the fade in force once, and what comes after it none.
@Suite struct FadeColoursTests {
    private static let shape = ListPath.rounded(CGRect(x: 0, y: 0, width: 40, height: 20), 4)
    private static func colour(_ alpha: Double) -> _RGBA { _RGBA(1, 0, 0, alpha) }
    private static let commands: [@Sendable (inout Painter, Double) -> Void] = [
        { $0.fill(shape, colour($1)) },
        { $0.fill(shape, from: .zero, to: CGPoint(x: 40, y: 0), stops: [(0, colour($1)), (1, colour($1))]) },
        { $0.fill(shape, centre: .zero, radius: 20, stops: [(0, colour($1)), (1, colour($1))]) },
        { $0.stroke(shape, colour($1), width: 2) },
        { $0.shadow(shape, colour($1), sigma: 3, dx: 0, dy: 1) },
        { $0.text("a", x: 0, baseline: 10, size: 13, weight: 400, family: "Inter", italic: false, colour($1)) },
        { $0.image("a", in: CGRect(x: 0, y: 0, width: 40, height: 20), alpha: $1) },
    ]

    @Test(arguments: 0..<7) func aCommandTakesTheFadeInItsColours(_ index: Int) {
        let draw = Self.commands[index]
        var faded = Painter()
        faded.pushFade(0.5)
        draw(&faded, 1)
        faded.popFade()
        draw(&faded, 1)
        var plain = Painter()
        draw(&plain, 0.5)
        draw(&plain, 1)
        #expect(faded.bytes == plain.bytes)
    }
}
