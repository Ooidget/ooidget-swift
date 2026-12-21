import CoreText
import Foundation
import Testing

@testable import OoidgetAppKit
@testable import OoidgetCoreGraphics

@MainActor @Suite(.serialized) struct TextAndImageTests {
    @Test func aLineHasAWidthAndIsCutShortWithAnEllipsis() throws {
        let font = NSFont.systemFont(ofSize: 13)
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: "A long line of words", attributes: [.font: font]))
        var ascent: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, nil, nil)
        #expect(width > 50 && ascent > 8)
        let token = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: [.font: font]))
        let cut = try #require(CTLineCreateTruncatedLine(line, width / 2, .end, token))
        let cutWidth = CTLineGetTypographicBounds(cut, nil, nil, nil)
        #expect(cutWidth <= width / 2 + 0.5 && cutWidth > 5)
        #expect(CTLineCreateTruncatedLine(line, width * 2, .end, token) === line)
    }

    @Test func aLineIsDrawnAtTheTextPositionAndAnImageDrawsItselfWhereItIsPlaced() throws {
        let context = CGContext()
        let before = context.painter.bytes.count
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: "Hi", attributes: [.font: NSFont.systemFont(ofSize: 12)]))
        context.textPosition = CGPoint(x: 5, y: 20)
        CTLineDraw(line, context)
        #expect(context.painter.bytes.count > before)

        var seen: CGRect?
        let image = NSImage(size: CGSize(width: 10, height: 10), flipped: true) { rect in
            seen = rect
            NSColor.systemRed.setFill()
            NSGraphicsContext.current?.cgContext.fill(CGRect(x: 1, y: 1, width: 4, height: 4))
            return true
        }
        let outer = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        let drawnFrom = context.painter.bytes.count
        image.draw(in: CGRect(x: 0, y: 0, width: 20, height: 20))
        NSGraphicsContext.current = outer
        #expect(seen == CGRect(x: 0, y: 0, width: 10, height: 10) && context.painter.bytes.count > drawnFrom)
    }

    @Test func textInARectStaysOnItsRowsAndTruncates() {
        let font = NSFont.systemFont(ofSize: 11)
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        style.alignment = .right
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: NSColor.labelColor, .paragraphStyle: style,
        ]
        let context = CGContext()
        let outer = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        defer { NSGraphicsContext.current = outer }
        let lines = "title: text\nminutes: whole\ndifficulty: easy | medium | hard"
        let rect = CGRect(x: 10, y: 5, width: 44, height: font.defaultLineHeight)
        (lines as NSString).draw(
            with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attributes)
        let drawn = Drawn.read(context.painter.bytes)
        let words = drawn.compactMap { command -> String? in
            if case .text(_, _, _, _, _, let words) = command { return words }
            return nil
        }
        #expect(words.count == 1)
        #expect(words.first?.hasPrefix("title") == true)
        #expect(words.first?.hasSuffix("…") == true)
        #expect(words.first?.contains("minutes") != true)
        #expect(drawn.contains { if case .clip = $0 { return true } else { return false } })
    }

    @Test func anOutlineKnowsItsBoxAndStrokesDashed() {
        let path = NSBezierPath(rect: CGRect(x: 2, y: 3, width: 10, height: 4))
        #expect(path.bounds == CGRect(x: 2, y: 3, width: 10, height: 4))
        path.setLineDash([3, 2], count: 2, phase: 0)
        let context = CGContext()
        let outer = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        path.stroke()
        NSGraphicsContext.current = outer
        #expect(!context.painter.bytes.isEmpty)
    }
}
