import OoidgetKit

/// A scene as an Ooidget bundle: its drawing as layers of the root, its controls as children that take the host's own
/// input (clicks, focus, in-place editing, menus, tooltips) and answer with commands (`Command`).
@MainActor public enum SceneBundle {
    public static let root = "sui_root"

    /// `places`: where each part stood in the bundles made before this one for the same view, and where it stands now.
    static func bundle(
        _ scene: RenderedScene, size: CGSize, places: inout ChildPlaces, background: Color = .windowBackground
    ) -> String {
        var components: [String: JSON] = [
            "sui_press": control("button", module: press),
            "sui_check": control("checkbox", module: press),
            "sui_menu": control("button", module: menu),
            "sui_hint": control("note", module: nil),
            "sui_field": field,
            "sui_gap": ["widget": ["size": [1, 1]]],
        ]
        var page = scene.content
        page.ops.insert(
            .rect(CGRect(origin: .zero, size: size), color: background.css, radius: 0, border: nil), at: 0)
        components[root] = group(page, size: size, id: root, places: &places, into: &components)
        // (without a fit the host previews a root, smaller than its window: clicks would miss)
        if case .object(var component) = components[root], case .object(var widget)? = component["widget"] {
            widget["fit"] = "fill"
            component["widget"] = .object(widget)
            components[root] = .object(component)
        }
        return JSON.object(["spec": "0.1", "components": .object(components)]).text
    }

    private static func number(_ value: CGFloat) -> JSON { .number((Double(value) * 100).rounded() / 100) }

    private static func box(_ rect: CGRect) -> JSON {
        [number(rect.minX), number(rect.minY), number(rect.width), number(rect.height)]
    }

    private static func frame(_ rect: CGRect) -> JSON {
        ["l": number(rect.minX), "t": number(rect.minY), "w": number(rect.width), "h": number(rect.height)]
    }

    /// A component of a scene's content; each clip inside it becomes a component of its own. Its first child holds the
    /// hints, under everything that takes input; the others keep their places from bundle to bundle (`ChildPlaces`).
    private static func group(
        _ content: RenderedScene.Content, size: CGSize, id: String, places: inout ChildPlaces,
        into components: inout [String: JSON]
    ) -> JSON {
        var layers: [JSON] = []
        var parts: [(id: String, entry: JSON)] = []
        for op in content.ops {
            if case .clip(let rect, let clip, let inner) = op {
                let name = places.component(for: clip)
                components[name] = group(inner, size: rect.size, id: clip, places: &places, into: &components)
                parts.append((clip, ["use": .string(name), "key": .string(clip), "frame": frame(rect)]))
            } else {
                layers.append(layer(op))
            }
        }
        parts += content.controls.filter { $0.kind != .hint }.map { ($0.id, child($0)) }
        let hints = "sui_hints\(places.component(for: id))"
        let whole = CGRect(origin: .zero, size: size)
        components[hints] = widget(whole.size, children: content.controls.filter { $0.kind == .hint }.map(child))
        var children: [JSON] = [["use": .string(hints), "frame": frame(whole)]]
        children += places.arrange(parts, in: id)
        return widget(size, layers: layers, children: children)
    }

    private static func widget(_ size: CGSize, layers: [JSON] = [], children: [JSON]) -> JSON {
        [
            "widget": [
                "size": [number(size.width), number(size.height)], "clip": true, "layers": .array(layers),
                "children": .array(children),
            ]
        ]
    }

    /// A line's box a little wider than it measured: shaped and snapped to pixels it can come out wider than the sum of
    /// its advances, and the host would cut it. Text is drawn from the left, so nothing moves.
    private static func withSlack(_ line: CGRect) -> CGRect {
        CGRect(x: line.minX, y: line.minY, width: line.width * 1.04 + 2, height: line.height)
    }

