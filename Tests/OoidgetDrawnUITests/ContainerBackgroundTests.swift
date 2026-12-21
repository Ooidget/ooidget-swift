import Foundation
import OoidgetAppKit
import OoidgetCoreGraphics
import Testing

@testable import OoidgetDrawnUI

extension Drawn.Paint {
    fileprivate var solidColour: UInt32? {
        if case .solid(let colour) = self { colour } else { nil }
    }
}

/// A scene's window background: the style given `containerBackground(_:for: .window)` fills the whole window behind its
/// views; a material is the opaque colour the Mac showed for it over the desktop, as a Wayland client cannot blur one
/// (`tango tasks/mac/windows/r9`).
@MainActor @Suite struct ContainerBackgroundTests {
    private static let whole = CGRect(x: 0, y: 0, width: 200, height: 100)

    private func fills(_ view: some View, dark: Bool) throws -> [(Drawn.Shape, Drawn.Paint)] {
        let host = ViewHost(try Driven<Text>.application(), view: AnyView(view), size: Self.whole.size, dark: dark)
        return Drawn.read(host.render().bytes).compactMap {
            if case .fill(let shape, let paint) = $0 { (shape, paint) } else { nil }
        }
    }

    private func windowColour(_ view: some View, dark: Bool) throws -> UInt32? {
        try fills(view, dark: dark).first { $0.0.box == Self.whole }?.1.solidColour
    }

    /// A colour given the window fills the whole window, not just the view's own frame.
    @Test func aWindowBackgroundFillsTheWindow() throws {
        let colour = Color(red: 0.8, green: 0.2, blue: 0.1)
        let swatch = Rectangle().fill(colour).frame(width: 10, height: 10)
        let expected = try #require(try fills(swatch, dark: false).first { $0.0.box.width == 10 }?.1.solidColour)
        #expect(expected == 0xCC33_1AFF)
        let view = Color.clear.frame(width: 10, height: 10).containerBackground(colour, for: .window)
        #expect(try windowColour(view, dark: false) == expected)
        #expect(try fills(view, dark: false).count == 1)
    }

    /// A material is the opaque colour the Mac showed: the thick material is (35,36,39) in dark, where the default
    /// window is (34,37,39); both are white in light.
    @Test func aMaterialWindowBackgroundIsWhatTheMacShowed() throws {
        let content = Color.clear.frame(width: 10, height: 10)
        let thick = content.containerBackground(Material.thick, for: .window)
        #expect(try windowColour(thick, dark: false) == 0xFFFF_FFFF)
        #expect(try windowColour(thick, dark: true) == 0x2324_27FF)
        #expect(try windowColour(content, dark: false) == 0xFFFF_FFFF)
        #expect(try windowColour(content, dark: true) == 0x2225_27FF)
    }
}
