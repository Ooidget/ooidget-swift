import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

private let environment = ProcessInfo.processInfo.environment
private let dump = environment["OOIDGET_UI_FRAME_DUMP"]
/// The last frame of another run of this test (the CPU's), to compare with.
private let reference = environment["OOIDGET_UI_FRAME_REFERENCE"]

/// Four cells of 180 by 200: a blend; a mask over blue, with a blend that goes out through another; gradients round a point
/// and in an ellipse, filled and as a line; and a mesh under a group whose blend stays in it.
private struct Blends: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ZStack {
                    Color.yellow.frame(width: 120, height: 120)
                    Color.cyan.frame(width: 80, height: 80).blendMode(.multiply)
                }
                .frame(width: 180, height: 200)
                ZStack {
                    Color.blue.frame(width: 160, height: 160)
                    Color.red.frame(width: 120, height: 120).mask { Circle() }
                    Color.green.frame(width: 60, height: 150).blendMode(.screen).mask { Capsule() }.opacity(0.5)
                }
                .frame(width: 180, height: 200)
            }
            HStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(AngularGradient(colors: [.red, .yellow, .red], center: .center))
                        .frame(width: 150, height: 160)
                    Ellipse().fill(EllipticalGradient(colors: [.white, .purple])).frame(width: 110, height: 60)
                    Ellipse()
                        .stroke(
                            LinearGradient(colors: [.blue, .green], startPoint: .top, endPoint: .bottom), lineWidth: 6
                        )
                        .frame(width: 120, height: 130)
                }
                .frame(width: 180, height: 200)
                ZStack {
                    MeshGradient(
                        width: 2, height: 2, points: [[0, 0], [1, 0], [0, 1], [1, 1]],
                        colors: [.red, .blue, .green, .yellow]
                    )
                    .frame(width: 160, height: 160)
                    ZStack {
                        Color.orange.frame(width: 80, height: 80)
                        Color.blue.frame(width: 40, height: 100).blendMode(.difference)
                    }
                    .compositingGroup()
                }
                .frame(width: 180, height: 200)
            }
        }
        .frame(width: 360, height: 400)
    }
}

/// Blends, masks and their paints in a real window, whose frames can be on the graphics card: run by tools/gl_rotation3d.sh
/// under a headless compositor, once with the frames on the CPU and once on the card.
@MainActor @Suite(.enabled(if: dump != nil)) struct BlendWindowTests {
    @Test func blendsAndMasksAreTheMacsOnTheCPUAndOnTheCard() throws {
        let path = try #require(dump)
        let application = try Driven<Blends>.application()
        let scene = try SceneWindow(
            application, title: "blends", view: Blends(), size: CGSize(width: 360, height: 400), dark: false)
        let step = try application.startTimer(ms: 50, repeats: true) {
            MainActor.assumeIsolated {
                guard FileManager.default.fileExists(atPath: path), let shown = try? Frame(path: path) else { return }
                // (the first cell's yellow is there)
                if shown.color(-90 - 50, -100)[0] > 200 && shown.color(-90 - 50, -100)[2] < 60 { application.quit() }
            }
        }
        let end = try application.startTimer(ms: 60_000) { application.quit() }
        application.run()
        withExtendedLifetime((step, end, scene)) {}

        let frame = try Frame(path: path)
        func near(_ x: Int, _ y: Int, _ color: [Int], _ within: Int = 8) -> Bool {
            zip(frame.color(x, y), color).allSatisfy { abs($0 - $1) <= within }
        }
        // (cyan multiplied with yellow, from the Mac's picture: tango tasks/linux/oracle, `h2_blend_with_two_after_clip`)
        #expect(near(-90, -100, [54, 155, 45]), "\(frame.color(-90, -100))")
        // (red where the circle covers it, blue at the corner of its box)
        #expect(near(90 + 45, -100, [255, 57, 60]), "\(frame.color(135, -100))")
        #expect(near(90 + 56, -100 - 56, [0, 136, 255]), "\(frame.color(146, -156))")
        // (blue by itself where the group's blend has nothing of the group under it, not its difference with the mesh)
        #expect(near(90, 100 - 46, [0, 136, 255]), "\(frame.color(90, 54))")
        print("BlendWindowTests: \(frame.shaded > 0 ? "on the card" : "on the CPU"), \(frame.readBack) read back")
        if let reference {
            let expected = try Frame(path: reference)
            try #require(expected.width == frame.width && expected.height == frame.height)
            let (nearly, worst) = (
                frame.difference(from: expected, quantile: 0.995), frame.difference(from: expected, quantile: 1)
            )
            print("BlendWindowTests: from the CPU's frame, 99.5% within \(nearly), all within \(worst)")
            // (the two smooth a curved edge each in its own way: there they may differ, away from edges they may not)
            var apart: [String] = []
            for y in -198..<198 {
                for x in -178..<178 {
                    let there = expected.color(x, y)
                    func far(_ other: [Int], _ most: Int) -> Bool { zip(other, there).contains { abs($0 - $1) > most } }
                    // (12: where a channel is all but nothing, one step of the canvas's Display P3 is 9 of sRGB's)
                    guard far(frame.color(x, y), 12) else { continue }
                    let isEdge = (-1...1).contains { dy in
                        (-1...1).contains { dx in far(expected.color(x + dx, y + dy), 24) }
                    }
                    if !isEdge { apart.append("\(x),\(y) \(frame.color(x, y)) \(there)") }
                }
            }
            #expect(apart.isEmpty, "\(apart.count): \(apart.prefix(20).joined(separator: "; "))")
            #expect(nearly <= 8)
            #expect(worst <= 48)
        }
    }
}
