import OoidgetKit

/// A component of Ooidget's said in Swift: its widget's layers and children (the body), and its module's code. The
/// compiler checks the properties' names; expressions and code are JavaScript in strings, checked when they run.
public struct Component: Element {
    public let name: String
    private let about: String
    private let module: String?
    /// The widget object's members but its layers and children.
    public var members: [String: JSON]
    private let body: [BodyElement]

    public init(
        _ name: String, about: String, size: (width: Double, height: Double),
        minSize: (width: Double, height: Double)? = nil, state: [String: JSON] = [:], module: String? = nil,
        @ComponentBody body: () -> [BodyElement]
    ) {
        self.name = name
        self.about = about
        self.module = module
        members = ["size": [.number(size.width), .number(size.height)]]
        if let minSize { members["minSize"] = [.number(minSize.width), .number(minSize.height)] }
        if !state.isEmpty { members["state"] = .object(state) }
        self.body = body()
    }

    /// Its WAI-ARIA role.
    public func role(_ role: String) -> Component { property("role", .string(role)) }
    /// Its accessible name, an expression.
    public func label(_ expression: String) -> Component { property("label", .string(expression)) }
    /// It takes the keyboard's focus.
    public func focusable() -> Component { property("focusable", true) }
    /// The pointer's cursor over it, an expression giving a CSS cursor keyword ("'pointer'").
    public func cursor(_ expression: String) -> Component { property("cursor", .string(expression)) }

    /// The component as a bundle holds it.
    public var json: JSON {
        var widget = members
        let layers = body.compactMap { if case .layer(let layer) = $0 { JSON.object(layer.members) } else { nil } }
        let children = body.compactMap { if case .child(let child) = $0 { JSON.object(child.members) } else { nil } }
        if !layers.isEmpty { widget["layers"] = .array(layers) }
        if !children.isEmpty { widget["children"] = .array(children) }
        var component: [String: JSON] = ["about": .string(about), "widget": .object(widget)]
        if let module { component["module"] = .string(module) }
        return .object(component)
    }

    /// `bundle` with `components`, and those their children were given as values, in place of any of their names.
    /// Throws when two different ones have a name, or a child names one the bundle then lacks.
    public static func bundle(_ components: [Component], into bundle: JSON) throws -> JSON {
        var members: [String: JSON] = ["spec": "0.1"]
        if case .object(let had) = bundle { members.merge(had) { $1 } }
        var all: [String: JSON] = [:]
        if case .object(let had)? = members["components"] { all = had }
        var added: [String: JSON] = [:]
        var used: [(by: String, name: String)] = []
        var waiting = components
        while let component = waiting.popLast() {
            let json = component.json
            guard (added[component.name] ?? json) == json else {
                throw OoidgetError(description: "two components are named \(component.name)")
            }
            added[component.name] = json
            // (every one's children, a repeated name's too: those that read the same may hold different ones)
            for case .child(let child) in component.body {
                if let own = child.component { waiting.append(own) }
                if let name = child.members["use"]?.string { used.append((component.name, name)) }
            }
        }
        all.merge(added) { $1 }
        if let missing = used.first(where: { all[$0.name] == nil }) {
            throw OoidgetError(description: "\(missing.by) uses \(missing.name), which is not in the bundle")
        }
        members["components"] = .object(all)
        return .object(members)
    }
}

extension UIResources {
    /// The app's bundle with components said in Swift (`Component.bundle`), as a window takes it.
    public func bundle(adding components: [Component]) throws -> String {
        try Component.bundle(components, into: document).text
    }
}

/// One of a component's body.
public enum BodyElement {
    case layer(any Layer)
    case child(Child)
}

/// A component's body: layers and children, drawn in the order written (the layers first, then the children).
@resultBuilder public enum ComponentBody {
    public static func buildExpression(_ layer: some Layer) -> [BodyElement] { [.layer(layer)] }
    public static func buildExpression(_ child: Child) -> [BodyElement] { [.child(child)] }
    public static func buildBlock(_ parts: [BodyElement]...) -> [BodyElement] { parts.flatMap { $0 } }
    public static func buildOptional(_ part: [BodyElement]?) -> [BodyElement] { part ?? [] }
    public static func buildEither(first part: [BodyElement]) -> [BodyElement] { part }
    public static func buildEither(second part: [BodyElement]) -> [BodyElement] { part }
    public static func buildArray(_ parts: [[BodyElement]]) -> [BodyElement] { parts.flatMap { $0 } }
}
