import COoidgetApp

/// The display's frames for what the app draws itself (ooidget-swift's host/patches/23 until it lands upstream), looked up as
/// the app runs: over the stock host everything else builds and links unchanged.
private enum NextFrameHost {
    typealias Told = @convention(c) (UnsafeMutableRawPointer?) -> Void
    typealias Ask = @convention(c) (OpaquePointer?, Told?, UnsafeMutableRawPointer?) -> Int32
    static let ask = hostSymbol("oo_window_next_frame", as: Ask.self)
}

extension Window {
    /// `handler` once, on the UI thread, when the display can show the window's next frame: after the one that waits to be
    /// painted, if one does. An app that fills its slots in it, and asks again, moves at the display's own rate. Replaces what
    /// was asked before and not told yet. False where the display does not say (a window not shown, an older host, not
    /// Wayland): a timer is the pace then. A window no one sees may be told late, or never.
    public func nextFrame(_ handler: @escaping () -> Void) -> Bool {
        guard let handle, let ask = NextFrameHost.ask else { return false }
        frameWanted = handler
        let context = Unmanaged.passUnretained(self).toOpaque()
        let asked = ask(
            handle,
            { context in
                let window = Unmanaged<Window>.fromOpaque(context!).takeUnretainedValue()
                let handler = window.frameWanted
                window.frameWanted = nil
                handler?()
            }, context)
        if asked == 0 { frameWanted = nil }
        return asked != 0
    }
}
