public import Foundation

/// A picture of the app's, drawn where an image is: decoded pixels (`CGImage`), at a size in points. Pictures named for
/// the system (`NSImage(named:)`) are not found: there is no table of the Mac's artwork here. Symbols are drawn with
/// whatever stand-ins what shows the app has (`_Desktop.symbol`).
@MainActor open class NSImage: NSObject {
    public struct Name: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(stringLiteral value: String) { rawValue = value }
    }

    /// Which symbol in a family, at which size and in which colours.
    @MainActor public final class SymbolConfiguration: NSObject {
        public let pointSize: CGFloat
        public let weight: NSFont.Weight
        package var _colors: [NSColor] = []
        public init(pointSize: CGFloat, weight: NSFont.Weight) {
            self.pointSize = pointSize
            self.weight = weight
        }
        public override init() {
            pointSize = 0
            weight = .regular
        }
        public convenience init(pointSize: CGFloat, weight: NSFont.Weight, scale: Int) {
            self.init(pointSize: pointSize, weight: weight)
        }
    }

    open var size: CGSize
    open var isTemplate = false
    /// How a stretchable image fills a rect larger than it is.
    open var resizingMode = ResizingMode.stretch
    /// What an image made to draw itself does, run when it is drawn (`init(size:flipped:drawingHandler:)`).
    fileprivate var _handler: (@MainActor (CGRect) -> Bool)?
    fileprivate var _handlerFlipped = false
    open var accessibilityDescription: String?
    /// A symbol's drawing, in a rect of a space whose y goes down or up, and the colours asked for it.
    fileprivate var _symbol: (@MainActor (CGContext, CGRect, CGColor) -> Void)?
    fileprivate var _symbolColors: [NSColor] = []
    nonisolated(unsafe) open private(set) var _cgImage: CGImage?

    public nonisolated init(size: CGSize) {
        self.size = size
        super.init()
    }

    /// An image that draws itself each time it is drawn, in its own space (`flipped`: y down) of `size`.
    public convenience init(
        size: CGSize, flipped: Bool, drawingHandler: @escaping @MainActor (CGRect) -> Bool
    ) {
        self.init(size: size)
        _handler = drawingHandler
        _handlerFlipped = flipped
    }

    public nonisolated convenience init(cgImage: CGImage, size: CGSize) {
        self.init(size: size == .zero ? CGSize(width: cgImage.width, height: cgImage.height) : size)
        _cgImage = cgImage
    }

    /// A picture from a file's bytes (PNG, JPEG, GIF...), at its pixel size; nil where none is read.
    public nonisolated convenience init?(data: Data) {
        guard let image = CGImage(encoded: data) else { return nil }
        self.init(cgImage: image, size: .zero)
    }

    public convenience init?(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url) else { return nil }
        self.init(data: data)
    }

    public convenience init?(contentsOfFile path: String) { self.init(contentsOf: URL(fileURLWithPath: path)) }

    /// A picture on a pasteboard: a file's bytes under a picture type.
    public convenience init?(pasteboard: NSPasteboard) {
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            if let data = pasteboard.data(forType: type), let image = NSImage(data: data) {
                self.init(cgImage: image._cgImage!, size: image.size)
                return
            }
        }
        return nil
    }

    public static let imageTypes: [String] = [
        "public.png", "public.jpeg", "com.compuserve.gif", "public.tiff", "public.heic", "org.webmproject.webp",
        "com.microsoft.bmp", "public.image",
    ]

    /// The system's pictures are not here.
    public convenience init?(named name: NSImage.Name) { return nil }
    /// A symbol, drawn with its stand-in (a square the size of the text it goes with); nil for a name with none. It has
    /// no pixels: it shows where it is drawn (`draw(in:)`), not through `cgImage` or SwiftUI's `Image(nsImage:)`.
    public convenience init?(systemSymbolName name: String, accessibilityDescription description: String?) {
        guard let draw = _Desktop.symbol?(name) else { return nil }
        self.init(size: Self._symbolSize(13))
        _symbol = draw
        isTemplate = true
        accessibilityDescription = description
    }

    private static func _symbolSize(_ pointSize: CGFloat) -> CGSize {
        let side = (pointSize * 1.2).rounded(.up)
        return CGSize(width: side, height: side)
    }

    /// The pixels of a bitmap added to an image that has none (an image made with a size, then given what it shows);
    /// further representations of one that has pixels are not kept.
    open func addRepresentation(_ imageRep: NSImageRep) {
        if _cgImage == nil, let bitmap = imageRep as? NSBitmapImageRep { _cgImage = bitmap._image }
    }

    open func withSymbolConfiguration(_ configuration: SymbolConfiguration) -> NSImage? {
        guard let _symbol else { return self }
        let made = NSImage(
            size: configuration.pointSize > 0 ? Self._symbolSize(configuration.pointSize) : size)
        made._symbol = _symbol
        made._symbolColors = configuration._colors.isEmpty ? _symbolColors : configuration._colors
        made.isTemplate = configuration._colors.isEmpty && isTemplate
        made.accessibilityDescription = accessibilityDescription
        return made
    }

    /// The pixels, as a picture: the part of the image in `proposedDestRect` (a size in points; the pixels are what there is).
    nonisolated open func cgImage(
        forProposedRect proposedDestRect: UnsafeMutablePointer<CGRect>?, context: NSGraphicsContext?,
        hints: [NSImageRep.HintKey: Any]?
    ) -> CGImage? {
        _cgImage
    }

    /// Draws the picture in `rect`, over what is there (the draw list has no pictures yet: tasks/todo.md 3c-3).
    open func draw(in rect: CGRect) { draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1) }

    open func draw(in rect: CGRect, from fromRect: CGRect, operation: NSCompositingOperation, fraction: CGFloat) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        if let symbol = _symbol {
            // (a template takes the text's colour of the appearance it is drawn in)
            let color = (_symbolColors.first ?? .labelColor).cgColor
            context.saveGState()
            context.setAlpha(fraction)
            symbol(context, rect, color)
            context.restoreGState()
            return
        }
        if let handler = _handler {
            // (drawn into the rect: its own space is scaled to it, turned over where the image and the place differ)
            let outer = NSGraphicsContext.current
            context.saveGState()
            context.translateBy(x: rect.minX, y: rect.minY)
            context.scaleBy(
                x: size.width > 0 ? rect.width / size.width : 1, y: size.height > 0 ? rect.height / size.height : 1)
            NSGraphicsContext.current = NSGraphicsContext(
                cgContext: context, flipped: outer?.isFlipped ?? _handlerFlipped)
            _ = handler(CGRect(origin: .zero, size: size))
            NSGraphicsContext.current = outer
            context.restoreGState()
            return
        }
        guard let image = _cgImage else { return }
        context.draw(image, in: rect, alpha: fraction)
    }

    open var tiffRepresentation: Data? { _cgImage?._encoded(.png) }
    open func lockFocus() {}
    open func unlockFocus() {}
}

