public import Foundation
import OoidgetAppKit

// Modifiers and small types the app's views use that change nothing drawn here (no hierarchy of materials),
// or that follow a few simple rules. Each says which.

extension UnitPoint {
    public static let center = UnitPoint(x: 0.5, y: 0.5)
    public static let zero = UnitPoint(x: 0, y: 0)
}

public enum Visibility: Equatable, Hashable, Sendable { case automatic, visible, hidden }

public struct SymbolRenderingMode: Sendable {
    let kind: Int
    init(_ kind: Int) { self.kind = kind }
    public static let monochrome = SymbolRenderingMode(0)
    public static let hierarchical = SymbolRenderingMode(1)
    public static let palette = SymbolRenderingMode(2)
    public static let multicolor = SymbolRenderingMode(3)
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

/// A key, as the keyboard sends it.
public struct KeyEquivalent: Hashable, Sendable, ExpressibleByExtendedGraphemeClusterLiteral {
    let code: Int
    public var character: Character
    /// A character's key, as the host numbers it (a mark's code is not its character's).
    public init(_ character: Character) {
        code = _MacKeys.host(typing: character) ?? 0
        self.character = character
    }
    public init(extendedGraphemeClusterLiteral value: Character) { self.init(value) }
    init(code: Int) {
        self.code = code
        character = "?"
    }
    public static let clear = KeyEquivalent(code: 0)
    public static func == (a: KeyEquivalent, b: KeyEquivalent) -> Bool { a.code == b.code }
    public func hash(into hasher: inout Hasher) { hasher.combine(code) }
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
    public static let pageUp = KeyEquivalent(code: VirtualKey.pageUp)
    public static let pageDown = KeyEquivalent(code: VirtualKey.pageDown)
    public static let end = KeyEquivalent(code: VirtualKey.end)
}

public struct EventModifiers: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let shift = EventModifiers(rawValue: 1)
    public static let control = EventModifiers(rawValue: 2)
    public static let option = EventModifiers(rawValue: 4)
    public static let command = EventModifiers(rawValue: 8)
    public static let capsLock = EventModifiers(rawValue: 16)
    public static let numericPad = EventModifiers(rawValue: 32)
    public static let function = EventModifiers(rawValue: 64)
    public static let all: EventModifiers = [
        .capsLock, .shift, .control, .option, .command, .numericPad, .function,
    ]
}

public struct KeyPress: Sendable {
    public enum Result: Sendable { case handled, ignored }
    public struct Phases: OptionSet, Sendable, CustomDebugStringConvertible {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let down = Phases(rawValue: 1 << 0)
        public static let `repeat` = Phases(rawValue: 1 << 1)
        public static let up = Phases(rawValue: 1 << 2)
        public static let all: Phases = [.down, .repeat, .up]
        public var debugDescription: String {
            var parts: [String] = []
            if contains(.down) { parts.append("down") }
            if contains(.repeat) { parts.append("repeat") }
            if contains(.up) { parts.append("up") }
            return "Phases(\(parts.joined(separator: "|")))"
        }
    }
    public let key: KeyEquivalent
    public let modifiers: EventModifiers
    /// What the key types, for `onKeyPress(characters:)`; "" for one asked for by its key.
    public var characters = ""
    /// Which part of the press: here always the key going down.
    public var phase = Phases.down
    public var debugDescription: String { "\(key) \(modifiers)" }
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

    public func layoutPriority(_ value: Double) -> some View { wrapped { node, _ in PriorityNode(node, value: value) } }

    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View {
        wrapped { node, context in
            let radians = context.mover("rotation").value(angle.radians)
            return AroundNode(node) { node, rect, canvas in
                if radians == 0 { return node.place(rect, &canvas) }
                let (c, s) = (cos(radians), sin(radians))
                let x = Double(rect.minX + rect.width * anchor.x)
                let y = Double(rect.minY + rect.height * anchor.y)
                canvas.transformed((c, s, -s, c, x - c * x + s * y, y - s * x - c * y)) { node.place(rect, &$0) }
            }
        }
    }

    /// The view takes the space it is offered and is placed with its middle at the point.
    public func position(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        wrapped { node, context in
            let at = context.mover("position").value([Double(x), Double(y)])
            return PositionNode(node, x: at[0], y: at[1])
        }
    }

