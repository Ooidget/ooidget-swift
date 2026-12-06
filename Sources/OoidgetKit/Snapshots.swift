import Foundation

/// A screen drawn offscreen into a picture: what its window would show, without opening one. Made and used on the UI
/// thread (it holds a screen); drawing it throws an `OoidgetError` where the host cannot.
public struct ScreenSnapshot {
    public let name: String
    public let screen: Screen
    public let state: JSON
    public let themes: [String]
    public let width: Int
    public let height: Int
    /// The input given once the screen is laid out, a frame after each step (Application.snapshot's): key names
    /// ("Tab", "F2"), pointer steps (an open menu, a hovered button), a text selection.
    public var input: [JSON] = []

    /// `screen` as it is now, `overrides` over its state's members, in a window of `size`.
    public init(
        _ name: String, _ screen: Screen, _ themes: [String], _ size: (width: Int, height: Int),
        _ overrides: [String: JSON] = [:], input: [JSON] = []
    ) {
        var state = screen.state
        if case .object(var members) = state {
            members.merge(overrides) { $1 }
            state = .object(members)
        }
        self.name = name
        self.screen = screen
        self.state = state
        self.themes = themes
        (width, height) = size
        self.input = input
    }
}

extension Application {
    /// Writes each snapshot into `folder` (made when missing) as `<name>.png` at `scale`, returning the files.
    public func snapshots(_ list: [ScreenSnapshot], bundle: String, to folder: URL, scale: Float = 1) throws -> [URL] {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try list.map { shot in
            let file = folder.appendingPathComponent(shot.name + ".png")
            try snapshot(
                bundle: bundle, root: shot.screen.root, state: shot.state, themes: shot.themes, width: shot.width,
                height: shot.height, scale: scale, input: shot.input, to: file.path)
            return file
        }
    }
}
