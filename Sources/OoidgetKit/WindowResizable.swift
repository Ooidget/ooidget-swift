import COoidgetApp

/// Whether the user can resize one window (ooidget-swift's host/patches until it lands upstream). The host's calls are looked
/// up as the app runs: over the stock host everything else builds and links unchanged.
private enum ResizableHost {
    typealias SetResizable = @convention(c) (OpaquePointer?, Int32) -> Int32
    typealias Resizable = @convention(c) (OpaquePointer?) -> Int32
    static let set = hostSymbol("oo_window_set_resizable", as: SetResizable.self)
    static let get = hostSymbol("oo_window_resizable", as: Resizable.self)
}

extension Window {
    /// Whether the user can resize the window: a window that is as large as what it shows is not for them to resize. Not
    /// resizable, on Wayland, it is given equal smallest and largest sizes (so a tiling compositor floats it at that size),
    /// which follow each `resize`. True always where the host cannot say (an older host: the window is as it was).
    public var isResizable: Bool {
        guard let handle, let get = ResizableHost.get else { return true }
        return get(handle) != 0
    }

    /// Lets the user resize the window, or not. False when the host cannot (an older host) or the window is closed.
    @discardableResult public func setResizable(_ resizable: Bool) -> Bool {
        guard let handle, let set = ResizableHost.set else { return false }
        return set(handle, resizable ? 1 : 0) != 0
    }
}
