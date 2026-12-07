import COoidgetApp
import Foundation

#if canImport(OoidgetCoreGraphics)
    import OoidgetCoreGraphics
#endif

/// A failure the host library reported: what was being done, and the reason the host gave (`oo_last_error`). Thrown by
/// the calls that can fail, on whatever thread they were made.
public struct OoidgetError: Error, CustomStringConvertible {
    /// What was being done and why it was not.
    public let description: String
    public init(description: String) { self.description = description }

    static func last(_ what: String) -> OoidgetError {
        OoidgetError(description: what + ": " + String(cString: oo_app_last_error()))
    }
}

/// The app: one a process, as SwiftUI's `App`. Its windows run on the thread that made it (the UI thread); work from
/// another thread (a server's) reaches them through `post`.
public final class Application: @unchecked Sendable {
    let handle: OpaquePointer
    var windows: [Window] = []
    // (the file dialog responder, and the text the host is reading from its last answer)
    var fileDialogResponder: ((FileDialogRequest) -> FileDialogAnswer)?
    var responderAnswer: [CChar] = []
    // (the same for reveals in the file manager)
    var revealResponder: ((RevealRequest) -> RevealAnswer)?
    var revealResponderAnswer: [CChar] = []

    /// - Parameter uiFont: the interface's face (a TTF/OTF file); `nil`: the platform's.
    public init(name: String, uiFont: String? = nil) throws {
        guard let h = oo_app_new(name, uiFont) else { throw OoidgetError.last("the app could not start") }
        handle = h
        #if canImport(OoidgetCoreGraphics)
            BitmapRenderer.install(h)
        #endif
    }
    // `oo_app_free` runs, in Swift here, the work no window ran. An app whose threads call in through a `UIThread` calls
    // its `shutDown` before this is released, so work abandoned then never touches a freed screen.
    deinit {
        #if canImport(OoidgetCoreGraphics)
            BitmapRenderer.uninstall(handle)
        #endif
        oo_app_free(handle)
        // (the host stopped the timers: their handlers are let go)
        TimerRegistry.shared.dropAll(of: self)
    }

    /// Another face windows may name (a text's serif).
    public func addFont(file: String) throws {
        defer { _fontsChanged() }
        guard oo_app_add_font_file(handle, file) != 0 else { throw OoidgetError.last("font \(file)") }
        forgetMeasures()
    }

    /// Register a TTF/OTF under a family name, which may differ from its embedded name: for the windows open and those
    /// opened after.
    public func addFont(file: String, family: String) throws {
        defer { _fontsChanged() }
        guard oo_app_add_font_face(handle, family, file) != 0 else {
            throw OoidgetError.last("font \(family) at \(file)")
        }
        forgetMeasures()
    }

    private func forgetMeasures() {
        #if canImport(OoidgetCoreGraphics)
            _CGText.forget()
        #endif
    }

    /// Enable local image assets in `directory` for windows and snapshots created from now on.
    public func setImageRoot(_ directory: String) throws {
        guard oo_app_set_image_root(handle, directory) != 0 else {
            throw OoidgetError.last("image directory \(directory)")
        }
    }

    /// The app's icon on its windows' title bars, task bar entries and switcher: a square PNG file (no other format), for the
    /// windows open and those opened after. Linux gives it the compositor, over the icon the desktop entry names;
    /// Windows and macOS show the program's own.
    public func setIcon(file: String) throws {
        guard oo_app_set_icon(handle, file) != 0 else { throw OoidgetError.last("icon \(file)") }
    }

    /// Whether the image root serves this absolute path: the host's answer, before any caller opens the file.
    public func servesImage(_ path: String) -> Bool { oo_app_image_in_root(handle, path) != 0 }

    /// The app's windows without the system's title bar, their roots filling them and drawing it: asked before the first
    /// window is opened (it throws once one is). `titlebar`: the height, in design units, of the band at a root's top
    /// that serves as it. Their `env.windowFrame` is "app" on Linux and Windows (the root draws the window's buttons;
    /// Linux rounds the corners and, on KWin, has the compositor draw the desktop's shadow) and "overlay" on macOS (the
    /// system's buttons over the root's top left, which keeps them room); `env.windowActive` and `env.windowMaximised`
    /// tell its state.
    public func useOwnFrame(titlebar: Float) throws {
        guard oo_app_use_own_frame(handle, titlebar) != 0 else { throw OoidgetError.last("an own window frame") }
    }

    /// The screen's size in design units (the first output's); nil: not known.
    public var screenSize: (width: Float, height: Float)? {
        var width: Float = 0
        var height: Float = 0
        return oo_app_screen_size(handle, &width, &height) != 0 ? (width, height) : nil
    }

