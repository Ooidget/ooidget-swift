import DeveloperToolsSupport
import Foundation
import OoidgetCoreGraphics

extension CGFloat: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= CGFloat(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}
extension Float: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= Float(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}

/// Two animatable values together.
public struct AnimatablePair<First: VectorArithmetic, Second: VectorArithmetic>: AdditiveArithmetic, Equatable,
    VectorArithmetic
{
    public var first: First
    public var second: Second
    public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
    public static var zero: AnimatablePair<First, Second> {
        AnimatablePair(First.zero, Second.zero)
    }
    public static func + (a: AnimatablePair, b: AnimatablePair) -> AnimatablePair {
        AnimatablePair(a.first + b.first, a.second + b.second)
    }
    public static func - (a: AnimatablePair, b: AnimatablePair) -> AnimatablePair {
        AnimatablePair(a.first - b.first, a.second - b.second)
    }
    public mutating func scale(by rhs: Double) {
        first.scale(by: rhs)
        second.scale(by: rhs)
    }
    public var magnitudeSquared: Double { first.magnitudeSquared + second.magnitudeSquared }
}

extension Color {
    /// A colour as resolved to linear and component values.
    public struct Resolved: Animatable, Codable, Equatable, Hashable, ShapeStyle, Sendable {
        public typealias AnimatableData = AnimatablePair<
            Float, AnimatablePair<Float, AnimatablePair<Float, Float>>
        >
        public typealias Resolved = Never
        public var red: Float
        public var green: Float
        public var blue: Float
        public var opacity: Float
        public var linearRed: Float
        public var linearGreen: Float
        public var linearBlue: Float
        public var animatableData: AnimatableData {
            get {
                AnimatablePair(red, AnimatablePair(green, AnimatablePair(blue, opacity)))
            }
            set {
                red = newValue.first
                green = newValue.second.first
                blue = newValue.second.second.first
                opacity = newValue.second.second.second
            }
        }
        public init(
            colorSpace: Color.RGBColorSpace = .sRGB, red: Float, green: Float, blue: Float, opacity: Float = 1
        ) {
            self.red = red
            self.green = green
            self.blue = blue
            self.opacity = opacity
            if colorSpace == .sRGBLinear {
                (linearRed, linearGreen, linearBlue) = (red, green, blue)
            } else {
                func linear(_ c: Float) -> Float {
                    c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
                }
                (linearRed, linearGreen, linearBlue) = (linear(red), linear(green), linear(blue))
            }
        }
        public var cgColor: CGColor {
            CGColor(red: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: CGFloat(opacity))
        }
        public var description: String {
            "Color.Resolved(red: \(red), green: \(green), blue: \(blue), opacity: \(opacity))"
        }
        public var _color: Color {
            Color(red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(opacity))
        }
        public static func == (a: Color.Resolved, b: Color.Resolved) -> Bool {
            a.red == b.red && a.green == b.green && a.blue == b.blue && a.opacity == b.opacity
        }
        public func hash(into hasher: inout Hasher) {
            hasher.combine(red)
            hasher.combine(green)
            hasher.combine(blue)
            hasher.combine(opacity)
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(red, forKey: .red)
            try container.encode(green, forKey: .green)
            try container.encode(blue, forKey: .blue)
            try container.encode(opacity, forKey: .opacity)
        }
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                red: try container.decode(Float.self, forKey: .red),
                green: try container.decode(Float.self, forKey: .green),
                blue: try container.decode(Float.self, forKey: .blue),
                opacity: try container.decode(Float.self, forKey: .opacity))
        }
        enum CodingKeys: String, CodingKey { case red, green, blue, opacity }
    }

    /// A colour with extended brightness and headroom.
    public struct ResolvedHDR: Animatable, Codable, Equatable, Hashable, ShapeStyle, Sendable {
        public struct _Animatable: AdditiveArithmetic, Equatable, VectorArithmetic, Sendable {
            var r: Float = 0, g: Float = 0, b: Float = 0, a: Float = 1
            public init() {}
            public static var zero: _Animatable { _Animatable() }
            public static func + (a: _Animatable, b: _Animatable) -> _Animatable {
                _Animatable(r: a.r + b.r, g: a.g + b.g, b: a.b + b.b, a: a.a + b.a)
            }
            public static func - (a: _Animatable, b: _Animatable) -> _Animatable {
                _Animatable(r: a.r - b.r, g: a.g - b.g, b: a.b - b.b, a: a.a - b.a)
            }
            public mutating func scale(by rhs: Double) {
                r *= Float(rhs)
                g *= Float(rhs)
                b *= Float(rhs)
                a *= Float(rhs)
            }
            public var magnitudeSquared: Double { Double(r * r + g * g + b * b + a * a) }
            init(r: Float, g: Float, b: Float, a: Float) {
                self.r = r
                self.g = g
                self.b = b
                self.a = a
            }
        }
        public typealias AnimatableData = Color.ResolvedHDR._Animatable
        public typealias Resolved = Never
        public var red: Float
        public var green: Float
        public var blue: Float
        public var opacity: Float
        public var linearRed: Float
        public var linearGreen: Float
        public var linearBlue: Float
        public var headroom: Float?
        public var animatableData: AnimatableData {
            get { _Animatable(r: red, g: green, b: blue, a: opacity) }
            set {
                red = newValue.r
                green = newValue.g
                blue = newValue.b
                opacity = newValue.a
            }
        }
        public init(_ resolved: Color.Resolved, headroom: Float? = nil) {
            red = resolved.red
            green = resolved.green
            blue = resolved.blue
            opacity = resolved.opacity
            linearRed = resolved.linearRed
            linearGreen = resolved.linearGreen
            linearBlue = resolved.linearBlue
            self.headroom = headroom
        }
        public var description: String {
            "Color.ResolvedHDR(red: \(red), green: \(green), blue: \(blue), opacity: \(opacity))"
        }
        public var _color: Color {
            Color(red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(opacity))
        }
        public static func == (a: Color.ResolvedHDR, b: Color.ResolvedHDR) -> Bool {
            a.red == b.red && a.green == b.green && a.blue == b.blue && a.opacity == b.opacity
                && a.headroom == b.headroom
        }
        public func hash(into hasher: inout Hasher) {
            hasher.combine(red)
            hasher.combine(green)
            hasher.combine(blue)
            hasher.combine(opacity)
            hasher.combine(headroom)
        }
        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(red, forKey: .red)
            try container.encode(green, forKey: .green)
            try container.encode(blue, forKey: .blue)
            try container.encode(opacity, forKey: .opacity)
            try container.encodeIfPresent(headroom, forKey: .headroom)
        }
        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let red = try container.decode(Float.self, forKey: .red)
            let green = try container.decode(Float.self, forKey: .green)
            let blue = try container.decode(Float.self, forKey: .blue)
            let opacity = try container.decode(Float.self, forKey: .opacity)
            self.init(
                Color.Resolved(red: red, green: green, blue: blue, opacity: opacity),
                headroom: try container.decodeIfPresent(Float.self, forKey: .headroom))
        }
        enum CodingKeys: String, CodingKey { case red, green, blue, opacity, headroom }
    }
    public init(_ cgColor: CGColor) {
        self.init(cgColor: cgColor)
    }
    public init(_ resolved: Color.Resolved) {
        self.init(
            red: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue),
            opacity: Double(resolved.opacity))
    }
    public init(_ resolved: Color.ResolvedHDR) {
        self.init(
            red: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue),
            opacity: Double(resolved.opacity))
    }
    public init<T: Hashable & ShapeStyle>(_ color: T) where T.Resolved == Color.Resolved {
        self = color._color
    }
    public init<T: Hashable & ShapeStyle>(_ color: T) where T.Resolved == Color.ResolvedHDR {
        self = color._color
    }
    public init(_ resource: ColorResource) {
        self.init(resource.name, bundle: resource.bundle)
    }
}
