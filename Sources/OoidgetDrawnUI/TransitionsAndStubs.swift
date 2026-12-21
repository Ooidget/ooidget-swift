import Foundation

/// How far through it is: coming in, there, or going out.
public enum TransitionPhase: Hashable, Sendable {
    case willAppear, identity, didDisappear
    public var isIdentity: Bool { self == .identity }
    public var value: Double {
        switch self {
        case .willAppear: 0
        case .identity: 1
        case .didDisappear: 0
        }
    }
}

/// What a transition draws as a view comes in or goes out.
public struct PlaceholderContentView<Content>: View {
    public var body: Never { fatalError("a transition's content is not drawn") }
}

/// A transition written as a view: its content for each phase.
@MainActor public protocol Transition {
    associatedtype Body: View
    typealias Content = PlaceholderContentView<Self>
    @ViewBuilder func body(content: Self.Content, phase: TransitionPhase) -> Self.Body
}

/// The transition between a view's contents when they are replaced, blurred and cross-faded (one fade here).
public struct BlurReplaceTransition: Transition {
    public struct Configuration: Equatable {
        public init() {}
    }
    public typealias Content = PlaceholderContentView<BlurReplaceTransition>
    public var configuration: Configuration
    public init(configuration: Configuration) { self.configuration = configuration }
    public init() { configuration = Configuration() }
    public func body(content: Content, phase: TransitionPhase) -> some View {
        EmptyView()
    }
}

extension AnyTransition {
    public static var blurReplace: AnyTransition { .opacity }
    public static func blurReplace(_ configuration: BlurReplaceTransition.Configuration) -> AnyTransition { .opacity }
}

/// What a view says about itself as a preview of something.
public struct PreviewModifierContentPlaceholder {}

// MARK: A gesture recognizer of AppKit's, as a representable view

/// What an AppKit gesture representable makes.
public class NSGestureRecognizer {}

/// The context a gesture recognizer representable is made in.
public struct NSGestureRecognizerRepresentableContext<Representable: NSGestureRecognizerRepresentable> {
    public var coordinator: Representable.Coordinator
    public var converter: NSGestureRecognizerRepresentableCoordinateSpaceConverter
}

/// Converts points and velocities between an AppKit view's spaces.
public struct NSGestureRecognizerRepresentableCoordinateSpaceConverter {
    public init() {}
    public var localLocation: CGPoint { location(in: .local) }
    public var localTranslation: CGPoint? { translation(in: .local) }
    public var localVelocity: CGPoint? { velocity(in: .local) }
    public func convert(globalPoint: CGPoint, to coordinateSpace: some CoordinateSpaceProtocol = .local) -> CGPoint {
        globalPoint
    }
    public func location(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint { .zero }
    public func translation(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint? { .zero }
    public func velocity(in coordinateSpace: some CoordinateSpaceProtocol) -> CGPoint? { .zero }
}

/// A gesture recognizer of AppKit's as a view.
public protocol NSGestureRecognizerRepresentable: View {
    associatedtype NSGestureRecognizerType: NSGestureRecognizer
    associatedtype Coordinator = Void
    func makeNSGestureRecognizer(context: Self.Context) -> NSGestureRecognizerType
    func updateNSGestureRecognizer(_ recognizer: NSGestureRecognizerType, context: Self.Context)
    func handleNSGestureRecognizerAction(_ recognizer: NSGestureRecognizerType, context: Self.Context)
    func makeCoordinator(converter: Self.CoordinateSpaceConverter) -> Coordinator
}
extension NSGestureRecognizerRepresentable {
    public typealias Context = NSGestureRecognizerRepresentableContext<Self>
    public typealias CoordinateSpaceConverter = NSGestureRecognizerRepresentableCoordinateSpaceConverter
}
extension NSGestureRecognizerRepresentable where Coordinator == () {
    public func makeCoordinator(converter: CoordinateSpaceConverter) {}
}
extension View {
    public func gesture(_ representable: some NSGestureRecognizerRepresentable) -> some View { self }
}

// MARK: Framework-bound declarations (decision E2): declared, and doing nothing on a system without their framework

/// What a compositor's content is made of.
@MainActor public protocol CompositorContent {
    associatedtype Body: CompositorContent
    @CompositorContentBuilder var body: Body { get }
}
extension Never: CompositorContent {}
@MainActor public protocol ImmersiveSpaceContent {
    associatedtype Body: ImmersiveSpaceContent
    @CompositorContentBuilder var body: Body { get }
}
extension Never: ImmersiveSpaceContent {}

/// Builds compositor content from the views written in it.
@resultBuilder @MainActor public struct CompositorContentBuilder {
    public struct Content<C: CompositorContent>: CompositorContent, ImmersiveSpaceContent {
        let content: C
        public init(_ content: C) { self.content = content }
        public var body: Never { fatalError("compositor content is drawn by a visionOS compositor") }
    }
    public static func buildBlock<C: CompositorContent>(_ content: C) -> C { content }
    public static func buildExpression<C: CompositorContent>(_ content: C) -> C { content }
}

/// Builds immersive space content from the content written in it.
@resultBuilder public struct ImmersiveSpaceContentBuilder {
    public static func buildBlock<Content: ImmersiveSpaceContent>(_ content: Content) -> Content { content }
}
