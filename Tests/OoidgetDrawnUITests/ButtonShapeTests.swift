import Foundation
import OoidgetAppKit
import Testing

@testable import OoidgetDrawnUI

private struct Shaped: View {
    let shape: ButtonBorderShape?
    var prominent = false

    var body: some View {
        if let shape {
            styled.buttonBorderShape(shape)
        } else {
            styled
        }
    }

    @ViewBuilder private var styled: some View {
        if prominent {
            Button("Open Example") {}.buttonStyle(.borderedProminent)
        } else {
            Button("Open Example") {}.buttonStyle(.bordered)
        }
    }
}

private struct Glassy: View {
    var body: some View {
        Button {
        } label: {
            Image(systemName: "plus")
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
    }
}

private struct Sized: View {
    let size: ControlSize

    var body: some View {
        Button("Words") {}.controlSize(size)
    }
}

private struct IconOnly: View {
    let size: ControlSize

    var body: some View {
        Button("Add", systemImage: "plus") {}.labelStyle(.iconOnly).buttonStyle(.bordered).controlSize(size)
    }
}

/// Words in the face AppKit gives the size, where `controlSize` does not set it.
private struct Faced: View {
    let size: ControlSize
    let points: CGFloat

    var body: some View {
        Button {
        } label: {
            Text("Words").font(.system(size: points))
        }
        .buttonStyle(.bordered)
        .controlSize(size)
    }
}

/// A label that takes what it is offered, in a button held lower than the padding would have it.
private struct Held: View {
    var body: some View {
        Button {
        } label: {
            Color.red.frame(width: 30)
        }
        .buttonStyle(.bordered)
        .frame(height: 20)
    }
}

private struct Stepped: View {
    let size: ControlSize

