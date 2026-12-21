import Foundation
import OoidgetCoreGraphics

/// A 4 by 5 matrix of colour components and offsets for a colour filter.
public struct ColorMatrix: Equatable, Sendable {
    public var r1: Float = 1, r2: Float = 0, r3: Float = 0, r4: Float = 0, r5: Float = 0
    public var g1: Float = 0, g2: Float = 1, g3: Float = 0, g4: Float = 0, g5: Float = 0
    public var b1: Float = 0, b2: Float = 0, b3: Float = 1, b4: Float = 0, b5: Float = 0
    public var a1: Float = 0, a2: Float = 0, a3: Float = 0, a4: Float = 1, a5: Float = 0
    public init() {}
}

/// A 3 by 3 projection matrix: the plane transformed into a canvas's space.
public struct ProjectionTransform: Equatable, Sendable {
    public var m11: CGFloat = 1, m12: CGFloat = 0, m13: CGFloat = 0
    public var m21: CGFloat = 0, m22: CGFloat = 1, m23: CGFloat = 0
    public var m31: CGFloat = 0, m32: CGFloat = 0, m33: CGFloat = 1
    public init() {}
    public init(_ transform: CGAffineTransform) {
        m11 = transform.a
        m12 = transform.b
        m21 = transform.c
        m22 = transform.d
        m31 = transform.tx
        m32 = transform.ty
    }
    public init(_ m: CATransform3D) {
        m11 = m.m11
        m12 = m.m12
        m13 = m.m14
        m21 = m.m21
        m22 = m.m22
        m23 = m.m24
        m31 = m.m41
        m32 = m.m42
        m33 = m.m44
    }
    public var isIdentity: Bool { self == ProjectionTransform() }
    public var isAffine: Bool { m13 == 0 && m23 == 0 && m33 == 1 }
    public func concatenating(_ other: ProjectionTransform) -> ProjectionTransform {
        func at(_ a: ProjectionTransform, _ r: Int, _ c: Int) -> CGFloat {
            switch (r, c) {
            case (0, 0): a.m11
            case (0, 1): a.m12
            case (0, 2): a.m13
            case (1, 0): a.m21
            case (1, 1): a.m22
            case (1, 2): a.m23
            case (2, 0): a.m31
            case (2, 1): a.m32
            default: a.m33
            }
        }
        func dot(_ r: Int, _ c: Int) -> CGFloat {
            at(self, r, 0) * at(other, 0, c) + at(self, r, 1) * at(other, 1, c) + at(self, r, 2) * at(other, 2, c)
        }
        var result = ProjectionTransform()
        result.m11 = dot(0, 0)
        result.m12 = dot(0, 1)
        result.m13 = dot(0, 2)
        result.m21 = dot(1, 0)
        result.m22 = dot(1, 1)
        result.m23 = dot(1, 2)
        result.m31 = dot(2, 0)
        result.m32 = dot(2, 1)
        result.m33 = dot(2, 2)
        return result
    }
    public mutating func invert() -> Bool {
        let a = m11
        let b = m12
        let c = m13
        let d = m21
        let e = m22
        let f = m23
        let g = m31
        let h = m32
        let i = m33
        let det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
        guard det != 0 else { return false }
        m11 = (e * i - f * h) / det
        m12 = (c * h - b * i) / det
        m13 = (b * f - c * e) / det
        m21 = (f * g - d * i) / det
        m22 = (a * i - c * g) / det
        m23 = (c * d - a * f) / det
        m31 = (d * h - e * g) / det
        m32 = (b * g - a * h) / det
        m33 = (a * e - b * d) / det
        return true
    }
    public func inverted() -> ProjectionTransform {
        var copy = self
        _ = copy.invert()
        return copy
    }
}

extension CGPoint {
    public func applying(_ m: ProjectionTransform) -> CGPoint {
        let x = self.x * m.m11 + self.y * m.m21 + m.m31
        let y = self.x * m.m12 + self.y * m.m22 + m.m32
        let w = self.x * m.m13 + self.y * m.m23 + m.m33
        if w != 0, w != 1 { return CGPoint(x: x / w, y: y / w) }
        return CGPoint(x: x, y: y)
    }
}

