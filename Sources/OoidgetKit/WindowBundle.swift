import COoidgetApp
import Foundation

/// A shown window's bundle replaced, for an app that makes its interface as it runs. The host's call for it is this
/// package's patch (host/patches) until it lands upstream, so it is looked up as the app runs: an app over the stock
/// host builds and links unchanged.
extension Window {
    #if os(Windows)
        public static var canReplaceBundle: Bool { false }
        private static let setBundle: ((OpaquePointer?, UnsafePointer<CChar>?) -> Int32)? = nil
    #else
        private typealias SetBundle = @convention(c) (OpaquePointer?, UnsafePointer<CChar>?) -> Int32
        private static let setBundle: SetBundle? = dlsym(dlopen(nil, RTLD_NOW), "oo_window_set_bundle")
            .map { unsafeBitCast($0, to: SetBundle.self) }
        /// Whether the host this runs on can `replaceBundle`.
        public static var canReplaceBundle: Bool { setBundle != nil }
    #endif

    /// The window's bundle replaced, the same root shown from it with its state kept: what is focused, edited and
    /// selected goes on where the new tree has a part at the same place among its siblings. From a command's handler,
    /// or while the pointer's button is down, the host does it once it may. Does nothing once closed; throws on a host
    /// without the call, and for a bundle it refuses (one without the root shown).
    public func replaceBundle(_ bundle: String) throws {
        guard let setBundle = Self.setBundle else {
            throw OoidgetError(description: "this host cannot replace a window's bundle: build it with host/patches")
        }
        guard let handle else { return }
        guard setBundle(handle, bundle) != 0 else { throw OoidgetError.last("the window's bundle") }
    }
}
