import Foundation
import Testing

@testable import OoidgetDrawnUI

/// A shape of the app's own: a triangle in its box.
private struct Triangle: Shape {
    typealias AnimatableData = EmptyAnimatableData
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct Shapes: View {
    var body: some View {
        VStack(spacing: 0) {
            Circle().fill(Color(red: 1, green: 0, blue: 0)).frame(width: 40, height: 20)
            Triangle().fill(Color(red: 0, green: 0, blue: 1)).frame(width: 30, height: 30)
            Rectangle().stroke(Color(red: 0, green: 1, blue: 0), style: StrokeStyle(lineWidth: 2, dash: [4, 3])).frame(
                width: 40, height: 10)
            RoundedRectangle(cornerRadius: 4).strokeBorder(Color.black, lineWidth: 2).frame(width: 40, height: 10)
            Text("x").frame(width: 20, height: 20).clipShape(Circle())
        }
    }
}

@MainActor @Suite struct ShapeTests {
    private func drawn() throws -> [Drawn] { Drawn.read(try Driven(Shapes()).frame.bytes) }

    @Test func aCircleIsTheLargestOneInItsBoxInTheMiddle() throws {
        let fills = try drawn().fills
        let circle = try #require(fills.first { $0.1 == .solid(0xFF00_00FF) })
        let box = circle.0
        #expect(abs(box.width - 20) < 0.01 && abs(box.height - 20) < 0.01)
        // (in the middle of the frame it is in: the VStack's column is as wide as its widest, 40)
        let triangle = try #require(fills.first { $0.1 == .solid(0x0000_FFFF) })
        #expect(abs(box.midX - triangle.0.midX) < 0.01)
    }

    @Test func aShapeOfTheAppsOwnIsFilledAlongItsPath() throws {
        let fills = try drawn().fills
        let triangle = try #require(fills.first { $0.1 == .solid(0x0000_FFFF) })
        #expect(abs(triangle.0.width - 30) < 0.01 && abs(triangle.0.height - 30) < 0.01)
    }

    @Test func aDashedLineIsAManyPiecedPathAndABorderStaysInside() throws {
        let strokes = try drawn().strokes
        let dashed = try #require(strokes.first { $0.1 == 2 && $0.0.moves > 3 })
        // (a box 40 by 10 stroked along its edge: 100 long, dashes 7 apart)
        #expect(dashed.0.moves >= 12)
        let border = try #require(strokes.last)
        // (inside its edge: the box shrunk by half the line, 1 each side)
        #expect(abs(border.0.box.width - 38) < 0.01 && abs(border.0.box.height - 8) < 0.01)
        #expect(border.0.moves == 1)
    }

    @Test func aViewIsCutToAShape() throws {
        let clips = try drawn().compactMap { command -> Drawn.Shape? in
            if case .clip(let shape) = command { shape } else { nil }
        }
        let circle = try #require(clips.last { $0.verbs.contains { $0.0 == 3 } })
        #expect(abs(circle.box.width - 20) < 0.01)
    }

    @Test func aPathKnowsItsBoxAndWhatIsInside() {
        var path = Path()
        path.addEllipse(in: CGRect(x: 0, y: 0, width: 20, height: 10))
        #expect(abs(path.boundingRect.width - 20) < 0.01 && abs(path.boundingRect.height - 10) < 0.01)
        #expect(path.contains(CGPoint(x: 10, y: 5)) && !path.contains(CGPoint(x: 0.5, y: 0.5)))
        #expect(Path(CGRect(x: 1, y: 2, width: 3, height: 4)).boundingRect == CGRect(x: 1, y: 2, width: 3, height: 4))
        var line = Path()
        line.addLines([CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0)])
        let trimmed = line.trimmedPath(from: 0.2, to: 0.7)
        #expect(abs(trimmed.boundingRect.minX - 2) < 0.01 && abs(trimmed.boundingRect.maxX - 7) < 0.01)
        var seen: [String] = []
        // (the path's own `forEach`, not a sequence's)
        // swift-format-ignore: ReplaceForEachWithForLoop
        line.forEach { element in
            switch element {
            case .move: seen.append("move")
            case .line: seen.append("line")
            default: seen.append("other")
            }
        }
        #expect(seen == ["move", "line"])
        // (a copy changes alone)
        var copy = line
        copy.addLine(to: CGPoint(x: 10, y: 10))
        #expect(line.boundingRect.height == 0 && copy.boundingRect.height == 10)
        #expect(
            Path { $0.addRect(CGRect(x: 0, y: 0, width: 1, height: 1)) }
                == Path(CGRect(x: 0, y: 0, width: 1, height: 1)))
    }

    @Test func anAngleKeepsRadiansAndDegrees() {
        #expect(abs(Angle.degrees(180).radians - .pi) < 1e-12 && abs(Angle.radians(.pi / 2).degrees - 90) < 1e-9)
        #expect(Angle.degrees(10) + .degrees(20) == .degrees(30) && Angle.zero < .degrees(1))
    }
}