    var body: some View {
        Stepper("", value: .constant(1), in: 0...3).labelsHidden().controlSize(size)
    }
}

/// The header's and the caption's buttons, as tango's `WelcomeView` and `WelcomeCarousel` make them.
private struct Welcome: View {
    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Button {
                } label: {
                    Label("New", systemImage: "plus").font(.callout.weight(.medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)

                Button {
                } label: {
                    Label("Open…", systemImage: "folder").font(.callout.weight(.medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)

                Button {
                } label: {
                    Image(systemName: "square.grid.2x2").font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .controlSize(.regular)
            }
            Button {
            } label: {
                Label("Open Example", systemImage: "arrow.up.forward.square").font(.callout.weight(.medium))
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
    }
}

/// The first solid fill of a view's buttons: the box, and how far from its left the outline leaves the top edge.
@MainActor private func faces<Root: View>(_ view: Driven<Root>) -> [(box: CGRect, corner: Double)] {
    let list = Drawn.read(view.host.render(size: CGSize(width: 480, height: 320), isDark: false).bytes)
    return list.compactMap { drawn in
        // (the first is the window's own)
        guard case .fill(let shape, .solid) = drawn, shape.box.width < 480 else { return nil }
        let ends = shape.verbs.filter { $0.1.count >= 2 }.map { (x: $0.1[$0.1.count - 2], y: $0.1[$0.1.count - 1]) }
        let onTop = ends.filter { abs(Double($0.y) - Double(shape.box.minY)) < 0.001 }.map { Double($0.x) }
        guard let leftmost = onTop.min() else { return nil }
        return (shape.box, leftmost - Double(shape.box.minX))
    }
}

@MainActor @Suite struct ButtonShapeTests {
    private static let shapes: [(ButtonBorderShape?, Double?)] = [
        (nil, 6), (.automatic, 6), (.roundedRectangle, 6), (.roundedRectangle(radius: 3), 3), (.capsule, nil),
    ]

    @Test(arguments: [false, true]) func eachShapeRoundsTheFaceItsWay(prominent: Bool) throws {
        for (shape, radius) in Self.shapes {
            let view = try Driven(Shaped(shape: shape, prominent: prominent), size: CGSize(width: 480, height: 320))
            let face = try #require(faces(view).first)
            #expect(face.box.height == 24, "\(String(describing: shape))")
            // (a continuous corner leaves the edge 1.52866483 radii out; a capsule has no room for it)
            let reach = radius.map { $0 * 1.52866483 } ?? 12
            #expect(abs(face.corner - reach) < 0.01, "\(String(describing: shape)): \(face.corner)")
        }
    }

    @Test func aWordsButtonStaysWideAndItsCircleIsAsTallAsIt() throws {
        let view = try Driven(Shaped(shape: .circle), size: CGSize(width: 480, height: 320))
        let button = try view.element("Open Example", role: "button").frame
        #expect(button.width > button.height)
        let face = try #require(faces(view).first)
        #expect(face.box.width == face.box.height && face.box.height == button.height)
    }

    @Test func aGlassButtonTakesTheShape() throws {
        let view = try Driven(Glassy(), size: CGSize(width: 480, height: 320))
        let button = try #require(view.frame.elements.first { $0.role == "button" }).frame
        #expect(button.width == button.height, "\(button)")
        let list = Drawn.read(view.host.render(size: CGSize(width: 480, height: 320), isDark: false).bytes)
        let glass = list.compactMap { if case .glass(let shape, _) = $0 { shape.box } else { nil } }
        #expect(glass == [button], "\(glass)")
    }

    // (tango's r6/controls.json: a button of each size is this tall)
    @Test(arguments: [(ControlSize.small, 20.0), (.regular, 24), (.large, 28)])
    func wordsMakeTheHeightTheMacsAre(size: ControlSize, height: Double) throws {
        let view = try Driven(Sized(size: size), size: CGSize(width: 480, height: 320))
        #expect(try view.element("Words", role: "button").frame.height == height)
    }

    // (tango's r10/layout.json: "Button bordered iconOnly", a plus of 13.5 by 12.5 at 13 pt, 11 pt high at 11 pt)
    @Test(arguments: [(ControlSize.regular, 20.5), (.small, 17)])
    func aSymbolMakesTheHeightTheMacsIs(size: ControlSize, height: Double) throws {
        let provider = Symbols.provider
        defer { Symbols.provider = provider }
        Symbols.provider = { _ in
            SymbolDrawing(
                side: 16, stroked: "M0 0L16 16", lineWidth: 1,
                sizes: [13: CGSize(width: 13.5, height: 12.5), 11: CGSize(width: 12, height: 11)])
        }
        let view = try Driven(IconOnly(size: size), size: CGSize(width: 480, height: 320))
        #expect(try view.element("Add", role: "button").frame.height == height)
    }

    // (tango's r10/layout.json: "Button bordered" mini is 13 tall and extraLarge 36)
    @Test(arguments: [(ControlSize.mini, 9.0, 13.0), (.extraLarge, 13, 36)])
    func theLeastAndTheLargestSizesComeOutAsTheMacs(size: ControlSize, points: Double, height: Double) throws {
        let view = try Driven(Faced(size: size, points: points), size: CGSize(width: 480, height: 320))
        #expect(try view.element("Words", role: "button").frame.height == height)
    }

    @Test func aFrameLowerThanTheLabelAndItsPaddingIsKeptTo() throws {
        let view = try Driven(Held(), size: CGSize(width: 480, height: 320))
        #expect(try #require(view.frame.elements.first { $0.role == "button" }).frame.height == 20)
    }

    @Test(arguments: [
        (ControlSize.mini, CGSize(width: 13, height: 16)), (.small, CGSize(width: 17, height: 20)),
        (.regular, CGSize(width: 20, height: 24)), (.large, CGSize(width: 23, height: 28)),
    ])
    func aStepperTakesTheMacsRoom(size: ControlSize, room: CGSize) throws {
        let view = try Driven(Stepped(size: size), size: CGSize(width: 480, height: 320))
        let halves = view.frame.elements.filter { $0.role == "button" }.map(\.frame)
        try #require(halves.count == 2)
        #expect(halves[0].union(halves[1]).size == room, "\(halves)")
    }

    // (tango's r9/welcome-white-light.png: 23 tall capsules, a 21 pt circle and a 27 tall capsule. The symbols take
    //  the room r6/symbols.json records for them, which tango gives its stand-ins)
    @Test func welcomesButtonsComeOutAsTheMacs() throws {
        let provider = Symbols.provider
        defer { Symbols.provider = provider }
        let rooms: [String: (Double, Double, Double)] = [
            "plus": (12, 13, 12), "folder": (12, 17, 13), "square.grid.2x2": (12, 14, 13),
            "arrow.up.forward.square": (12, 14, 13),
        ]
        Symbols.provider = { name in
            guard let room = rooms[name] else { return provider(name) }
            return SymbolDrawing(
                side: 16, stroked: "M0 0L16 16", lineWidth: 1, sizes: [room.0: CGSize(width: room.1, height: room.2)])
        }
        let view = try Driven(Welcome(), size: CGSize(width: 480, height: 320))
        let drawn = faces(view)
        try #require(drawn.count == 4, "\(drawn)")
        for (face, height) in zip(drawn, [23.0, 23, 21, 27]) {
            #expect(abs(face.box.height - height) <= 0.5, "\(drawn)")
            #expect(abs(face.corner - height / 2) <= 0.5, "\(drawn)")
        }
        #expect(abs(drawn[2].box.width - 21) <= 0.5, "\(drawn)")
    }
}
