import Foundation
import OoidgetAppKit

public struct DismissAction {
    let action: @MainActor () -> Void
    @MainActor public func callAsFunction() { action() }
}

public struct OpenWindowAction {
    let action: @MainActor (String) -> Void
    @MainActor public func callAsFunction(id: String) { action(id) }
}

public struct OpenURLAction {
    public struct Result: Sendable {
        let kind: Int
        public static let handled = Result(kind: 0)
        public static let discarded = Result(kind: 1)
        public static let systemAction = Result(kind: 2)
    }
    let handler: @MainActor (URL) -> Result
    public init(handler: @escaping @MainActor (URL) -> Result) { self.handler = handler }
    @MainActor public func callAsFunction(_ url: URL) {
        if handler(url).kind == Result.systemAction.kind { _ = _Desktop.open(url) }
    }
}

public enum ColorScheme: Sendable { case light, dark }

/// What views hand down to the views inside them.
public struct EnvironmentValues {
    public internal(set) var dismiss = DismissAction(action: {})
    public internal(set) var openWindow = OpenWindowAction { id in
        _Desktop._report("openWindow(id: \(id)): no scene of that name can be opened yet")
    }
    public internal(set) var openSettings = OpenSettingsAction {
        _Desktop._report("openSettings(): the app has no Settings scene open")
    }
    public internal(set) var dismissWindow = DismissWindowAction { _ in }
    public internal(set) var appearsActive = true
    /// (as on a Mac, that of a view in no scene; a scene says otherwise, and none here is told that it is not in use)
    public var scenePhase = ScenePhase.background
    public var undoManager: UndoManager?
    public var openURL = OpenURLAction { _ in .systemAction }
    public internal(set) var colorScheme = ColorScheme.light
    public internal(set) var accessibilityReduceMotion = false
    public internal(set) var accessibilityReduceTransparency = false
    public var isEnabled = true
    /// Whether the button round the view has the keyboard's focus (`keyboardNavigation`).
    public internal(set) var isFocused = false
    var keyboardNavigation = false
    public var font: Font? { didSet { fontIsOfControlSize = false } }
    /// The font is the one `controlSize` sets words in, not one that was asked for.
    var fontIsOfControlSize = false
    public var lineLimit: Int?
    public var lineSpacing: CGFloat = 0
    var tracking: CGFloat?
    var kerning: CGFloat?
    var slanted = false
    /// What a view says of every font under it.
    var weight: Int?
    var isBold = false
    var tabular = false
    var underline: Text.Line?
    var strikethrough: Text.Line?
    var baselineOffset: CGFloat = 0
    public internal(set) var textCase: Text.Case?
    public var minimumScaleFactor: CGFloat = 1
    public var truncationMode = Text.TruncationMode.tail
    public var controlSize = ControlSize.regular
    public var fontResolutionContext = Font.Context()
    var textAlignment = TextAlignment.leading
    var foreground: AnyShapeStyle?
    /// Set where `.animation(_:value:)` or `.transaction` say how what is under changes.
    var transaction: Transaction?
    var tint: Color?
    var buttonStyle: any PrimitiveButtonStyle = DefaultButtonStyle()
    var customButtonStyle: (any ButtonStyle)?
    var buttonBorderShape = ButtonBorderShape.automatic
    var customLabelStyle: (any LabelStyle)?
    var toggleStyle = ToggleKind.automatic
    var roundedFields = false
    var plainFields = false
    var iconOnlyLabels = false
    /// Nil for the default ones.
    var progressViewStyle: (any ProgressViewStyle)?
    var gaugeStyle: (any GaugeStyle)?
    var datePickerStyle: (any DatePickerStyle)?
    var segmentedPickers = false
    /// A picker's options are all shown: radio buttons, and in a menu items of it, not of a submenu.
    var inlinePickers = false
    var menuStyle = MenuStyleKind.automatic
    var menuIndicator = Visibility.automatic
    /// Whether a `ForEach` tags what it makes with its elements' ids.
    var elementsTagViews = false
    var labelsHidden = false
    var alternatingRows: Bool?
    var listStyle = ListStyleKind.automatic
    var groupedForms = false
    /// Among the rows of a form of two columns: a control's title goes in the first.
    var formColumns = false
    /// What goes on and back in the stack around.
    var navigator: Navigator?
    var inSplitView = false
    var minListRowHeight: Double?
    var minListHeaderHeight: Double?
    var deleteCommand: (@MainActor () -> Void)?
    var selectionMenu: SelectionMenu?
    /// Whether a list around this has the value selected, and the least weight words take where one has.
    var isSelectedTag: (@MainActor (AnyHashable) -> Bool)?
    var leastWeight: Int?
    var stackAxis: Axis?
    /// What the scroll view around here is to do beside scrolling; what is inside it starts with nothing.
    var scrolling = ScrollBehavior()
    /// The size `containerRelativeFrame` goes by.
    var container: ContainerSize?
    var place = Place.plain
    /// Within a form, whatever the view is in there.
    var inForm = false
    /// Within a split view's sidebar, whatever container the view is in there.
    var inSidebarColumn = false
    var collectsItems = false
    var custom: [ObjectIdentifier: Any] = [:]

    /// The least a list's row takes, and its header.
    public var defaultMinListRowHeight: CGFloat {
        get { CGFloat(minListRowHeight ?? ListMetrics.of(self).rowHeight) }
        set { minListRowHeight = Double(newValue) }
    }
    public var defaultMinListHeaderHeight: CGFloat? {
        get { minListHeaderHeight.map { CGFloat($0) } }
        set { minListHeaderHeight = newValue.map { Double($0) } }
    }

    /// A value of an app's own key, its default where none was set.
    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get { custom[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
        set { custom[ObjectIdentifier(key)] = newValue }
    }
}

/// A key an app declares for a value of its own.
public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

/// The kind of container a view is in, which decides how some controls look.
enum Place { case plain, form, sidebar, list, toolbar }

@propertyWrapper @MainActor public struct Environment<Value>: DynamicProperty {
    @MainActor final class Slot {
        var values = EnvironmentValues()
    }
    private let path: KeyPath<EnvironmentValues, Value>
    private let slot = Slot()

    public init(_ path: KeyPath<EnvironmentValues, Value>) { self.path = path }
    public var wrappedValue: Value { slot.values[keyPath: path] }
    func link(_ context: Context, name: String) { slot.values = context.environment }
}
