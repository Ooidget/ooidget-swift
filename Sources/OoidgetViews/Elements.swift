import OoidgetKit

/// What a component's body and the component itself are made of: an object of Ooidget's, its members set one modifier at
/// a time.
public protocol Element {
    var members: [String: JSON] { get set }
}

extension Element {
    /// Any member, for those with no modifier of their own.
    public func property(_ name: String, _ value: JSON) -> Self {
        var copy = self
        copy.members[name] = value
        return copy
    }
}

/// A number, or an expression (the view `s`, the pointer `ui`) or module function giving one.
public struct Value: Equatable, Sendable, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral,
    ExpressibleByStringLiteral
{
    let json: JSON

    private init(_ json: JSON) { self.json = json }
    public init(integerLiteral value: Int) { self.init(.number(Double(value))) }
    public init(floatLiteral value: Double) { self.init(.number(value)) }
    public init(stringLiteral expression: String) { self.init(.string(expression)) }

    /// The function of this name that the component's module exports.
    public static func fn(_ name: String) -> Value { Value(["fn": .string(name)]) }
}

/// What a frame places: a layer, or a child.
public protocol Framed: Element {}

extension Framed {
    /// Drawn, or there, only while the expression is true.
    public func when(_ condition: String) -> Self { property("when", .string(condition)) }

    /// Its box by its distances from the component's edges (left, right, top, bottom) and its width and height.
    public func frame(
        l: Value? = nil, r: Value? = nil, t: Value? = nil, b: Value? = nil, w: Value? = nil, h: Value? = nil
    ) -> Self {
        let given = [("l", l), ("r", r), ("t", t), ("b", b), ("w", w), ("h", h)]
        let set = given.compactMap { name, value in value.map { (name, $0.json) } }
        return property("frame", .object(Dictionary(uniqueKeysWithValues: set)))
    }
}

/// Something a component draws.
public protocol Layer: Framed {}

extension Layer {
    /// A fixed box, in design units.
    public func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Self {
        property("box", [.number(x), .number(y), .number(width), .number(height)])
    }
    public func opacity(_ value: Double) -> Self { property("opacity", .number(value)) }
}

private func layerMembers(_ name: String?) -> [String: JSON] {
    name.map { ["name": .string($0)] } ?? [:]
}

/// An outline its effects paint.
public struct Shape: Layer {
    public enum Kind: String, Sendable { case rect, ellipse }
    public enum StrokePosition: String, Sendable { case inside, center, outside }

    public var members: [String: JSON]

    public init(_ kind: Kind = .rect, name: String? = nil) {
        members = layerMembers(name)
        members["shape"] = .string(kind.rawValue)
    }

    public func radius(_ value: Double) -> Shape { property("radius", .number(value)) }

    /// A colour, or a token's ("{page.ink}"), painted over the effects before.
    public func fill(_ color: String) -> Shape {
        effect(["type": "fill", "color": .string(color)])
    }
    public func stroke(_ color: String, width: Double, position: StrokePosition = .inside) -> Shape {
        effect([
            "type": "stroke", "color": .string(color), "width": .number(width),
            "position": .string(position.rawValue),
        ])
    }

    private func effect(_ effect: JSON) -> Shape {
        var effects: [JSON] = []
        if case .array(let before)? = members["effects"] { effects = before }
        return property("effects", .array(effects + [effect]))
    }
}

/// A line of text.
public struct Text: Layer {
    public enum Alignment: String, Sendable { case left, center, right }

    public var members: [String: JSON]

    /// The text an expression gives ("s.title").
    public init(_ expression: String, name: String? = nil) {
        members = layerMembers(name)
        members["text"] = .string(expression)
    }

    /// These words themselves.
    public init(verbatim text: String, name: String? = nil) {
        // (a JSON string is the same string written as an expression)
        self.init(JSON.string(text).text, name: name)
    }

    public func size(_ value: Double) -> Text { property("size", .number(value)) }
    public func color(_ color: String) -> Text { property("color", .string(color)) }
    public func align(_ alignment: Alignment) -> Text { property("align", .string(alignment.rawValue)) }
    public func weight(_ value: Int) -> Text { property("weight", .number(Double(value))) }
    /// A CSS font list.
    public func font(_ families: String) -> Text { property("font", .string(families)) }
}

/// Another component inside this one, taking input and keeping state of its own.
public struct Child: Framed {
    public var members: [String: JSON]
    /// The component it uses when it was given as a value: it goes into the bundle with the one using it.
    let component: Component?

    public init(_ component: Component) {
        self.component = component
        members = ["use": .string(component.name)]
    }

    /// A component the bundle has already, by its name.
    public init(named name: String) {
        component = nil
        members = ["use": .string(name)]
    }

    /// Values over its component's state.
    public func props(_ values: [String: JSON]) -> Child { property("props", .object(values)) }
    /// Its members that are the parent's: `[childs: parents]`, read and written.
    public func bind(_ members: [String: String]) -> Child { property("bind", .object(members.mapValues(JSON.string))) }
    /// Repeated for each element of the parent's array `array`, its members bound to the element's fields.
    public func each(_ array: String, bindItem fields: [String: String] = [:]) -> Child {
        let repeated = property("each", .string(array))
        return fields.isEmpty ? repeated : repeated.property("bindItem", .object(fields.mapValues(JSON.string)))
    }
    /// Its size along a row or column before growing.
    public func basis(_ value: Value) -> Child { property("basis", value.json) }
    /// Its share of a row's or column's free room.
    public func flex(_ share: Double) -> Child { property("flex", .number(share)) }
}
