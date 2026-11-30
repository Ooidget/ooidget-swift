/// What a screen asks of its window after a command: the window (ScreenWindow) does it, screens only keep their state.
public enum ScreenAction: Equatable {
    /// Back to the screen this one was opened from, as it was left; the bottom screen's closes the window.
    case back
    /// Text onto the system's clipboard, through the window. The screen is sent "clipboardFailed" when it is not taken.
    case copy(String)
    /// A command to this screen after a while, on the UI thread (a feedback that ends: "Copied").
    case later(seconds: Double, command: String, params: JSON)
    /// What the command asked for could not be done: this screen says why, and the one that has taken its place, if
    /// one has, says it too (a rename committed as its screen is left).
    case failed(String)
    /// The app's own request, told to the window's delegate (a screen to open, a change other screens must hear of).
    case app(AnyHashable)
}

/// A window's model: the state its root component shows, the commands it answers, what the UI wrote into it.
/// Screens run on the UI thread and never touch a window, so tests drive them without one.
public protocol Screen: AnyObject {
    /// The root component it shows.
    var root: String { get }
    var title: String { get }
    /// Its whole view state: an object, a member each of the root's state.
    var state: JSON { get }
    func handle(_ command: String, _ params: JSON) -> [ScreenAction]
    /// Members the UI wrote (a selection, typed text).
    func wrote(_ patch: JSON)
    /// `failure`, another screen's, said on this one.
    func report(_ failure: String) -> [ScreenAction]
    /// The window's new size, in design units.
    func resized(width: Double, height: Double)
    /// Work a change left to do later (a long text to lay out after a resize), done by `work(for:)`.
    var hasWork: Bool { get }
    /// Some of that work, for about `budget`: the window gives it slices between its frames and input.
    func work(for budget: Duration)
    /// The state members the work changes as it goes (a page's number): what is pushed while it goes on.
    var workState: JSON { get }
    /// Whether the text selected in its window still stands once `changed` (members of its state) is pushed.
    func keepsSelection(across changed: [String: JSON]) -> Bool
}

extension Screen {
    public func wrote(_ patch: JSON) {}
    public func report(_ failure: String) -> [ScreenAction] {
        print(failure)  // (a screen with nowhere to show it)
        return []
    }
    public func resized(width: Double, height: Double) {}
    public var hasWork: Bool { false }
    public func work(for budget: Duration) {}
    public var workState: JSON { state }
    public func keepsSelection(across changed: [String: JSON]) -> Bool { true }
}
