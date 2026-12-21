import Combine
import Foundation
import Observation
import OoidgetAppKit
import OoidgetCoreGraphics

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// The phase of an asynchronous image.
public enum AsyncImagePhase: Sendable {
    case empty
    case success(Image)
    case failure(any Error)
    public var image: Image? {
        if case .success(let image) = self { return image }
        return nil
    }
    public var error: (any Error)? {
        if case .failure(let error) = self { return error }
        return nil
    }
}

public struct _AsyncImageConditionalContent<Content: View, Placeholder: View>: View {
    let content: Content
    let placeholder: Placeholder
    public var body: some View { content }
}

/// A view that loads an image from a URL.
public struct AsyncImage<Content: View>: View {
    let phaseContent: (AsyncImagePhase) -> Content
    public init(
        url: URL?, scale: CGFloat = 1, transaction: Transaction = Transaction(),
        @ViewBuilder content: @escaping (AsyncImagePhase) -> Content
    ) {
        phaseContent = content
    }
    public init(url: URL?, scale: CGFloat = 1) where Content == Image {
        phaseContent = { $0.image ?? Image(systemName: "photo") }
    }
    public init<I: View, P: View>(
        url: URL?, scale: CGFloat = 1, @ViewBuilder content: @escaping (Image) -> I,
        @ViewBuilder placeholder: @escaping () -> P
    ) where Content == _ConditionalContent<I, P> {
        phaseContent = { phase in
            if let image = phase.image {
                _ConditionalContent(branch: .first(content(image)))
            } else {
                _ConditionalContent(branch: .second(placeholder()))
            }
        }
    }
    #if canImport(FoundationNetworking)
        public init(
            request: URLRequest, scale: CGFloat = 1
        ) where Content == Image {
            phaseContent = { $0.image ?? Image(systemName: "photo") }
        }
        public init(
            request: URLRequest?, scale: CGFloat = 1, transaction: Transaction = Transaction(),
            @ViewBuilder content: @escaping (AsyncImagePhase) -> Content
        ) {
            phaseContent = content
        }
        public init<I: View, P: View>(
            request: URLRequest?, scale: CGFloat = 1, @ViewBuilder content: @escaping (Image) -> I,
            @ViewBuilder placeholder: @escaping () -> P
        ) where Content == _AsyncImageConditionalContent<I, P> {
            phaseContent = { phase in
                if let image = phase.image {
                    _AsyncImageConditionalContent(content: content(image), placeholder: placeholder())
                } else {
                    _AsyncImageConditionalContent(
                        content: content(Image(systemName: "photo")), placeholder: placeholder())
                }
            }
        }
    #endif
    public var body: some View { phaseContent(.empty) }
}

extension View {
    #if canImport(FoundationNetworking)
        public func asyncImageURLSession(_ session: URLSession) -> some View { self }
    #endif
}

/// Renders a view to an image, on the main actor.
nonisolated public final class ImageRenderer<Content: View>: ObservableObject, Observable {
    public typealias ObjectWillChangePublisher = PassthroughSubject<Void, Never>
    public let objectWillChange = PassthroughSubject<Void, Never>()
    public var content: Content
    public var proposedSize = ProposedViewSize.unspecified
    public var scale: CGFloat = 1
    public var isOpaque = false
    public var colorMode: ColorRenderingMode = .nonLinear
    public var isObservationEnabled = false
    public var allowedDynamicRange: Image.DynamicRange?
    public init(content: Content) { self.content = content }
    public var cgImage: CGImage? { nil }
    public var nsImage: NSImage? { nil }
    public func render(rasterizationScale: CGFloat = 1, renderer: (CGSize, (CGContext) -> Void) -> Void) {
        renderer(CGSize(width: 1, height: 1)) { _ in }
    }
}
