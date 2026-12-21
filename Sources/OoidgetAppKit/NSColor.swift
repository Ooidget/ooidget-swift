public import Foundation

/// Light or dark.
public final class NSAppearance: Sendable {
    public struct Name: Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let aqua = Name(rawValue: "NSAppearanceNameAqua")
        public static let darkAqua = Name(rawValue: "NSAppearanceNameDarkAqua")
    }
    public let name: Name
    public init?(named name: Name) {
        guard name == .aqua || name == .darkAqua else { return nil }
        self.name = name
    }
    public func bestMatch(from names: [Name]) -> Name? { names.contains(name) ? name : nil }
    public var _isDark: Bool { name == .darkAqua }
    public static let _light = NSAppearance(named: .aqua)!
    public static let _dark = NSAppearance(named: .darkAqua)!
    /// The appearance colours resolve in while one is being drawn.
    @TaskLocal public static var _drawing: NSAppearance?
    public static var currentDrawing: NSAppearance { _drawing ?? _light }
}

public final class NSColorSpace: Sendable {
    public static let sRGB = NSColorSpace()
}

/// A colour that comes to components in an appearance.
public final class NSColor: Sendable, Hashable {
    private let identity: String
    private let resolver: @Sendable (NSAppearance) -> _RGBA

    private init(identity: String, _ resolver: @escaping @Sendable (NSAppearance) -> _RGBA) {
        self.identity = identity
        self.resolver = resolver
    }
    public convenience init(_rgba value: _RGBA) {
        self.init(identity: "rgba \(value.red) \(value.green) \(value.blue) \(value.alpha)") { _ in value }
    }
    public convenience init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(_rgba: _RGBA(Double(red), Double(green), Double(blue), Double(alpha)))
    }
    public struct Name: Sendable { public let rawValue: String }
    /// A dynamic colour: asked again in each appearance.
    public convenience init(name: Name?, dynamicProvider: @escaping (NSAppearance) -> NSColor) {
        // (AppKit's provider is not marked Sendable; colours here are resolved on the thread that draws)
        nonisolated(unsafe) let provider = dynamicProvider
        self.init(identity: "dynamic \(UUID().uuidString)") { provider($0)._resolve($0) }
    }

    public func _resolve(_ appearance: NSAppearance) -> _RGBA {
        NSAppearance.$_drawing.withValue(appearance) { resolver(appearance) }
    }

    public static func == (left: NSColor, right: NSColor) -> Bool { left.identity == right.identity }
    public func hash(into hasher: inout Hasher) { hasher.combine(identity) }

    public var redComponent: CGFloat { CGFloat(_resolve(.currentDrawing).red) }
    public var greenComponent: CGFloat { CGFloat(_resolve(.currentDrawing).green) }
    public var blueComponent: CGFloat { CGFloat(_resolve(.currentDrawing).blue) }
    public var alphaComponent: CGFloat { CGFloat(_resolve(.currentDrawing).alpha) }

    /// The colour as Core Graphics': its components as they are in the appearance being drawn, in sRGB.
    public var cgColor: CGColor {
        let c = _resolve(.currentDrawing)
        return CGColor(red: CGFloat(c.red), green: CGFloat(c.green), blue: CGFloat(c.blue), alpha: CGFloat(c.alpha))
    }

    /// A colour from Core Graphics': its sRGB (or gray) components, fixed.
    public convenience init?(cgColor: CGColor) {
        guard let parts = cgColor.components, parts.count == 2 || parts.count == 4 else { return nil }
        self.init(
            _rgba: parts.count == 2
                ? _RGBA(Double(parts[0]), Double(parts[0]), Double(parts[0]), Double(parts[1]))
                : _RGBA(Double(parts[0]), Double(parts[1]), Double(parts[2]), Double(parts[3])))
    }

    /// Fixed components, as they are in the appearance being drawn.
    public func usingColorSpace(_ space: NSColorSpace) -> NSColor? { NSColor(_rgba: _resolve(.currentDrawing)) }

    public func withAlphaComponent(_ alpha: CGFloat) -> NSColor {
        let base = self
        let value = Double(alpha)
        return NSColor(identity: "\(identity) alpha \(value)") {
            var rgba = base._resolve($0)
            rgba.alpha = value
            return rgba
        }
    }

    public func blended(withFraction fraction: CGFloat, of other: NSColor) -> NSColor? {
        let a = _resolve(.currentDrawing)
        let b = other._resolve(.currentDrawing)
        let f = min(max(Double(fraction), 0), 1)
        func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * f }
        return NSColor(
            _rgba: _RGBA(mix(a.red, b.red), mix(a.green, b.green), mix(a.blue, b.blue), mix(a.alpha, b.alpha)))
    }

    private static func system(_ name: String, _ light: (UInt32, Double), _ dark: (UInt32, Double)) -> NSColor {
        let l = _RGBA(hex: light.0, alpha: light.1)
        let d = _RGBA(hex: dark.0, alpha: dark.1)
        return NSColor(identity: "system \(name)") { $0._isDark ? d : l }
    }

    public static let white = NSColor(_rgba: _RGBA(1, 1, 1))
    public static let black = NSColor(_rgba: _RGBA(0, 0, 0))
    public static let clear = NSColor(_rgba: _RGBA(0, 0, 0, 0))

    // macOS 27's system colours, in sRGB, as a Mac gives them (default accent, normal contrast).
    public static let labelColor = system("label", (0x000000, 0.847), (0xffffff, 0.847))
    public static let secondaryLabelColor = system("secondaryLabel", (0x000000, 0.498), (0xffffff, 0.549))
    public static let tertiaryLabelColor = system("tertiaryLabel", (0x000000, 0.259), (0xffffff, 0.247))
    public static let quaternaryLabelColor = system("quaternaryLabel", (0x000000, 0.098), (0xffffff, 0.098))
    public static let separatorColor = system("separator", (0x000000, 0.1), (0xffffff, 0.12))
    public static let windowBackgroundColor = system("windowBackground", (0xffffff, 1), (0x1e1e1e, 1))
    public static let controlBackgroundColor = system("controlBackground", (0xffffff, 1), (0x1e1e1e, 1))
    public static let textBackgroundColor = system("textBackground", (0xffffff, 1), (0x1e1e1e, 1))
    public static let underPageBackgroundColor = system("underPage", (0xf6f6f6, 1), (0x282828, 1))
    // (these two are not in what was asked of the Mac: from memory)
    public static let tertiarySystemFill = system("tertiaryFill", (0x000000, 0.05), (0xffffff, 0.05))
    public static let quaternarySystemFill = system("quaternaryFill", (0x000000, 0.03), (0xffffff, 0.03))
    public static let controlAccentColor = system("accent", (0x007aff, 1), (0x007aff, 1))
    public static let systemRed = system("red", (0xff383c, 1), (0xff4245, 1))
    public static let systemOrange = system("orange", (0xff8d28, 1), (0xff9230, 1))
    public static let systemYellow = system("yellow", (0xffcc00, 1), (0xffd600, 1))
    public static let systemGreen = system("green", (0x34c759, 1), (0x30d158, 1))
    public static let systemMint = system("mint", (0x00c8b3, 1), (0x00dac3, 1))
    public static let systemTeal = system("teal", (0x00c3d0, 1), (0x00d2e0, 1))
    public static let systemCyan = system("cyan", (0x00c0e8, 1), (0x3cd3fe, 1))
    public static let systemBlue = system("blue", (0x0088ff, 1), (0x0091ff, 1))
    public static let systemIndigo = system("indigo", (0x6155f5, 1), (0x6d7cff, 1))
    public static let systemPurple = system("purple", (0xcb30e0, 1), (0xdb34f2, 1))
    public static let systemPink = system("pink", (0xff2d55, 1), (0xff375f, 1))
    public static let systemBrown = system("brown", (0xac7f5e, 1), (0xb78a66, 1))
    public static let systemGray = system("gray", (0x8e8e93, 1), (0x98989d, 1))
    public static let darkGray = NSColor(white: 0x55 / 255.0, alpha: 1)
    public static let lightGray = NSColor(white: 0xAA / 255.0, alpha: 1)
}
