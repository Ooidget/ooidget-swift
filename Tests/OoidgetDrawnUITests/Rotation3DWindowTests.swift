import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

private let environment = ProcessInfo.processInfo.environment
private let dump = environment["OOIDGET_UI_FRAME_DUMP"]
/// The last frame of another run of this test (the CPU's), to compare with.
private let reference = environment["OOIDGET_UI_FRAME_REFERENCE"]

/// Four cells of 180 by 200, each a box turned in space by the rules measured on the Mac (Rotation3DTests): a plain
/// one; one blurred, faded and set over blue after it is turned; one clipped to a rounded rectangle and casting a
/// shadow before it is turned; and one with glass over what was drawn under it, the turned box among it.
private struct Turns: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Color.red.frame(width: 100, height: 100)
                    .rotation3DEffect(.degrees(28), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
                    .frame(width: 180, height: 200)
                Color.green.frame(width: 100, height: 100)
                    .rotation3DEffect(.degrees(-40), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
                    .blur(radius: 2).opacity(0.6)
                    .frame(width: 180, height: 200).background(Color.blue)
            }
            HStack(spacing: 0) {
                Color.black.frame(width: 100, height: 100).clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(color: .black, radius: 8, y: 4)
                    .rotation3DEffect(.degrees(35), axis: (x: 1, y: 0, z: 0), perspective: 0.52)
                    .frame(width: 180, height: 200)
                ZStack {
                    Color.orange.frame(width: 180, height: 100)
                    Color.red.frame(width: 100, height: 100)
                        .rotation3DEffect(.degrees(28), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
                    Color.clear.frame(width: 60, height: 120).glassEffect(.regular, in: .rect(cornerRadius: 0))
                }
                .frame(width: 180, height: 200)
            }
        }
        .frame(width: 360, height: 400)
    }
}

/// Views turned in space in a real window, whose frames can be on the graphics card: run by tools/gl_rotation3d.sh under a
/// headless compositor, once with the frames on the CPU and once on the card.
@MainActor @Suite(.enabled(if: dump != nil)) struct Rotation3DWindowTests {
    @Test func aTurnedViewIsDrawnWhereTheRulesPutItOnTheCPUAndOnTheCard() throws {
        let path = try #require(dump)
        let application = try Driven<Turns>.application()
        let scene = try SceneWindow(
            application, title: "turns", view: Turns(), size: CGSize(width: 360, height: 400), dark: false)
        let step = try application.startTimer(ms: 50, repeats: true) {
            MainActor.assumeIsolated {
                guard FileManager.default.fileExists(atPath: path), let shown = try? Frame(path: path) else { return }
                // (the plain cell's box is there: red a little inside its left edge)
                if shown.color(-90 - 45, -100)[0] > 200 && shown.color(-90 - 45, -100)[1] < 100 { application.quit() }
            }
        }
        let end = try application.startTimer(ms: 60_000) { application.quit() }
        application.run()
        withExtendedLifetime((step, end, scene)) {}

        let frame = try Frame(path: path)
        // (the plain cell, from the Mac's pictures of a square of 100 turned 28 degrees with perspective 0.52: its
        //  corners from the middle of the cell are (-50.3, -56.9), (39.3, -44.5), (39.3, 44.5) and (-50.3, 56.9))
        func isRed(_ x: Int, _ y: Int) -> Bool {
            frame.color(x - 90, y - 100)[0] > 200 && frame.color(x - 90, y - 100)[1] < 100
        }
        #expect(isRed(-48, -50) && isRed(-48, 50) && isRed(37, -42) && isRed(37, 42) && isRed(0, 0))
        #expect(!isRed(-53, 0) && !isRed(42, 0) && !isRed(-48, -59) && !isRed(37, -47) && !isRed(37, 47))
        // (the near edge is the taller: a point 52 above the middle is on the left and off the right)
        #expect(isRed(-45, -52) && !isRed(30, -52))
        print("Rotation3DWindowTests: \(frame.shaded > 0 ? "on the card" : "on the CPU")")
        if let reference {
            let expected = try Frame(path: reference)
            try #require(expected.width == frame.width && expected.height == frame.height)
            let (nearly, worst) = (
                frame.difference(from: expected, quantile: 0.995), frame.difference(from: expected, quantile: 1)
            )
            print("Rotation3DWindowTests: from the CPU's frame, 99.5% within \(nearly), all within \(worst)")
            #expect(nearly <= 8)
            #expect(worst <= 24)
        }
    }
}
