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
    associatedtype Content = PlaceholderContentView<Self> where Content: View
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
    public var localLocation = CGPoint.zero
    public var localTranslation = CGPoint.zero
    public var localVelocity = CGPoint.zero
    public init() {}
    public func convert(globalPoint: CGPoint, to: CoordinateSpace) -> CGPoint { globalPoint }
    public func location(in space: CoordinateSpace) -> CGPoint { localLocation }
    public func translation(in space: CoordinateSpace) -> CGPoint { localTranslation }
    public func velocity(in space: CoordinateSpace) -> CGPoint { localVelocity }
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

// MARK: Framework-bound declarations (decision E2): declared, and doing nothing on a system without their framework

/// What a compositor's content is made of.
@MainActor public protocol CompositorContent {
    var body: Never { get }
}
extension Never: CompositorContent {}
public protocol ImmersiveSpaceContent {}

/// Builds compositor content from the views written in it.
@resultBuilder @MainActor public enum CompositorContentBuilder {
    public struct Content<C: CompositorContent>: CompositorContent, ImmersiveSpaceContent {
        let content: C
        public init(_ content: C) { self.content = content }
        public var body: Never { fatalError("compositor content is drawn by a visionOS compositor") }
    }
    public static func buildBlock<C: CompositorContent>(_ content: C) -> C { content }
    public static func buildExpression<C: CompositorContent>(_ content: C) -> C { content }
}

/// Core Data's fetch request as a property wrapper (answers as on a system without Core Data: nothing fetched).
@propertyWrapper @MainActor public struct FetchRequest<Result> {
    public struct Configuration {}
    public var wrappedValue: [Result] { [] }
    public var projectedValue: Binding<Configuration> { .constant(Configuration()) }
    public init() {}
    public mutating func update() {}
}

/// Core Data's sectioned fetch request (nothing fetched without Core Data).
@propertyWrapper @MainActor public struct SectionedFetchRequest<SectionIdentifier: Hashable, Result> {
    public struct Configuration {}
    public var wrappedValue: [SectionIdentifier: [Result]] { [:] }
    public var projectedValue: Binding<Configuration> { .constant(Configuration()) }
    public init() {}
    public mutating func update() {}
}
