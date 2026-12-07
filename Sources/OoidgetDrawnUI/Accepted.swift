public import Foundation
import OoidgetAppKit

// Modifiers and small types the app's views use that change nothing drawn here (no animation, no hierarchy of materials),
// or that follow a few simple rules. Each says which.

extension UnitPoint {
    public static let center = UnitPoint(x: 0.5, y: 0.5)
    public static let zero = UnitPoint(x: 0, y: 0)
}

public enum Visibility: Sendable { case automatic, visible, hidden }

/// A transition is only named: a view that comes or goes appears or disappears at once.
public struct AnyTransition: Sendable {
    public static let opacity = AnyTransition()
    public static let identity = AnyTransition()
    public static let slide = AnyTransition()
    public static func move(edge: Edge) -> AnyTransition { AnyTransition() }
    public static func scale(scale: CGFloat = 0, anchor: UnitPoint = .center) -> AnyTransition { AnyTransition() }
    public static var scale: AnyTransition { AnyTransition() }
    public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { AnyTransition() }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition {
        AnyTransition()
    }
    public func combined(with other: AnyTransition) -> AnyTransition { self }
}

public enum SymbolRenderingMode: Sendable { case monochrome, hierarchical, palette, multicolor }

public struct ButtonBorderShape: Sendable {
    public static let automatic = ButtonBorderShape()
    public static let capsule = ButtonBorderShape()
    public static let circle = ButtonBorderShape()
    public static let roundedRectangle = ButtonBorderShape()
    public static func roundedRectangle(radius: CGFloat) -> ButtonBorderShape { ButtonBorderShape() }
}

/// What a symbol does as it shows: nothing is animated.
public struct SymbolEffect: Sendable {
    public static let variableColor = SymbolEffect()
    public static let pulse = SymbolEffect()
    public static let bounce = SymbolEffect()
    public static let scale = SymbolEffect()
    public static let appear = SymbolEffect()
    public static let disappear = SymbolEffect()
    public static let rotate = SymbolEffect()
    public static let wiggle = SymbolEffect()
    public static let breathe = SymbolEffect()
    public var clockwise: SymbolEffect { self }
    public var counterClockwise: SymbolEffect { self }
    public var iterative: SymbolEffect { self }
    public var cumulative: SymbolEffect { self }
    public var reversing: SymbolEffect { self }
    public var nonReversing: SymbolEffect { self }
    public var dimInactiveLayers: SymbolEffect { self }
    public var hideInactiveLayers: SymbolEffect { self }
}
public struct SymbolEffectOptions: Sendable {
    public static let `default` = SymbolEffectOptions()
    public static let nonRepeating = SymbolEffectOptions()
    public static func `repeat`(_ count: Int) -> SymbolEffectOptions { SymbolEffectOptions() }
    public static var repeating: SymbolEffectOptions { SymbolEffectOptions() }
    public func speed(_ speed: Double) -> SymbolEffectOptions { self }
}

public struct ScrollAnchorRole: Sendable {
    public static let initialOffset = ScrollAnchorRole()
    public static let sizeChanges = ScrollAnchorRole()
    public static let alignment = ScrollAnchorRole()
}

public protocol PickerStyle { var _inline: Bool { get } }
public struct SegmentedPickerStyle: PickerStyle { public var _inline: Bool { false } }
public struct InlinePickerStyle: PickerStyle { public var _inline: Bool { true } }
public struct MenuPickerStyle: PickerStyle { public var _inline: Bool { false } }
public struct RadioGroupPickerStyle: PickerStyle { public var _inline: Bool { true } }
extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { .init() }
}
extension PickerStyle where Self == InlinePickerStyle { public static var inline: InlinePickerStyle { .init() } }
extension PickerStyle where Self == MenuPickerStyle { public static var menu: MenuPickerStyle { .init() } }
extension PickerStyle where Self == RadioGroupPickerStyle {
    public static var radioGroup: RadioGroupPickerStyle { .init() }
}

public protocol MenuStyle {}
public struct ButtonMenuStyle: MenuStyle {}
public struct BorderlessButtonMenuStyle: MenuStyle {}
public struct DefaultMenuStyle: MenuStyle {}
extension MenuStyle where Self == ButtonMenuStyle { public static var button: ButtonMenuStyle { .init() } }
extension MenuStyle where Self == BorderlessButtonMenuStyle {
    public static var borderlessButton: BorderlessButtonMenuStyle { .init() }
}
extension MenuStyle where Self == DefaultMenuStyle { public static var automatic: DefaultMenuStyle { .init() } }

/// A key, as the keyboard sends it.
public struct KeyEquivalent: Hashable, Sendable, ExpressibleByExtendedGraphemeClusterLiteral {
    let code: Int
    /// A character's key, as the host numbers it (a mark's code is not its character's).
    public init(_ character: Character) {
        code = _MacKeys.host(typing: character) ?? 0
    }
    public init(extendedGraphemeClusterLiteral value: Character) { self.init(value) }
    init(code: Int) { self.code = code }
    public static let escape = KeyEquivalent(code: VirtualKey.escape)
    public static let `return` = KeyEquivalent(code: VirtualKey.enter)
    public static let tab = KeyEquivalent(code: VirtualKey.tab)
    public static let space = KeyEquivalent(code: VirtualKey.space)
    public static let delete = KeyEquivalent(code: VirtualKey.backspace)
    public static let deleteForward = KeyEquivalent(code: VirtualKey.delete)
    public static let upArrow = KeyEquivalent(code: VirtualKey.up)
    public static let downArrow = KeyEquivalent(code: VirtualKey.down)
    public static let leftArrow = KeyEquivalent(code: VirtualKey.left)
    public static let rightArrow = KeyEquivalent(code: VirtualKey.right)
    public static let home = KeyEquivalent(code: VirtualKey.home)
    public static let end = KeyEquivalent(code: VirtualKey.end)
}

