public import Foundation

public typealias NSPoint = CGPoint
public typealias NSSize = CGSize

public struct NSUnderlineStyle: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int = 0) { self.rawValue = rawValue }
    public static let single = NSUnderlineStyle(rawValue: 0x01)
    public static let thick = NSUnderlineStyle(rawValue: 0x02)
    public static let double = NSUnderlineStyle(rawValue: 0x09)
    public static let patternDot = NSUnderlineStyle(rawValue: 0x100)
    public static let patternDash = NSUnderlineStyle(rawValue: 0x200)
    public static let patternDashDot = NSUnderlineStyle(rawValue: 0x300)
    public static let patternDashDotDot = NSUnderlineStyle(rawValue: 0x400)
    public static let byWord = NSUnderlineStyle(rawValue: 0x8000)
}

public struct NSDragOperation: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt = 0) { self.rawValue = rawValue }
    public static let none = NSDragOperation(rawValue: 0)
    public static let copy = NSDragOperation(rawValue: 1 << 0)
    public static let link = NSDragOperation(rawValue: 1 << 1)
    public static let move = NSDragOperation(rawValue: 1 << 4)
    public static let delete = NSDragOperation(rawValue: 1 << 5)
    public static let every = NSDragOperation(rawValue: UInt.max)
}
public enum NSDraggingContext: Sendable { case withinApplication, outsideApplication }
@MainActor open class NSDraggingSession {}
@MainActor public protocol NSDraggingInfo {
    var draggingPasteboard: NSPasteboard { get }
    var draggingLocation: NSPoint { get }
}
extension NSDraggingInfo {
    public var draggingPasteboard: NSPasteboard { .general }
    public var draggingLocation: NSPoint { .zero }
}

public struct NSAlignmentOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let alignAllEdgesNearest = NSAlignmentOptions(rawValue: 1 << 0)
}

@MainActor open class NSTouchBar {}
public struct NSKeyValueChangeKey: RawRepresentable, Hashable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
}
@MainActor open class NSValidatedUserInterfaceItem: NSObject {
    open var action: Selector? { nil }
    open var tag: Int { 0 }
    public override init() { super.init() }
}
public enum NSUserInterfaceLayoutDirection: Sendable { case leftToRight, rightToLeft }
extension NSView {
    public enum LayerContentsRedrawPolicy: Sendable {
        case never, onSetNeedsDisplay, duringViewResize, beforeViewResize, crossfade
    }
}

@MainActor open class NSSharingServicePicker: NSObject {
    public init(items: [Any]) { super.init() }
    public func show(relativeTo rect: NSRect, of view: NSView, preferredEdge edge: NSRectEdge) {}
}

@MainActor open class NSItemProvider: NSObject {
    public override init() { super.init() }
    public func loadFileRepresentation(
        forTypeIdentifier typeIdentifier: String,
        completionHandler: @escaping @Sendable (URL?, (any Error)?) -> Void
    ) {
        completionHandler(nil, nil)
    }
    public func loadDataRepresentation(
        forTypeIdentifier typeIdentifier: String,
        completionHandler: @escaping @Sendable (Data?, (any Error)?) -> Void
    ) {
        completionHandler(nil, nil)
    }
}

public final class NSHelpManager {
    public struct AnchorName: Hashable, Sendable {
        public var rawValue: String
        public init(_ rawValue: String) { self.rawValue = rawValue }
    }
    public struct BookName: Hashable, Sendable {
        public var rawValue: String
        public init(_ rawValue: String) { self.rawValue = rawValue }
    }
}

public struct NSDirectionalEdgeInsets: Equatable, Hashable, Sendable {
    public var top: CGFloat
    public var leading: CGFloat
    public var bottom: CGFloat
    public var trailing: CGFloat
    public init(top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0) {
        self.top = top
        self.leading = leading
        self.bottom = bottom
        self.trailing = trailing
    }
}

open class NSUserActivity {
    public var userInfo: [AnyHashable: Any]?
    public init() {}
}

@MainActor open class NSAnimationContext {
    public init() {}
}

public enum NSAccessibility {
    public struct Role: RawRepresentable, Equatable, Hashable, Sendable {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
    public struct Subrole: RawRepresentable, Equatable, Hashable, Sendable {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
}

public protocol NSAccessibilityElementProtocol: AnyObject {}
public protocol NSAccessibilityProtocol: AnyObject {}
public protocol NSAnimatablePropertyContainer: AnyObject {}
public protocol NSAppearanceCustomization: AnyObject {}
public protocol NSDraggingDestination: AnyObject {}
public protocol NSDraggingSource: AnyObject {}
public protocol NSEditor: AnyObject {}
public protocol NSExtensionRequestHandling: AnyObject {}
public protocol NSSeguePerforming: AnyObject {}
public protocol NSStandardKeyBindingResponding: AnyObject {}
public protocol NSTouchBarProvider: AnyObject {}
public protocol NSUserActivityRestoring: AnyObject {}
public protocol NSUserInterfaceItemIdentification: AnyObject {}
public protocol NSUserInterfaceValidations: AnyObject {}
