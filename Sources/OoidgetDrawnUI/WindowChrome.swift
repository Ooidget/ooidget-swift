import Foundation
public import OoidgetKit

/// What a window without the system's title bar (`Application.useOwnFrame`) has over its view: the window's buttons, as
/// components of the app's bundle, and the places a press moves the window from (`SceneWindow.dragAreas`). Under a
/// button or such a place the view hears no pointer.
public struct WindowChrome {
    /// The bundle the components come from, with the modules and tokens they use, as JSON text.
    public var bundle: String
    /// Placed in the window as a component's `children` are, the last on top.
    public var children: [JSON]
    /// The smallest the person may make the window.
    public var minSize: CGSize?
    /// Members of the window's state that the children are bound to (`SceneWindow.updateChrome`), as they are at first.
    public var state: [String: JSON]

    public init(bundle: String, children: [JSON], minSize: CGSize? = nil, state: [String: JSON] = [:]) {
        self.state = state
        self.bundle = bundle
        self.children = children
        self.minSize = minSize
    }

    /// A place that moves the window, and what is said of it when the pointer rests there.
    public struct DragArea: Equatable, Sendable {
        public var frame: CGRect
        public var tooltip: String
        public init(_ frame: CGRect, tooltip: String = "") {
            self.frame = frame
            self.tooltip = tooltip
        }
        var json: JSON {
            [
                "x": .number(frame.minX), "y": .number(frame.minY), "w": .number(frame.width),
                "h": .number(frame.height), "tip": .string(tooltip),
            ]
        }
    }

    private static let dragArea = "scene_drag"

    /// The bundle with the window's root in it: the view's `slot`, the places and the children over it.
    func bundle(root: String, slot: String, size: CGSize) throws -> String {
        guard case .object(var whole)? = JSON(text: bundle), case .object(var components)? = whole["components"] else {
            throw OoidgetError(description: "the window's chrome: its bundle is not JSON with components")
        }
        let sides: JSON = ["l": 0, "t": 0, "r": 0, "b": 0]
        components[Self.dragArea] = [
            "widget": [
                "size": [10, 10], "state": ["x": 0, "y": 0, "w": 0, "h": 0, "tip": ""], "layers": [],
                "regions": ["drag": sides], "tooltip": "s.tip",
            ]
        ]
        let places: JSON = [
            "use": .string(Self.dragArea), "each": "drag",
            "bindItem": ["x": "x", "y": "y", "w": "w", "h": "h", "tip": "tip"],
            "frameItem": ["l": "s.x", "t": "s.y", "w": "s.w", "h": "s.h"],
        ]
        var widget: [String: JSON] = [
            "size": [.number(size.width), .number(size.height)], "fit": "fill",
            "state": .object(state.merging(["drag": []]) { _, own in own }),
            "layers": [["slot": .string(slot)]], "children": .array([places] + children),
        ]
        if let minSize { widget["minSize"] = [.number(minSize.width), .number(minSize.height)] }
        components[root] = ["widget": .object(widget)]
        whole["components"] = .object(components)
        return JSON.object(whole).text
    }
}
