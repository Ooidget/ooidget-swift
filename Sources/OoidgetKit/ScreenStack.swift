/// The screens a window has shown, the first at the bottom: each opened in place of the one it was opened from, which
/// keeps the state its window had then, so going back - one screen at a time - shows it as it was left (its scroll,
/// search and selection).
public struct ScreenStack {
    /// A screen in the stack, with the state its window had when it was left.
    public struct Entry {
        public let screen: Screen
        /// Its window's state when another screen took its place (nil: never left; it starts from its own).
        public fileprivate(set) var saved: JSON?
    }

    public private(set) var entries: [Entry]
    /// The screen whose root the window shows, which its commands and writes are for: the top, but for the while
    /// between another screen taking the top and the window showing it, when the one before still is (an edit under way
    /// in it is committed to it then).
    public private(set) var shown: Screen

    public init(_ bottom: Screen) {
        entries = [Entry(screen: bottom, saved: nil)]
        shown = bottom
    }

    /// The window shows the top's root now.
    public mutating func showedTop() { shown = top }

    /// The screen the window shows.
    public var top: Screen { entries[entries.count - 1].screen }
    /// The state to show the top with: its window's as it was left (nil: its own).
    public var topSaved: JSON? { entries[entries.count - 1].saved }
    public var screens: [Screen] { entries.map(\.screen) }

    /// `screen` in place of the top, whose window state was `leaving`.
    public mutating func open(_ screen: Screen, leaving: JSON) {
        entries[entries.count - 1].saved = leaving
        entries.append(Entry(screen: screen, saved: nil))
    }

    /// The screen under the top on top again, as it was left, when there is one and it is the one wanted (true); else
    /// nothing changes (false).
    public mutating func returnToScreenUnder(where wanted: (Screen) -> Bool) -> Bool {
        guard entries.count >= 2, wanted(entries[entries.count - 2].screen) else { return false }
        entries.removeLast()
        return true
    }

    /// `screen` in place of the top, which is let go of.
    public mutating func replaceTop(with screen: Screen) {
        entries[entries.count - 1] = Entry(screen: screen, saved: nil)
    }

    /// Back one screen, to the one this was opened from, as it was left: false at the bottom (its window closes then).
    public mutating func back() -> Bool {
        guard entries.count > 1 else { return false }
        entries.removeLast()
        return true
    }
}