/// A library of Metal shaders an app provides.
@dynamicMemberLookup public struct ShaderLibrary: Equatable, Sendable {
    let name: String
    public init(data: Data) { name = String(decoding: data, as: UTF8.self).prefix(64).description }
    public init(url: URL) { name = url.lastPathComponent }
    public static var `default`: ShaderLibrary { ShaderLibrary(name: "default") }
    public static func bundle(_ bundle: Bundle) -> ShaderLibrary { ShaderLibrary(name: bundle.bundlePath) }
    init(name: String) { self.name = name }
    public static subscript(dynamicMember member: String) -> ShaderFunction {
        ShaderFunction(library: .default, name: member)
    }
    public subscript(dynamicMember member: String) -> ShaderFunction {
        ShaderFunction(library: self, name: member)
    }
}

/// A function in a shader library.
@dynamicCallable public struct ShaderFunction: Equatable, Sendable {
    public var library: ShaderLibrary
    public var name: String
    public init(library: ShaderLibrary, name: String) {
        self.library = library
        self.name = name
    }
    public func dynamicallyCall(withArguments arguments: [Shader.Argument]) -> Shader {
        Shader(function: self, arguments: arguments)
    }
}

/// A shader and the arguments it is given. Drawing with one is the host's; here it is kept as an argument to a filter.
public struct Shader: Equatable, ShapeStyle, Sendable {
    public typealias Resolved = Never
    /// One value given to a shader.
    public struct Argument: Equatable, Sendable {
        enum Storage: Equatable, Sendable {
            case empty
            case float(Float)
            case point(CGPoint)
            case size(CGSize)
            case vector(CGVector)
            case data(Data)
            case color(Color)
            case colors([Color])
            case floats([Float])
            case text(String)
        }
        var storage: Storage
        public static var boundingRect: Argument { Argument(storage: .empty) }
        public static func float<T: BinaryFloatingPoint>(_ value: T) -> Argument {
            Argument(storage: .float(Float(value)))
        }
        public static func float2<T: BinaryFloatingPoint>(_ x: T, _ y: T) -> Argument {
            Argument(storage: .point(CGPoint(x: Double(x), y: Double(y))))
        }
        public static func float2(_ point: CGPoint) -> Argument { Argument(storage: .point(point)) }
        public static func float2(_ size: CGSize) -> Argument { Argument(storage: .size(size)) }
        public static func float2(_ vector: CGVector) -> Argument { Argument(storage: .vector(vector)) }
        public static func float3<T: BinaryFloatingPoint>(_ x: T, _ y: T, _ z: T) -> Argument {
            Argument(storage: .floats([Float(x), Float(y), Float(z)]))
        }
        public static func float4<T: BinaryFloatingPoint>(_ x: T, _ y: T, _ z: T, _ w: T) -> Argument {
            Argument(storage: .floats([Float(x), Float(y), Float(z), Float(w)]))
        }
        public static func floatArray(_ values: [Float]) -> Argument { Argument(storage: .floats(values)) }
        public static func color(_ color: Color) -> Argument { Argument(storage: .color(color)) }
        public static func colorArray(_ colors: [Color]) -> Argument { Argument(storage: .colors(colors)) }
        public static func data(_ data: Data) -> Argument { Argument(storage: .data(data)) }
        public static func image(_ image: Image) -> Argument { Argument(storage: .text(image.symbol)) }
    }
    /// How a shader is compiled and used.
    public struct UsageType: Equatable, Hashable, Sendable {
        let kind: String
        public static var colorEffect: UsageType { .init(kind: "colorEffect") }
        public static var distortionEffect: UsageType { .init(kind: "distortionEffect") }
        public static var layerEffect: UsageType { .init(kind: "layerEffect") }
        public static var shapeStyle: UsageType { .init(kind: "shapeStyle") }
    }
    public var function: ShaderFunction
    public var arguments: [Argument]
    public var dithersColor = false
    public init(function: ShaderFunction, arguments: [Argument]) {
        self.function = function
        self.arguments = arguments
    }
    public func compile(as type: UsageType) throws {}
    public var _color: Color { .clear }
}