    /// The screen's edges a layer surface is anchored to.
    public struct Edges: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let top = Edges(rawValue: 1)
        public static let bottom = Edges(rawValue: 2)
        public static let left = Edges(rawValue: 4)
        public static let right = Edges(rawValue: 8)
    }
    /// Whether a layer surface takes the keyboard: never, always, or when the person clicks it.
    public enum Keyboard: Int32, Sendable {
        case none = 0
        case exclusive = 1
        case onDemand = 2
    }

    /// The app's windows as desktop-shell layer surfaces (Wayland): placed by the compositor at the edges they are anchored
    /// to - one anchored to the bottom alone sits at the bottom, centred, always in the same place. Asked before the first
    /// window is opened. Throws where the system places windows (not Linux); where the compositor has no layer shell the
    /// windows are ordinary ones.
    public func useLayer(
        anchors: Edges, margins: (top: Int, right: Int, bottom: Int, left: Int) = (0, 0, 0, 0),
        keyboard: Keyboard = .none
    ) throws {
        guard
            oo_app_use_layer(
                handle, Int32(anchors.rawValue), Int32(margins.top), Int32(margins.right), Int32(margins.bottom),
                Int32(margins.left), keyboard.rawValue) != 0
        else { throw OoidgetError.last("a layer surface") }
    }

    /// Whether the user can resize the app's windows (they can by default). Asked before the first window is opened; a
    /// window that may not be resized keeps the size it is opened with.
    public func setResizable(_ resizable: Bool) throws {
        guard oo_app_set_resizable(handle, resizable ? 1 : 0) != 0 else { throw OoidgetError.last("window resizing") }
    }

    /// What every window's components read as `env` (platform, desktop, windowFrame, windowButtons; dark when the system
    /// tells it). One member is each window's own: `windowFrame` is "system" here (an own frame's, once asked for), and
    /// a window may differ once it is shown: "app" where its compositor draws it no frame (Wayland without
    /// xdg-decoration), "system" where it draws one the app asked not to have.
    public var environment: JSON { JSON(text: String(cString: oo_app_environment(handle))) ?? .object([:]) }

    private var environmentChanged: ((JSON) -> Void)?
    /// A handler for the environment changing while the app runs (the desktop's settings: dark, the window buttons),
    /// on the UI thread. The windows have it already, and are redrawn; the handler does what else follows from it.
    public func onEnvironment(_ handler: @escaping (JSON) -> Void) {
        environmentChanged = handler
        // (unretained: the host calls it only while the app lives - oo_app_free ends it)
        oo_app_on_environment(
            handle,
            { ctx, env in
                let app = Unmanaged<Application>.fromOpaque(ctx!).takeUnretainedValue()
                app.environmentChanged?(JSON(text: String(cString: env!)) ?? .object([:]))
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    /// `text`'s width as a component's script measures it (`measure(text, size, family)`), with the app's faces and no
    /// window: what a page is broken into lines with before (or without) a window to show it. 0 when it cannot be measured.
    public func textWidth(_ text: String, family: String, size: Float, weight: Int = 0) -> Float {
        oo_app_text_width_weight(handle, family, size, Int32(weight), text)
    }

    /// The code modules of a bundle, for `call`, in place of any added before.
    public func addModules(bundle: String) throws {
        guard oo_app_add_modules(handle, bundle) != 0 else { throw OoidgetError.last("the bundle's modules") }
    }

    /// `function` of the added module `module` called with `argument` (JSON): its result as JSON. Callable from any
    /// thread, one call at a time.
    public func call(_ module: String, _ function: String, argument: String) throws -> Data {
        guard let result = oo_app_call(handle, module, function, argument) else {
            throw OoidgetError.last("\(module).\(function)")
        }
        return Data(bytes: result, count: strlen(result))
    }

    /// Runs until the last window closes or `quit`.
    public func run() { oo_app_run(handle) }
    /// Ends the run loop at once, asking no window (the app's own decision).
    public func quit() { oo_app_quit(handle) }
    /// The person asking to quit: from the run loop every window has its say (`Window.onCloseRequest`); all willing, they
    /// close and the loop ends; one refusing, none is closed and the app goes on. False when it could not be asked.
    @discardableResult public func requestQuit() -> Bool { oo_app_request_quit(handle) != 0 }

    /// `work` on the UI thread, soon; callable from any thread. `false` when the app has no window to run it.
    @discardableResult
    public func post(_ work: @escaping @Sendable () -> Void) -> Bool {
        let box = Unmanaged.passRetained(Work(work)).toOpaque()
        let posted =
            oo_app_post(
                handle,
                { ctx in
                    Unmanaged<Work>.fromOpaque(ctx!).takeRetainedValue().run()
                }, box) != 0
        if !posted { Unmanaged<Work>.fromOpaque(box).release() }
        return posted
    }

    /// A bundle's root drawn offscreen into a PNG: what a window would show, without one (tests, previews, store pictures).
    /// With `input` (oo_snapshot_png_input's steps: key names - "Tab", "Enter", "Ctrl+Home", "F2" - and pointer steps -
    /// `["menu": [x, y]]`, `["move": [x, y]]`, `["click": [x, y]]` - and a text selection - `["select": selection]`,
    /// `Window.selection`'s form), it is given once the root is laid out, a frame after each step: the focus it moves, a
    /// text it edits, a menu it opens, what it hovers or selects, shown as a window shows them.
    public func snapshot(
        bundle: String, root: String, state: JSON = .object([:]), themes: [String] = [],
        width: Int, height: Int, scale: Float = 2, input: [JSON] = [], to path: String
    ) throws {
        let themesText = JSON.array(themes.map(JSON.string)).text
        let inputText = JSON.array(input).text
        guard
            oo_snapshot_png_input(
                handle, bundle, root, state.text, themesText, Int32(width), Int32(height), scale, inputText, path) != 0
        else {
            throw OoidgetError.last("snapshot of \(root)")
        }
    }

    final class Work {
        let run: () -> Void
        init(_ run: @escaping () -> Void) { self.run = run }
    }
}

/// (text drawn into a bitmap may come out otherwise once a face is added: what was kept of one is drawn again)
private func _fontsChanged() {
    #if canImport(OoidgetCoreGraphics)
        _CGRasterizer.changed()
    #endif
}
