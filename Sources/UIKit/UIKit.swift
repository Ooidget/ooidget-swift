// swift-format-ignore-file: AlwaysUseLowerCamelCase, TypeNamesShouldBeCapitalized

// The small part of UIKit that source shared with iOS uses, over AppKit (Linux has no UIKit).
@_exported public import AppKit

public typealias UIView = NSView
public typealias UIResponder = NSResponder
public typealias UIColor = NSColor
public typealias UIImage = NSImage

extension NSResponder {
    public var next: NSResponder? { nextResponder }
}

public enum UIModalPresentationStyle: Int, Sendable {
    case automatic = -2
    case none = -1
    case fullScreen = 0
    case pageSheet = 1
    case formSheet = 2
    case currentContext = 3
    case custom = 4
    case overFullScreen = 5
    case overCurrentContext = 6
    case popover = 7
    case blurOverFullScreen = 8
}

public protocol UIAdaptivePresentationControllerDelegate: AnyObject {
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController)
}
extension UIAdaptivePresentationControllerDelegate {
    public func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {}
}

@MainActor open class UIPresentationController: NSObject {
    public internal(set) weak var presentedViewController: UIViewController?
    public weak var delegate: AnyObject?
    public init(presentedViewController: UIViewController, presenting: UIViewController?) {
        self.presentedViewController = presentedViewController
        super.init()
    }
}

@MainActor open class UIViewController: NSResponder {
    public var view: UIView = NSView()
    public var presentedViewController: UIViewController?
    public weak var presentingViewController: UIViewController?
    public var modalPresentationStyle = UIModalPresentationStyle.automatic
    public var presentationController: UIPresentationController?
    public var isViewLoaded: Bool { true }

    public override init() {
        super.init()
    }

    open func loadView() {}
    open func viewDidLoad() {}
    open func viewWillAppear(_ animated: Bool) {}
    open func viewDidAppear(_ animated: Bool) {}
    open func viewWillDisappear(_ animated: Bool) {}
    open func viewDidDisappear(_ animated: Bool) {}

    open func present(_ viewController: UIViewController, animated: Bool, completion: (() -> Void)? = nil) {
        presentedViewController = viewController
        viewController.presentingViewController = self
        viewController.presentationController = UIPresentationController(
            presentedViewController: viewController, presenting: self)
        completion?()
    }

    open func dismiss(animated: Bool, completion: (() -> Void)? = nil) {
        presentedViewController?.presentingViewController = nil
        presentedViewController = nil
        completion?()
    }
}

public typealias UIWindow = NSWindow