public struct EventModifiers: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let shift = EventModifiers(rawValue: 1)
    public static let control = EventModifiers(rawValue: 2)
    public static let option = EventModifiers(rawValue: 4)
    public static let command = EventModifiers(rawValue: 8)
}

public struct KeyPress: Sendable {
    public enum Result: Sendable { case handled, ignored }
    public let key: KeyEquivalent
    public let modifiers: EventModifiers
    public var characters: String { "" }
}

extension View {
    /// A key for the view's menu item, with its modifiers; for its button only when it is Return or Escape alone.
    public func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some View {
        Modified(
            content: self,
            wrap: { node, _ in
                node.find(ItemNode.self)?.item.shortcut = MenuShortcut(key: key.code, modifiers: modifiers)
                // (a button's own: Return and Escape alone, or a key with Command or Option)
                let plain = modifiers.isEmpty && [VirtualKey.enter, VirtualKey.escape].contains(key.code)
                if plain || !modifiers.intersection([.command, .control, .option]).isEmpty {
                    node.find(ButtonNode.self)?.shortcut = KeyboardShortcut(key: key.code, modifiers: modifiers)
                }
                return node
            }, items: true)
    }

    /// Accepted: stacks give each child its own share.
    public func layoutPriority(_ value: Double) -> some View { environment(changing: { _ in }) }

    public func rotationEffect(_ angle: Angle) -> some View {
        around { node, rect, canvas in
            if angle.radians == 0 { return node.place(rect, &canvas) }
            let (c, s) = (cos(angle.radians), sin(angle.radians))
            let (x, y) = (Double(rect.midX), Double(rect.midY))
            canvas.painter.pushTransform((c, s, -s, c, x - c * x + s * y, y - s * x - c * y))
            node.place(rect, &canvas)
            canvas.painter.popTransform()
        }
    }

    /// The view takes the space it is offered and is placed with its middle at the point.
    public func position(x: CGFloat, y: CGFloat) -> some View {
        around { node, rect, canvas in
            let size = node.size(Proposal(width: nil, height: nil), canvas.measure)
            node.place(
                CGRect(
                    x: rect.minX + x - size.width / 2, y: rect.minY + y - size.height / 2, width: size.width,
                    height: size.height), &canvas)
        }
    }

    /// Accepted: a view that comes or goes appears or disappears at once.
    public func transition(_ transition: AnyTransition) -> some View { environment(changing: { _ in }) }
    public func symbolEffect(_ effect: SymbolEffect, options: SymbolEffectOptions = .default, isActive: Bool = true)
        -> some View
    { environment(changing: { _ in }) }
    public func symbolEffect<V: Equatable>(_ effect: SymbolEffect, options: SymbolEffectOptions = .default, value: V)
        -> some View
    { environment(changing: { _ in }) }
    /// Accepted: symbols are drawn in one colour.
    public func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> some View { environment(changing: { _ in }) }
    public func buttonBorderShape(_ shape: ButtonBorderShape) -> some View { environment(changing: { _ in }) }
    /// Accepted: scroll views start at their top.
    public func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View { environment(changing: { _ in }) }
    public func defaultScrollAnchor(_ anchor: UnitPoint?, for role: ScrollAnchorRole) -> some View {
        environment(changing: { _ in })
    }
    public func accessibilityValue<S: StringProtocol>(_ value: S) -> some View { environment(changing: { _ in }) }
    /// Accepted: a list or a field leaves on Escape by its own rules.
    public func onExitCommand(perform action: (@MainActor () -> Void)?) -> some View { environment(changing: { _ in }) }
    public func menuIndicator(_ visibility: Visibility) -> some View { environment(changing: { _ in }) }
    public func menuStyle<S: MenuStyle>(_ style: S) -> some View { environment(changing: { _ in }) }
    /// Accepted: a picker is drawn as the pop-up it is by default.
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View { environment(changing: { _ in }) }

    /// Keys a field in the view is given are offered to the action first, as the keys of a focused field are.
    public func onKeyPress(
        _ key: KeyEquivalent, action: @escaping @MainActor () -> KeyPress.Result
    ) -> some View {
        onKeyPress(keys: [key]) { _ in action() }
    }
    public func onKeyPress(
        keys: Set<KeyEquivalent>, action: @escaping @MainActor (KeyPress) -> KeyPress.Result
    ) -> some View {
        wrapped { node, _ in
            node.find(FieldNode.self)?.keyHandlers.append { code, shift, ctrl in
                guard keys.contains(KeyEquivalent(code: code)) else { return false }
                var modifiers: EventModifiers = []
                if shift { modifiers.insert(.shift) }
                if ctrl { modifiers.insert(.control) }
                return action(KeyPress(key: KeyEquivalent(code: code), modifiers: modifiers)) == .handled
            }
            return node
        }
    }
}

public struct EdgeInsets: Equatable, Sendable {
    public var top, leading, bottom, trailing: CGFloat
    public init() { (top, leading, bottom, trailing) = (0, 0, 0, 0) }
    public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {
        (self.top, self.leading, self.bottom, self.trailing) = (top, leading, bottom, trailing)
    }
}