    public func symbolEffect(_ effect: SymbolEffect, options: SymbolEffectOptions = .default, isActive: Bool = true)
        -> some View
    { environment(changing: { _ in }) }
    public func symbolEffect<V: Equatable>(_ effect: SymbolEffect, options: SymbolEffectOptions = .default, value: V)
        -> some View
    { environment(changing: { _ in }) }
    /// Accepted: symbols are drawn in one colour.
    public func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> some View { environment(changing: { _ in }) }
    public func accessibilityValue(_ value: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func accessibilityValue(_ value: LocalizedStringKey) -> ModifiedContent<
        Self, AccessibilityAttachmentModifier
    > {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    @_disfavoredOverload public func accessibilityValue(_ valueResource: LocalizedStringResource)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func accessibilityValue(_ value: Text, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    public func accessibilityValue(_ value: LocalizedStringKey, isEnabled: Bool)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier>
    {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    @_disfavoredOverload public func accessibilityValue(
        _ valueResource: LocalizedStringResource, isEnabled: Bool
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        ModifiedContent(content: self, modifier: AccessibilityAttachmentModifier())
    }
    /// Accepted: a list or a field leaves on Escape by its own rules.
    public func onExitCommand(perform action: (@MainActor () -> Void)?) -> some View { environment(changing: { _ in }) }

    /// Keys the view, or a part in it, is given while it has the focus are offered to the action first.
    public func onKeyPress(
        _ key: KeyEquivalent, action: @escaping @MainActor () -> KeyPress.Result
    ) -> some View {
        onKeyPress(keys: [key]) { _ in action() }
    }
    @ViewBuilder public func onKeyPress(
        _ key: KeyEquivalent, phases: KeyPress.Phases, action: @escaping @MainActor (KeyPress) -> KeyPress.Result
    ) -> some View {
        onKeyPress(keys: [key], phases: phases, action: action)
    }
    /// The characters of a set, as they are typed: those the action handles go no further. (Modifiers are not told; only
    /// the key going down is told.)
    @ViewBuilder public func onKeyPress(
        characters: CharacterSet, phases: KeyPress.Phases = [.down, .repeat],
        action: @escaping @MainActor (KeyPress) -> KeyPress.Result
    ) -> some View {
        if phases.contains(.down) {
            around { node, rect, canvas in
                let before = canvas.regionCount
                node.place(rect, &canvas)
                canvas.handleText(after: before) { text in
                    guard let first = text.first, text.unicodeScalars.allSatisfy(characters.contains) else {
                        return false
                    }
                    return action(KeyPress(key: KeyEquivalent(first), modifiers: [], characters: text)) == .handled
                }
            }
        } else {
            self
        }
    }
    @ViewBuilder public func onKeyPress(
        keys: Set<KeyEquivalent>, phases: KeyPress.Phases = [.down, .repeat],
        action: @escaping @MainActor (KeyPress) -> KeyPress.Result
    ) -> some View {
        if phases.contains(.down) {
            around { node, rect, canvas in
                let before = canvas.regionCount
                node.place(rect, &canvas)
                canvas.handleKeys(after: before) { code, shift, ctrl in
                    guard keys.contains(KeyEquivalent(code: code)) else { return false }
                    var modifiers: EventModifiers = []
                    if shift { modifiers.insert(.shift) }
                    if ctrl { modifiers.insert(.control) }
                    return action(KeyPress(key: KeyEquivalent(code: code), modifiers: modifiers)) == .handled
                }
            }
        } else {
            self
        }
    }
    /// Any key while the view has the focus. (Only the key going down is told.)
    @ViewBuilder public func onKeyPress(
        phases: KeyPress.Phases = [.down, .repeat], action: @escaping @MainActor (KeyPress) -> KeyPress.Result
    ) -> some View {
        if phases.contains(.down) {
            around { node, rect, canvas in
                let before = canvas.regionCount
                node.place(rect, &canvas)
                canvas.handleKeys(after: before) { code, shift, ctrl in
                    var modifiers: EventModifiers = []
                    if shift { modifiers.insert(.shift) }
                    if ctrl { modifiers.insert(.control) }
                    return action(KeyPress(key: KeyEquivalent(code: code), modifiers: modifiers)) == .handled
                }
            }
        } else {
            self
        }
    }
}

public struct EdgeInsets: Equatable, Sendable, Animatable {
    public typealias AnimatableData = AnimatablePair<CGFloat, AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>>
    public var top, leading, bottom, trailing: CGFloat
    public init() { (top, leading, bottom, trailing) = (0, 0, 0, 0) }
    public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {
        (self.top, self.leading, self.bottom, self.trailing) = (top, leading, bottom, trailing)
    }
    public init(_ insets: NSDirectionalEdgeInsets) {
        self.init(
            top: insets.top, leading: insets.leading, bottom: insets.bottom, trailing: insets.trailing)
    }
    public var animatableData: AnimatableData {
        get { AnimatablePair(top, AnimatablePair(leading, AnimatablePair(bottom, trailing))) }
        set {
            top = newValue.first
            leading = newValue.second.first
            bottom = newValue.second.second.first
            trailing = newValue.second.second.second
        }
    }
    public func inset(by cornerInsets: RectangleCornerInsets, edges: Edge.Set = .all) -> EdgeInsets {
        var copy = self
        if edges.contains(.top) { copy.top += max(cornerInsets.topLeading.width, cornerInsets.topTrailing.width) }
        if edges.contains(.bottom) {
            copy.bottom += max(cornerInsets.bottomLeading.width, cornerInsets.bottomTrailing.width)
        }
        if edges.contains(.leading) {
            copy.leading += max(cornerInsets.topLeading.width, cornerInsets.bottomLeading.width)
        }
        if edges.contains(.trailing) {
            copy.trailing += max(cornerInsets.topTrailing.width, cornerInsets.bottomTrailing.width)
        }
        return copy
    }
}
