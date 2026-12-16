// The one outline of a box with rounded corners that CALayer's corners and SwiftUI's shapes share, so that the two
// always coincide: each corner a circular arc, or Apple's continuous curve.
public import Foundation

/// The radii of a box's four corners, each across and down; min y is the side y starts from.
package struct CornerSizes {
    package var minXMinY, maxXMinY, maxXMaxY, minXMaxY: CGSize

    package init(minXMinY: CGSize, maxXMinY: CGSize, maxXMaxY: CGSize, minXMaxY: CGSize) {
        (self.minXMinY, self.maxXMinY, self.maxXMaxY, self.minXMaxY) = (minXMinY, maxXMinY, maxXMaxY, minXMaxY)
    }

    package init(_ size: CGSize) { self.init(minXMinY: size, maxXMinY: size, maxXMaxY: size, minXMaxY: size) }
}

/// A corner of radius 1 as cubics, from the edge it is reached by (`x`: along it from the corner) to the next (`y`):
/// the start, then two control points and an end for each piece.
private let circularCurve: [CGPoint] = [
    CGPoint(x: 1, y: 0), CGPoint(x: 0.4477152502, y: 0), CGPoint(x: 0, y: 0.4477152502), CGPoint(x: 0, y: 1),
]
/// Apple's continuous corner, as `UIBezierPath`'s rounded rect is known to draw it.
private let continuousCurve: [CGPoint] = [
    CGPoint(x: 1.52866483, y: 0),
    CGPoint(x: 1.08849323, y: 0), CGPoint(x: 0.86840689, y: 0), CGPoint(x: 0.63149399, y: 0.07491100),
    CGPoint(x: 0.37282392, y: 0.16905899), CGPoint(x: 0.16905899, y: 0.37282392), CGPoint(x: 0.07491100, y: 0.63149399),
    CGPoint(x: 0, y: 0.86840689), CGPoint(x: 0, y: 1.08849323), CGPoint(x: 0, y: 1.52866483),
]

extension CornerSizes {
    /// Whether a box this size has room for the continuous curve at this radius: it leaves an edge further out than the
    /// radius (1.5287 times it), and with no room for that in half the shorter side the corner is circular. Where Apple
    /// switches, or how it blends the two, is not measured.
    package static func hasRoomForContinuous(radius: CGFloat, in size: CGSize) -> Bool {
        radius * continuousCurve[0].x <= min(size.width, size.height) / 2
    }
}

extension CGMutablePath {
    /// The box's outline with these corners, clockwise (where y goes down) from the middle of its right edge. A
    /// `continuous` corner without room for the curve is circular. Room is asked of the edge the outline goes with: a
    /// line or a rim `grownBy` outside it (inside it: less than zero), so that it takes that edge's curve.
    package func addRoundedBox(
        _ box: CGRect, corners: CornerSizes, continuous: Bool, grownBy growth: CGFloat = 0,
        transform: CGAffineTransform = .identity
    ) {
        let edge = CGSize(width: box.width - 2 * growth, height: box.height - 2 * growth)
        // (each corner with the ways from it back along the edge it is reached by, and on along the next)
        let right = CGPoint(x: 1, y: 0)
        let left = CGPoint(x: -1, y: 0)
        let down = CGPoint(x: 0, y: 1)
        let up = CGPoint(x: 0, y: -1)
        let turns: [(at: CGPoint, size: CGSize, back: CGPoint, on: CGPoint)] = [
            (CGPoint(x: box.maxX, y: box.maxY), corners.maxXMaxY, up, left),
            (CGPoint(x: box.minX, y: box.maxY), corners.minXMaxY, right, up),
            (CGPoint(x: box.minX, y: box.minY), corners.minXMinY, down, right),
            (CGPoint(x: box.maxX, y: box.minY), corners.maxXMinY, left, down),
        ]
        move(to: CGPoint(x: box.maxX, y: box.midY), transform: transform)
        for turn in turns {
            let rounded = turn.size.width > 0 && turn.size.height > 0
            let size = rounded ? turn.size : .zero
            let radius = max(size.width, size.height)
            let curve =
                continuous && CornerSizes.hasRoomForContinuous(radius: radius - growth, in: edge)
                ? continuousCurve : circularCurve
            let points = curve.map { p in
                CGPoint(
                    x: turn.at.x + size.width * (p.x * turn.back.x + p.y * turn.on.x),
                    y: turn.at.y + size.height * (p.x * turn.back.y + p.y * turn.on.y))
            }
            addLine(to: points[0], transform: transform)
            guard rounded else { continue }
            for piece in stride(from: 1, to: points.count, by: 3) {
                addCurve(
                    to: points[piece + 2], control1: points[piece], control2: points[piece + 1], transform: transform)
            }
        }
        closeSubpath()
    }
}
