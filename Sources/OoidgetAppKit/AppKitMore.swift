// swift-format-ignore-file: AlwaysUseLowerCamelCase

public import Foundation
public import OoidgetCoreGraphics

// More of AppKit as the app writes it: colours by gray, images that draw themselves, function keys, a window's event loop.

extension NSColor {
    public convenience init(white: CGFloat, alpha: CGFloat) {
        self.init(srgbRed: white, green: white, blue: white, alpha: alpha)
    }
    public convenience init(calibratedWhite white: CGFloat, alpha: CGFloat) { self.init(white: white, alpha: alpha) }
}

extension NSView {
    public var effectiveAppearance: NSAppearance {
        appearance ?? window?.effectiveAppearance ?? NSApp.effectiveAppearance
    }
}

extension NSWindow {
    public enum OrderingMode: Int, Sendable {
        case below = -1
        case out = 0
        case above = 1
    }

    /// The next event of the types, waiting for none: the window's loop gives no events to take here, so there is none.
    public func nextEvent(
        matching mask: NSEvent.EventTypeMask, until expiration: Date? = nil, inMode mode: RunLoop.Mode = .default,
        dequeue: Bool = true
    ) -> NSEvent? { nil }
    public var mouseLocationOutsideOfEventStream: CGPoint { .zero }
    public func orderBack(_ sender: Any?) {}
}

extension NSEvent {
    public nonisolated static var modifierFlags: ModifierFlags { [] }
}

// (the private-use code points of the keys on a keyboard that make no text)
public let NSUpArrowFunctionKey = 0xF700
public let NSDownArrowFunctionKey = 0xF701
public let NSLeftArrowFunctionKey = 0xF702
public let NSRightArrowFunctionKey = 0xF703

public enum NSLineBreakMode: Int, Sendable {
    case byWordWrapping = 0
    case byCharWrapping, byClipping, byTruncatingHead, byTruncatingTail, byTruncatingMiddle
}

// MARK: Images that draw themselves, outlines, words

extension NSImage {
    public enum ResizingMode: Int, Sendable {
        case tile = 0
        case stretch
    }
}
extension NSImage.SymbolConfiguration {
    /// The configuration with another's added: what the other says wins, what it leaves unsaid stays.
    public func applying(_ other: NSImage.SymbolConfiguration) -> NSImage.SymbolConfiguration {
        let sized = other.pointSize > 0 ? other : self
        let made = NSImage.SymbolConfiguration(pointSize: sized.pointSize, weight: sized.weight)
        made._colors = other._colors.isEmpty ? _colors : other._colors
        return made
    }
}
extension NSImage {
    public func draw(
        in rect: CGRect, from fromRect: CGRect, operation: NSCompositingOperation, fraction: CGFloat,
        respectFlipped: Bool, hints: [NSImageRep.HintKey: Any]?
    ) {
        draw(in: rect, from: fromRect, operation: operation, fraction: fraction)
    }
}

extension NSBezierPath {
    /// The outline's box.
    public var bounds: CGRect { _outline.cgPath.boundingBoxOfPath }
}

extension NSString {
    @MainActor public func draw(at point: CGPoint, withAttributes attributes: [NSAttributedString.Key: Any]? = nil) {
        NSAttributedString(string: self as String, attributes: attributes).draw(at: point)
    }
    @MainActor public func draw(in rect: CGRect, withAttributes attributes: [NSAttributedString.Key: Any]? = nil) {
        NSAttributedString(string: self as String, attributes: attributes).draw(in: rect)
    }
}
extension String {
    @MainActor public func draw(at point: CGPoint, withAttributes attributes: [NSAttributedString.Key: Any]? = nil) {
        NSAttributedString(string: self, attributes: attributes).draw(at: point)
    }
}
extension NSAttributedString {
    /// Each line of the words at a point (the top left, in a flipped context; the bottom left otherwise), in the font and
    /// colour of its first run.
    @MainActor public func draw(at point: CGPoint) {
        guard let context = NSGraphicsContext.current?.cgContext, length > 0 else { return }
        let first = attributes(at: 0, effectiveRange: nil)
        let font = (first[.font] as? NSFont) ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let color = ((first[.foregroundColor] as? NSColor) ?? .labelColor)._resolve(.currentDrawing)
        let flipped = NSGraphicsContext.current?.isFlipped == true
        var y = point.y
        for line in string.components(separatedBy: "\n") {
            // (a baseline: the line's top plus its ascent where y goes down, its bottom plus its descent where it goes up)
            let baseline = flipped ? y + font.ascender : y - font.descender
            context.drawText(
                line, at: CGPoint(x: point.x, y: baseline), font: font, pointSize: font.pointSize, color)
            y += flipped ? font.defaultLineHeight : -font.defaultLineHeight
        }
    }

