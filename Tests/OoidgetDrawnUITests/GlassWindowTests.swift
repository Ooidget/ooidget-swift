import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// A white and a red half; over them glass on red inside a faded group, glass inside a blurred group, plain glass on a
/// color drawn just before it (green, then blue), and, away from those, a view blurred widely and glass casting a
/// shadow.
private struct Panes: View {
    /// What one of the panes is over, changed by each click below the view.
    @State private var changed = false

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
                changed ? Color(red: 0, green: 0, blue: 1) : Color(red: 0, green: 1, blue: 0)
                Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 0))
            }
            .frame(width: 100, height: 24)
        }
        .frame(width: 200, height: 120)
        .overlay { Color.blue.frame(width: 40, height: 40).blur(radius: 12).offset(y: -140) }
        .overlay {
            Color.clear.frame(width: 60, height: 30).glassEffect(.regular, in: .rect(cornerRadius: 8))
                .shadow(color: .black, radius: 12).offset(y: 85)
        }
        .overlay {
            Color.gray.frame(width: 40, height: 40).onTapGesture { changed.toggle() }.offset(y: 140)
        }
        .frame(width: 200, height: 360)
    }
}

private let environment = ProcessInfo.processInfo.environment
private let dump = environment["OOIDGET_UI_FRAME_DUMP"]
/// The last frame of another run of this test (the CPU's), to compare with.
private let reference = environment["OOIDGET_UI_FRAME_REFERENCE"]

/// The last frame a window showed (host/patches/09-card-effects): its pixels, and what its effects cost.
struct Frame {
    let width: Int
    let height: Int
    let bytes: [UInt8]
    let readBack: Int
    let filtered: Int
    let shaded: Int
    let redrawn: Int

    init(path: String) throws {
        let data = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
        try #require(data.count > 32)
        func number(at: Int, bytes: Int) -> Int { (0..<bytes).reduce(0) { $0 | Int(data[at + $1]) << (8 * $1) } }
        width = number(at: 0, bytes: 4)
        height = number(at: 4, bytes: 4)
        let end = 8 + width * height * 4
        try #require(data.count == end + 32)
        bytes = data
        readBack = number(at: end, bytes: 8)
        filtered = number(at: end + 8, bytes: 8)
        shaded = number(at: end + 16, bytes: 8)
        redrawn = number(at: end + 24, bytes: 8)
    }

    /// The largest difference of a channel from another frame's, at the place `quantile` of the pixels are within.
    func difference(from other: Frame, quantile: Double) -> Int {
        let pixels = stride(from: 8, to: 8 + width * height * 4, by: 4)
        let found = pixels.map { at in
            (0..<3).map { abs(Int(bytes[at + $0]) - Int(other.bytes[at + $0])) }.max() ?? 0
        }.sorted()
        return found[Int(quantile * Double(found.count - 1))]
    }

    /// The color at a place counted from the middle of the window, where the view is.
    func color(_ x: Int, _ y: Int) -> [Int] {
        let at = 8 + ((height / 2 + y) * width + width / 2 + x) * 4
        return [Int(bytes[at + 2]), Int(bytes[at + 1]), Int(bytes[at])]
    }
}

