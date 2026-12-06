import Foundation

/// A function of the host that this package's patches add (host/patches), looked up as the app runs: over the stock host
/// everything else builds and links unchanged. Nil where the host lacks it; always nil on Windows, which has no such
/// lookup here.
func hostSymbol<T>(_ name: String, as type: T.Type) -> T? {
    #if os(Windows)
        return nil
    #else
        return dlsym(dlopen(nil, RTLD_NOW), name).map { unsafeBitCast($0, to: T.self) }
    #endif
}