    /// The text in a box: wrapped or truncated as its paragraph style asks, aligned in the box, and clipped to it so
    /// that no line spills into a row or control below. Without a paragraph style it wraps words and truncates the last
    /// visible line when `options` asks.
    @MainActor public func draw(in rect: CGRect, options: NSString.DrawingOptions = []) {
        guard let current = NSGraphicsContext.current, length > 0, rect.width > 0, rect.height > 0 else { return }
        let context = current.cgContext
        let first = attributes(at: 0, effectiveRange: nil)
        let font = (first[.font] as? NSFont) ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let color = ((first[.foregroundColor] as? NSColor) ?? .labelColor)._resolve(.currentDrawing)
        let style = first[.paragraphStyle] as? NSParagraphStyle
        let alignment = style?.alignment ?? .natural
        let mode = style?.lineBreakMode ?? .byWordWrapping
        let lineHeight = max(1, font.defaultLineHeight)
        let text = string
        let attributes: [NSAttributedString.Key: Any] = [.font: font]

        func width(_ words: String) -> CGFloat {
            (words as NSString).size(withAttributes: attributes).width
        }
        func truncated(
            _ words: String, width limit: CGFloat, mode: NSParagraphStyle.LineBreakMode, force: Bool
        ) -> String {
            if limit <= 0 { return "" }
            if !force, width(words) <= limit { return words }
            if mode == .byClipping { return words }
            let token = "…"
            let tokenWidth = width(token)
            guard tokenWidth <= limit else { return "" }
            let characters = Array(words)
            var kept = characters.count
            func fitted(_ count: Int) -> String {
                switch mode {
                case .byTruncatingHead: return token + String(characters.suffix(count))
                case .byTruncatingMiddle:
                    let front = count / 2
                    return String(characters.prefix(front)) + token + String(characters.suffix(count - front))
                default: return String(characters.prefix(count)) + token
                }
            }
            while kept > 0, width(fitted(kept)) > limit { kept -= 1 }
            return fitted(kept)
        }
        func wrapped(_ paragraph: String, charWrapping: Bool) -> [String] {
            if paragraph.isEmpty { return [""] }
            if charWrapping {
                var lines: [String] = []
                var line = ""
                for character in paragraph {
                    let next = line + String(character)
                    if !line.isEmpty, width(next) > rect.width {
                        lines.append(line)
                        line = String(character)
                    } else {
                        line = next
                    }
                }
                if !line.isEmpty || lines.isEmpty { lines.append(line) }
                return lines
            }
            var lines: [String] = []
            var line = ""
            for word in paragraph.split(separator: " ", omittingEmptySubsequences: false).map(String.init) {
                if word.isEmpty {
                    if !line.isEmpty, width(line + " ") <= rect.width { line += " " }
                    continue
                }
                let candidate = line.isEmpty ? word : line + " " + word
                if width(candidate) <= rect.width {
                    line = candidate
                    continue
                }
                if !line.isEmpty {
                    lines.append(line)
                    line = ""
                }
                if width(word) <= rect.width {
                    line = word
                    continue
                }
                var part = ""
                for character in word {
                    let next = part + String(character)
                    if !part.isEmpty, width(next) > rect.width {
                        lines.append(part)
                        part = String(character)
                    } else {
                        part = next
                    }
                }
                line = part
            }
            lines.append(line)
            return lines
        }

        var lines: [String] = []
        let paragraphs = text.components(separatedBy: "\n")
        switch mode {
        case .byWordWrapping, .byCharWrapping:
            for paragraph in paragraphs { lines += wrapped(paragraph, charWrapping: mode == .byCharWrapping) }
        default:
            for paragraph in paragraphs {
                lines.append(truncated(paragraph, width: rect.width, mode: mode, force: false))
            }
        }
        let visible = max(0, Int(((rect.height + 0.5) / lineHeight).rounded(.down)))
        guard visible > 0 else { return }
        if lines.count > visible, options.contains(.truncatesLastVisibleLine),
            mode == .byWordWrapping || mode == .byCharWrapping
        {
            lines[visible - 1] = truncated(lines[visible - 1], width: rect.width, mode: .byTruncatingTail, force: true)
        }
        context.saveGState()
        context.clip(to: rect)
        defer { context.restoreGState() }
        let flipped = current.isFlipped
        var top = flipped ? rect.minY : rect.maxY
        for line in lines.prefix(visible) {
            let lineWidth = width(line)
            var x = rect.minX
            switch alignment {
            case .center: x += (rect.width - lineWidth) / 2
            case .right: x = rect.maxX - lineWidth
            default: break
            }
            let baseline = flipped ? top + font.ascender : top - font.ascender
            context.drawText(
                line, at: CGPoint(x: x, y: baseline), font: font, pointSize: font.pointSize, color)
            top += flipped ? lineHeight : -lineHeight
        }
    }
}

public struct NSEdgeInsets: Equatable, Sendable {
    public var top, left, bottom, right: CGFloat
    public init() { (top, left, bottom, right) = (0, 0, 0, 0) }
    public init(top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat) {
        (self.top, self.left, self.bottom, self.right) = (top, left, bottom, right)
    }
}
extension NSImage {
    /// The edges a stretched image keeps as they are (not applied: a picture here stretches whole).
    public var capInsets: NSEdgeInsets {
        get { NSEdgeInsets() }
        set {}
    }
}
extension NSImage.SymbolConfiguration {
    public convenience init(paletteColors: [NSColor]) {
        self.init(pointSize: 0, weight: .regular)
        _colors = paletteColors
    }
}
@MainActor extension NSGraphicsContext {
    /// A context that draws into a bitmap of the app's own.
    public convenience init?(bitmapImageRep: NSBitmapImageRep) {
        guard let context = bitmapImageRep._bitmapContext else { return nil }
        self.init(cgContext: context, flipped: false)
    }
}
extension NSString {
    public struct DrawingOptions: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let usesLineFragmentOrigin = DrawingOptions(rawValue: 1)
        public static let usesFontLeading = DrawingOptions(rawValue: 2)
        public static let truncatesLastVisibleLine = DrawingOptions(rawValue: 32)
    }
    @MainActor public func draw(
        with rect: CGRect, options: DrawingOptions = [], attributes: [NSAttributedString.Key: Any]? = nil
    ) {
        NSAttributedString(string: self as String, attributes: attributes).draw(in: rect, options: options)
    }
}