/// Glass and blur in a real window, whose frames can be on the graphics card: run by tools/gl_glass.sh under a
/// headless compositor, once with the frames on the CPU and once on the card.
@MainActor @Suite(.enabled(if: dump != nil)) struct GlassWindowTests {
    @Test func glassShowsWhatIsUnderItAndWorksOnlyWhereItIs() throws {
        let path = try #require(dump)
        let application = try Driven<Panes>.application()
        let scene = try SceneWindow(
            application, title: "glass", view: Panes(), size: CGSize(width: 200, height: 360), dark: false)
        // Each step waits for the frame that shows the one before: by the clock, a slow machine took the click before
        // the window's own size was painted, and its change was drawn with the whole window. On a machine with every
        // core busy the frame that shows the first change was drawn whole too (14 of 14 runs, with and without
        // `11-display-p3`): the host draws a frame whole when the one before it was not shown whole
        // (`OoWindow::paintChanges`). So the first change is only waited for, and the frame that shows the second,
        // which follows a frame that was shown, is the one held to being drawn in part.
        enum Stage { case sized, changed, changedBack }
        var stage = Stage.sized
        var blue: Frame?
        let step = try application.startTimer(ms: 50, repeats: true) {
            MainActor.assumeIsolated {
                // (no frame yet: nothing to go by. One is written by this thread, so it is never half there)
                guard FileManager.default.fileExists(atPath: path) else { return }
                do {
                    let shown = try Frame(path: path)
                    let click = {
                        #expect(scene.window.sendClick(x: Double(shown.width / 2), y: Double(shown.height / 2 + 140)))
                    }
                    switch stage {
                    case .sized where shown.color(0, -140)[0] < 90:
                        // (the widely blurred square is where the view laid out for the window has it; the square to
                        //  click is 140 below the middle)
                        stage = .changed
                        click()
                    case .changed where shown.color(-50, 45)[2] > 200:
                        // (the pane under the glass turned from green to blue)
                        blue = shown
                        stage = .changedBack
                        click()
                    case .changedBack where shown.color(-50, 45)[2] < 100 && shown.color(-50, 45)[1] > 200:
                        application.quit()
                    default: break
                    }
                } catch { Issue.record(error) }
            }
        }
        // (only so that a frame that never comes ends the test)
        let end = try application.startTimer(ms: 60_000) { application.quit() }
        application.run()
        withExtendedLifetime((step, end)) {}

        let frame = try Frame(path: path)
        let blueFrame = try #require(blue)
        func expect(_ x: Int, _ y: Int, _ color: [Int], _ what: String, in shown: Frame? = nil) {
            let found = (shown ?? blueFrame).color(x, y)
            #expect(zip(found, color).allSatisfy { abs($0 - $1) <= 2 }, "\(what): \(found), not \(color)")
        }
        // (glass over red, worked out in Display P3 as the Mac's screen does it: red there is 0.917, 0.200, 0.139, which
        //  the levels give 1, 0.530, 0.473, and sRGB again 255, 127, 114. In sRGB it was 255, 105, 105.)
        // (in a faded group the red is faded by itself, so the glass is over a paler one and is itself faded over that, as
        //  on the Mac: tango tasks/linux/oracle, h2_fade_glass. The same sum gives 255, 166, 160)
        expect(-50, 0, [255, 166, 160], "in a faded group")
        expect(50, 0, [255, 127, 114], "in a blurred group")
        expect(-50, 45, [123, 123, 255], "over what was drawn just before", in: blueFrame)
        // (the widely blurred square: some of the white above and below it has come in, and gone out to there)
        #expect(frame.color(0, -140)[0] < 90 && frame.color(0, -112)[0] < 235 && frame.color(0, -112)[0] > 140)
        // (the shadow is cast around the glass, not under it, where the glass would show it)
        expect(0, 85, [240, 240, 240], "glass casting a shadow")

        // The last frame, redrawn after one pane's color changed. On the card nothing is read back, its effects are no
        // work for the CPU, and only what changed is drawn again.
        let card = frame.shaded > 0
        print("GlassWindowTests: effects on the \(card ? "card" : "CPU")")
        #expect(frame.readBack == 0)
        if card {
            #expect(frame.filtered == 0)
            #expect(frame.redrawn > 0 && frame.redrawn < frame.width * frame.height / 2, "\(frame.redrawn) redrawn")
        } else {
            #expect(frame.filtered > 0)
        }
        // The whole frame as the CPU draws it, the parts kept from before among it.
        if let reference {
            let expected = try Frame(path: reference)
            try #require(expected.width == frame.width && expected.height == frame.height)
            #expect(frame.difference(from: expected, quantile: 0.995) <= 8)
            #expect(frame.difference(from: expected, quantile: 1) <= 24)
        }
    }
}

/// The same window kept up for OOIDGET_UI_HOLD_MS, for the compositor's picture of it (tools/gpu_present.sh): what reaches
/// a screen from the frames the test above reads back.
@MainActor @Suite(.enabled(if: environment["OOIDGET_UI_HOLD_MS"].flatMap(Int.init) != nil)) struct HeldWindowTests {
    @Test func windowStaysUpForAPicture() throws {
        let milliseconds = try #require(environment["OOIDGET_UI_HOLD_MS"].flatMap(Int.init))
        let application = try Driven<Panes>.application()
        let scene = try SceneWindow(
            application, title: "held", view: Panes(), size: CGSize(width: 200, height: 360), dark: false)
        let end = try application.startTimer(ms: milliseconds) { application.quit() }
        application.run()
        withExtendedLifetime((scene, end)) {}
    }
}