public enum NSCompositingOperation: UInt, Sendable {
    case clear = 0
    case copy, sourceOver, sourceIn, sourceOut, sourceAtop, destinationOver
}

open class NSImageRep: NSObject {
    public struct HintKey: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
}

/// A picture's pixels, and what they come to as a file.
open class NSBitmapImageRep: NSImageRep {
    public enum FileType: UInt, Sendable {
        case tiff = 0
        case bmp, gif, jpeg, png, jpeg2000
    }
    public enum ColorSpaceName: String, Sendable {
        case deviceRGB = "NSDeviceRGBColorSpace"
        case deviceWhite = "NSDeviceWhiteColorSpace"
        case calibratedRGB = "NSCalibratedRGBColorSpace"
        case calibratedWhite = "NSCalibratedWhiteColorSpace"
        case named = "NSNamedColorSpace"
    }
    public struct PropertyKey: Hashable, Sendable {
        public let rawValue: String
        public init(_ rawValue: String) { self.rawValue = rawValue }
        public static let compressionFactor = PropertyKey("NSImageCompressionFactor")
    }

    private var _storedImage: CGImage?
    var _bitmapContext: CGContext?
    private let _width: Int
    private let _height: Int

    open var _image: CGImage? {
        if let context = _bitmapContext, let made = context.makeImage() { return made }
        return _storedImage
    }

    open var size: CGSize

    public init(cgImage: CGImage) {
        _storedImage = cgImage
        _bitmapContext = nil
        _width = cgImage.width
        _height = cgImage.height
        size = CGSize(width: cgImage.width, height: cgImage.height)
        super.init()
    }

