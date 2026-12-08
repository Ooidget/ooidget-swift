import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// A white and a red half; over them glass on red inside a faded group, glass inside a blurred group, and plain glass
/// on green drawn just before it.
private struct Panes: View {
    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                Color.white.frame(width: 100, height: 120)
                Color(red: 1, green: 0, blue: 0).frame(width: 100, height: 120)
            }
            HStack(spacing: 0) {
                ZStack {
                    Color(red: 1, green: 0, blue: 0)
                    Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 0))
                }
                .frame(width: 100, height: 60).opacity(0.5)
                Color.clear.frame(width: 100, height: 60).glassEffect(.regular, in: .rect(cornerRadius: 0))
                    .blur(radius: 0.5)
            }
        }
        .overlay(alignment: .bottomLeading) {
            ZStack {
                Color(red: 0, green: 1, blue: 0)
                Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 0))
            }
            .frame(width: 100, height: 24)
        }
        .frame(width: 200, height: 120)
    }
}

private let dump = ProcessInfo.processInfo.environment["OOIDGET_UI_FRAME_DUMP"]

/// Glass in a real window, whose frames can be on the graphics card: run by tools/gl_glass.sh under a headless
/// compositor, once with the frames on the CPU and once on the card.
@MainActor @Suite(.enabled(if: dump != nil)) struct GlassWindowTests {
    @Test func glassShowsWhatIsUnderIt() throws {
        let path = try #require(dump)
        let application = try Driven<Panes>.application()
        let scene = try SceneWindow(
            application, title: "glass", view: Panes(), size: CGSize(width: 200, height: 120), dark: false)
        let end = try application.startTimer(ms: 1500) { application.quit() }
        application.run()
        withExtendedLifetime((scene, end)) {}

        let data = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
        try #require(data.count > 8)
        let width = Int(data[0]) | Int(data[1]) << 8
        let height = Int(data[4]) | Int(data[5]) << 8
        try #require(data.count == 8 + width * height * 4)
        // (the view is in the middle of whatever size the compositor gives the window)
        func expect(_ x: Int, _ y: Int, _ color: [Int], _ what: String) {
            let at = 8 + ((height / 2 + y) * width + width / 2 + x) * 4
            let found = [Int(data[at + 2]), Int(data[at + 1]), Int(data[at])]
            #expect(zip(found, color).allSatisfy { abs($0 - $1) <= 2 }, "\(what): \(found), not \(color)")
        }
        expect(-50, 0, [255, 179, 179], "in a faded group")
        expect(50, 0, [255, 105, 105], "in a blurred group")
        expect(-50, 45, [41, 255, 41], "over what was drawn just before")
    }
}
