import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

private let environment = ProcessInfo.processInfo.environment
private let dump = environment["OOIDGET_UI_FRAME_DUMP"]
/// The last frame of another run of this test (the CPU's), to compare with.
private let reference = environment["OOIDGET_UI_FRAME_REFERENCE"]

/// Lines 40 apart, set to a width by the host each their own way.
private struct Lines: View {
    var body: some View {
        VStack(spacing: 0) {
            Text("Handgloves 0123").frame(height: 40)
            Text("SHOWCASE").font(.system(size: 10, weight: .semibold)).tracking(4).frame(height: 40)
            Text("11:17:11").monospacedDigit().frame(height: 40)
            Text("Welcome to Tango").font(.title.bold()).frame(height: 40)
            Text("Under").underline().frame(height: 40)
        }
        .foregroundStyle(Color.black).frame(width: 300, height: 200).background(Color.white)
    }
}

/// Text set to the Mac's widths in a real window, whose frames can be on the graphics card: run by tools/gl_text.sh under a
/// headless compositor, once with the frames on the CPU and once on the card.
@MainActor @Suite(.enabled(if: dump != nil)) struct TextWindowTests {
    /// The columns holding ink in each line, from the middle of the window.
    private func inks(_ frame: Frame) -> [ClosedRange<Int>?] {
        (0..<5).map { line in
            let columns = (-149..<149).filter { x in
                (-100 + 40 * line..<(-60 + 40 * line)).contains { frame.color(x, $0)[0] < 128 }
            }
            return columns.first.flatMap { first in columns.last.map { first...$0 } }
        }
    }

    @Test func linesAreAsWideOnTheCardAsOnTheCPU() throws {
        let path = try #require(dump)
        let application = try Driven<Lines>.application()
        let scene = try SceneWindow(
            application, title: "lines", view: Lines(), size: CGSize(width: 300, height: 200), dark: false)
        let step = try application.startTimer(ms: 50, repeats: true) {
            MainActor.assumeIsolated {
                guard FileManager.default.fileExists(atPath: path), let shown = try? Frame(path: path) else { return }
                if inks(shown).allSatisfy({ $0 != nil }) { application.quit() }
            }
        }
        let end = try application.startTimer(ms: 60_000) { application.quit() }
        application.run()
        withExtendedLifetime((step, end, scene)) {}

        let frame = try Frame(path: path)
        let found = inks(frame)
        // (the Mac's widths: 100.8 of ink in the first, tracking of 4 between the second's letters)
        let widths = found.map { $0.map { Double($0.count) } ?? 0 }
        #expect(abs(widths[0] - 102) <= 2 && abs(widths[1] - 86) <= 2, "\(widths)")
        print("TextWindowTests: \(widths)")
        if let reference {
            let expected = inks(try Frame(path: reference))
            for (a, b) in zip(found, expected) {
                let (a, b) = (try #require(a), try #require(b))
                #expect(abs(a.lowerBound - b.lowerBound) <= 1 && abs(a.upperBound - b.upperBound) <= 1, "\(a) \(b)")
            }
        }
    }
}
