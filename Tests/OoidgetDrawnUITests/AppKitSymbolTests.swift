import Foundation
import OoidgetCoreGraphics
import Testing

@testable import OoidgetAppKit
@testable import OoidgetDrawnUI

@Suite @MainActor struct AppKitSymbolTests {
    /// What a symbol image draws into a rect, as the draw list's bytes.
    private func drawn(_ image: NSImage) -> [UInt8] {
        let context = CGContext()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        image.draw(in: CGRect(x: 0, y: 0, width: 24, height: 24))
        NSGraphicsContext.restoreGraphicsState()
        context.finish()
        return context.painter.bytes
    }

    /// A restore brings back the context that was current at the save, whatever was made current since.
    @Test func restoringTheGraphicsStateBringsTheSavedContextBack() {
        let outer = NSGraphicsContext(cgContext: CGContext(), flipped: false)
        NSGraphicsContext.current = outer
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: CGContext(), flipped: true)
        NSGraphicsContext.restoreGraphicsState()
        #expect(NSGraphicsContext.current === outer)
        NSGraphicsContext.current = nil
    }

    @Test func aSymbolWithAStandInIsAnImageThatDrawsIt() throws {
        Symbols.install()
        let plain = try #require(NSImage(systemSymbolName: "checkmark", accessibilityDescription: "Done"))
        #expect(plain.isTemplate && plain.size.width == plain.size.height && plain.size.width > 0)
        #expect(!drawn(plain).isEmpty)
        let sized = try #require(
            plain.withSymbolConfiguration(
                NSImage.SymbolConfiguration(pointSize: 40, weight: .regular)
                    .applying(NSImage.SymbolConfiguration(paletteColors: [.systemRed]))))
        #expect(sized.size == CGSize(width: 48, height: 48) && !sized.isTemplate)
        #expect(drawn(sized) != drawn(plain), "its colour is the palette's")
        #expect(NSImage(systemSymbolName: "no.such.symbol", accessibilityDescription: nil) == nil)
    }
}