    private static func layer(_ op: DrawOp) -> JSON {
        switch op {
        case .rect(let rect, let color, let radius, let border):
            var effects: [JSON] = [["type": "fill", "color": .string(color)]]
            if let border {
                effects.append(["type": "stroke", "color": .string(border), "width": 1, "position": "inside"])
            }
            return ["shape": "rect", "box": box(rect), "radius": .number(radius), "effects": .array(effects)]
        case .text(let text, let rect, let size, let weight, let color):
            return [
                "text": .string(JSON.string(text).text), "box": box(withSlack(rect)), "size": .number(size),
                "weight": .number(Double(weight)), "color": .string(color),
            ]
        case .path(let data, let rect, let color, let width):
            let scale = Double(rect.width) / 16
            return [
                "svg": .string(
                    "<path d=\"\(data)\" transform=\"scale(\(scale))\" fill=\"none\" stroke=\"\(color)\" "
                        + "stroke-width=\"\(width)\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"),
                "box": box(rect),
            ]
        case .clip:
            preconditionFailure("a clip is a child, not a layer")
        }
    }

    private static func child(_ control: Control) -> JSON {
        var props: [String: JSON] = [
            "id": .string(control.id), "label": .string(control.label), "tooltip": .string(control.tooltip ?? ""),
        ]
        let use: String
        switch control.kind {
        case .button: use = "sui_press"
        case .hint: use = "sui_hint"
        case .checkbox(let on):
            use = "sui_check"
            props["checked"] = .bool(on)
        case .menu(let items):
            use = "sui_menu"
            props["items"] = .array(items.map(item))
        case .field(let value, let prompt, let size, let color):
            use = "sui_field"
            props["value"] = .string(value)
            props["prompt"] = .string(prompt)
            props["fontSize"] = .number(size)
            props["ink"] = .string(color)
        }
        return [
            "use": .string(use), "key": .string(control.id), "frame": frame(control.frame), "props": .object(props),
        ]
    }

    private static func item(_ item: MenuItem) -> JSON {
        switch item {
        case .separator: ["separator": true]
        case .choice(let id, let label, let chosen):
            ["id": .string(id), "label": .string((chosen ? "✓ " : "") + label)]
        }
    }

    private static let press = """
        export const interaction = { click(s) { return { $cmd: 'sui.press', $args: { id: s.id } }; } };
        """
    private static let menu = """
        export const interaction = {
          click(s) { return { $menu: s.items }; },
          menu(s, item) { return { $cmd: 'sui.pick', $args: { id: s.id, item } }; },
        };
        """

    private static func control(_ role: String, module: String?) -> JSON {
        var widget: [String: JSON] = [
            "size": [10, 10],
            "state": ["id": "", "label": "", "tooltip": "", "checked": false, "items": []],
            "role": .string(role), "label": "s.label", "tooltip": "s.tooltip",
        ]
        var component: [String: JSON] = [:]
        if let module {
            widget["focusable"] = true
            widget["cursor"] = "'pointer'"
            widget["layers"] = [
                [
                    "shape": "rect", "radius": 5, "when": "ui.focusVisible",
                    "effects": [["type": "stroke", "color": .string(Color.accentColor.css), "width": 2]],
                ]
            ]
            component["module"] = .string(module)
        }
        component["widget"] = .object(widget)
        return .object(component)
    }

    private static let field: JSON = [
        "widget": [
            "size": [100, 17],
            "state": ["id": "", "label": "", "tooltip": "", "value": "", "prompt": "", "fontSize": 13, "ink": "#000"],
            "role": "textbox", "label": "s.label", "focusable": true, "cursor": "'text'",
            // (the commit sets no state of the part's own, which would hide every value the view gives after it)
            "layers": [
                [
                    "text": "s.prompt", "when": "!s.value", "sizeExpr": "s.fontSize",
                    "color": .string(Color.tertiaryLabel.css),
                ],
                [
                    "input": [
                        "text": true, "live": true, "value": "s.value",
                        "commit": "({ $cmd: 'sui.edit', $args: { id: s.id, value: v } })",
                    ],
                    "text": "s.value", "sizeExpr": "s.fontSize", "colorExpr": "s.ink",
                ],
            ],
        ]
    ]
}