    public init?(
        bitmapDataPlanes: UnsafeMutablePointer<UnsafeMutablePointer<UInt8>?>?, pixelsWide: Int, pixelsHigh: Int,
        bitsPerSample: Int, samplesPerPixel: Int, hasAlpha: Bool, isPlanar: Bool, colorSpaceName: ColorSpaceName,
        bytesPerRow: Int, bitsPerPixel: Int
    ) {
        precondition(!isPlanar, "Planar bitmaps are not supported.")
        let space = CGColorSpaceCreateDeviceRGB()
        let alpha: UInt32 =
            hasAlpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
        guard
            let context = CGContext(
                data: nil, width: pixelsWide, height: pixelsHigh, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                space: space, bitmapInfo: alpha)
        else { return nil }
        _bitmapContext = context
        _storedImage = nil
        _width = pixelsWide
        _height = pixelsHigh
        size = CGSize(width: pixelsWide, height: pixelsHigh)
        super.init()
    }

    public convenience init?(data: Data) {
        guard let image = CGImage(encoded: data) else { return nil }
        self.init(cgImage: image)
    }

    open var cgImage: CGImage? { _image }
    open var pixelsWide: Int { _width }
    open var pixelsHigh: Int { _height }
    open var bitmapData: UnsafeMutablePointer<UInt8>? {
        _bitmapContext?.data?.assumingMemoryBound(to: UInt8.self)
    }

    /// The picture as a file: PNG, or JPEG (`compressionFactor` 0 to 1, 0.8 by default); nil for another kind.
    open func representation(using storageType: FileType, properties: [PropertyKey: Any]) -> Data? {
        guard let _image else { return nil }
        switch storageType {
        case .png: return _image._encoded(.png)
        case .jpeg:
            let given = properties[.compressionFactor]
            let factor =
                (given as? Double) ?? (given as? CGFloat).map(Double.init) ?? (given as? Float).map(Double.init)
                ?? (given as? NSNumber)?.doubleValue ?? 0.8
            return _image._encoded(.jpeg, quality: Int((min(max(factor, 0), 1) * 100).rounded()))
        default: return nil
        }
    }

    /// The colour of a pixel, from the top left (straight, in sRGB); nil outside the picture.
    open func colorAt(x: Int, y: Int) -> NSColor? {
        guard let pixel = _image?._straightPixel(x: x, y: y) else { return nil }
        return NSColor(
            srgbRed: CGFloat(pixel.0) / 255, green: CGFloat(pixel.1) / 255, blue: CGFloat(pixel.2) / 255,
            alpha: CGFloat(pixel.3) / 255)
    }
}

/// A fill from one colour to another along a line or an angle.
@MainActor open class NSGradient: NSObject {
    public let colors: [NSColor]
    public let locations: [CGFloat]

    public init?(colors: [NSColor], atLocations locations: UnsafePointer<CGFloat>?, colorSpace: NSColorSpace) {
        guard !colors.isEmpty else { return nil }
        self.colors = colors
        self.locations = (0..<colors.count).map { index in
            locations.map { $0[index] } ?? (colors.count == 1 ? 0 : CGFloat(index) / CGFloat(colors.count - 1))
        }
        super.init()
    }

    public convenience init?(starting start: NSColor, ending end: NSColor) {
        self.init(colors: [start, end], atLocations: nil, colorSpace: .sRGB)
    }

    public convenience init?(colors: [NSColor]) { self.init(colors: colors, atLocations: nil, colorSpace: .sRGB) }

    /// Fills the rect with the gradient at `angle` degrees from the x axis toward +y of the context's own space, flipped or
    /// not (in a flipped view, where y goes down, 90 degrees is toward the bottom), in the current context.
    open func draw(in rect: CGRect, angle: CGFloat) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let radians = angle * .pi / 180
        let (dx, dy) = (cos(radians), sin(radians))
        // (the line through the middle, as long as the rect is along it)
        let half = abs(dx) * rect.width / 2 + abs(dy) * rect.height / 2
        let (cx, cy) = (rect.midX, rect.midY)
        let places = locations
        let gradient = places.withUnsafeBufferPointer {
            CGGradient(colorsSpace: nil, colors: colors.map { $0.cgColor }, locations: $0.baseAddress)
        }
        guard let gradient else { return }
        context.saveGState()
        context.clip(to: rect)
        context.drawLinearGradient(
            gradient, start: CGPoint(x: cx - dx * half, y: cy - dy * half),
            end: CGPoint(x: cx + dx * half, y: cy + dy * half), options: [])
        context.restoreGState()
    }
}

