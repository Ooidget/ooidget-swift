// swift-format-ignore-file: AlwaysUseLowerCamelCase

@_exported public import CoreGraphics
public import Foundation
// Core Text's lines of words, over the font the host draws with: a font is AppKit's (`CTFont` is `NSFont`), a line is
// its attributed string, and drawing one puts its words at the context's text position.
@_exported public import OoidgetAppKit
import OoidgetCoreGraphics

public typealias CTFont = NSFont

public let kCTFontAttributeName: CFString = "NSFont"
public let kCTForegroundColorAttributeName: CFString = "CTForegroundColor"
public let kCTForegroundColorFromContextAttributeName: CFString = "CTForegroundColorFromContext"

public enum CTLineTruncationType: UInt32, Sendable {
    case start = 0
    case end, middle
}

public final class CTLine: @unchecked Sendable {
    let text: NSAttributedString
    init(_ text: NSAttributedString) { self.text = text }

    @MainActor var font: NSFont {
        (text.length > 0 ? text.attributes(at: 0, effectiveRange: nil)[.font] as? NSFont : nil)
            ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
    }
}

public func CTLineCreateWithAttributedString(_ text: NSAttributedString) -> CTLine { CTLine(text) }

/// The width of the line, and (where asked) how far its words rise above the baseline, fall below it and are led.
@MainActor @discardableResult public func CTLineGetTypographicBounds(
    _ line: CTLine, _ ascent: UnsafeMutablePointer<CGFloat>?, _ descent: UnsafeMutablePointer<CGFloat>?,
    _ leading: UnsafeMutablePointer<CGFloat>?
) -> Double {
    let font = line.font
    ascent?.pointee = font.ascender
    descent?.pointee = -font.descender
    leading?.pointee = font.leading
    return Double(line.text.size().width)
}

/// The line cut short with a token where it is wider than a width.
@MainActor public func CTLineCreateTruncatedLine(
    _ line: CTLine, _ width: Double, _ truncationType: CTLineTruncationType, _ truncationToken: CTLine?
) -> CTLine? {
    guard Double(line.text.size().width) > width else { return line }
    let token = truncationToken?.text ?? NSAttributedString(string: "…")
    let room = width - Double(token.size().width)
    let characters = Array(line.text.string)
    var kept = characters.count
    func shown(_ count: Int) -> String {
        switch truncationType {
        case .end: return String(characters.prefix(count))
        case .start: return String(characters.suffix(count))
        case .middle:
            return String(characters.prefix(count / 2)) + "\u{0}" + String(characters.suffix(count - count / 2))
        }
    }
    while kept > 0 {
        let fit = NSAttributedString(
            string: shown(kept).replacingOccurrences(of: "\u{0}", with: ""), attributes: [.font: line.font])
        if Double(fit.size().width) <= room { break }
        kept -= 1
    }
    let body = NSMutableAttributedString(
        attributedString: line.text.attributedSubstring(
            from: NSRange(location: 0, length: min(kept, line.text.length))))
    switch truncationType {
    case .end: body.append(token)
    case .start: body.insert(token, at: 0)
    case .middle:
        body.insert(token, at: min(kept / 2, body.length))
    }
    return CTLine(body)
}

/// The words at the context's text position, in the colour of the line's attributes or of the context.
@MainActor public func CTLineDraw(_ line: CTLine, _ context: CGContext) {
    guard line.text.length > 0 else { return }
    let attributes = line.text.attributes(at: 0, effectiveRange: nil)
    let font = line.font
    let color: _RGBA
    if attributes[NSAttributedString.Key(kCTForegroundColorFromContextAttributeName)] as? Bool == true {
        color = context._fillColor
    } else if let given = attributes[NSAttributedString.Key(kCTForegroundColorAttributeName)] as? CGColor {
        color = given._rgba
    } else if let ink = attributes[.foregroundColor] as? NSColor {
        color = ink._resolve(.currentDrawing)
    } else {
        color = context._fillColor
    }
    context.drawText(
        line.text.string, at: context.textPosition, size: font._drawnSize(font.pointSize), weight: font._weight,
        family: font._family, italic: false, color)
}