/// The pointer's shape. The host sets one for the window (`_Desktop.setCursor`, when something shows windows).
@MainActor open class NSCursor: NSObject {
    public struct FrameResizePosition: Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let top = FrameResizePosition(rawValue: 1)
        public static let left = FrameResizePosition(rawValue: 2)
        public static let bottom = FrameResizePosition(rawValue: 3)
        public static let right = FrameResizePosition(rawValue: 4)
        public static let topLeft = FrameResizePosition(rawValue: 5)
        public static let topRight = FrameResizePosition(rawValue: 6)
        public static let bottomLeft = FrameResizePosition(rawValue: 7)
        public static let bottomRight = FrameResizePosition(rawValue: 8)
    }

    public struct FrameResizeDirections: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let inward = FrameResizeDirections(rawValue: 1)
        public static let outward = FrameResizeDirections(rawValue: 2)
        public static let all: FrameResizeDirections = [.inward, .outward]
    }

    /// A shape the host knows by name ("arrow", "pointingHand", "iBeam", "crosshair", "openHand", "closedHand",
    /// "resizeLeftRight", "resizeUpDown", "resizeNWSE", "resizeNESW", "notAllowed", "move"); or a picture of the app's.
    public let _name: String
    public let image: NSImage?
    public let hotSpot: CGPoint

    public init(image: NSImage, hotSpot: CGPoint) {
        _name = "custom"
        self.image = image
        self.hotSpot = hotSpot
        super.init()
    }

    private init(named name: String) {
        _name = name
        image = nil
        hotSpot = .zero
        super.init()
    }

    public static let arrow = NSCursor(named: "arrow")
    public static let iBeam = NSCursor(named: "iBeam")
    public static let crosshair = NSCursor(named: "crosshair")
    public static let pointingHand = NSCursor(named: "pointingHand")
    public static let openHand = NSCursor(named: "openHand")
    public static let closedHand = NSCursor(named: "closedHand")
    public static let resizeLeftRight = NSCursor(named: "resizeLeftRight")
    public static let resizeUpDown = NSCursor(named: "resizeUpDown")
    public static let operationNotAllowed = NSCursor(named: "notAllowed")
    public static let current = arrow

    public class func frameResize(position: FrameResizePosition, directions: FrameResizeDirections) -> NSCursor {
        switch position {
        case .top, .bottom: return resizeUpDown
        case .left, .right: return resizeLeftRight
        case .topLeft, .bottomRight: return NSCursor(named: "resizeNWSE")
        default: return NSCursor(named: "resizeNESW")
        }
    }

    private static var stack: [NSCursor] = []

    /// The pointer is this shape from now on, until another is set.
    open func set() { _Desktop.setCursor?(self) }

    open func push() {
        Self.stack.append(self)
        set()
    }

    open class func pop() {
        _ = Self.stack.popLast()
        (Self.stack.last ?? arrow).set()
    }
}

/// A sound by name or file. None is played: a beep is the desktop's, when something gives it (`_Desktop.beep`).
@MainActor open class NSSound: NSObject {
    open var volume: Float = 1
    open var currentTime: TimeInterval = 0
    open var loops = false
    open private(set) var isPlaying = false

    public override init() { super.init() }

    /// The system's sounds are not here.
    public convenience init?(named name: String) { return nil }

    public convenience init?(contentsOfFile path: String, byReference: Bool) {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        self.init()
        _path = path
    }

    open var _path: String?

    @discardableResult open func play() -> Bool {
        guard let _path else { return false }
        isPlaying = _Desktop.playSound?(_path) ?? false
        return isPlaying
    }

    @discardableResult open func stop() -> Bool {
        isPlaying = false
        return true
    }

    open class func beep() { _Desktop.beep?() }
}

/// A tap on a trackpad. There is none.
@MainActor public protocol NSHapticFeedbackPerformer: AnyObject {
    func perform(
        _ pattern: NSHapticFeedbackManager.FeedbackPattern, performanceTime: NSHapticFeedbackManager.PerformanceTime)
}

@MainActor public final class NSHapticFeedbackManager: NSObject, NSHapticFeedbackPerformer {
    public enum FeedbackPattern: Int, Sendable {
        case generic = 0
        case alignment = 1
        case levelChange = 2
    }
    public enum PerformanceTime: UInt, Sendable {
        case `default` = 0
        case now = 1
        case drawCompleted = 2
    }

    public static let defaultPerformer: any NSHapticFeedbackPerformer = NSHapticFeedbackManager()

    public func perform(_ pattern: FeedbackPattern, performanceTime: PerformanceTime) {}
}
