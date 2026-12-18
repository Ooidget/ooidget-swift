import Combine
import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

@MainActor private final class Found: ObservableObject {
    @Published var model = false
}

/// The shape of a launch window that gains a panel once something is found after it opened: a header 10 points under
/// the top, a strip at the bottom, and a height that depends on what was found.
private struct Launch: View {
    @ObservedObject var found: Found
    var body: some View {
        VStack(spacing: 0) {
            Color.red.frame(height: 33).padding(.top, 10)
            Color.clear
            if found.model { Color.clear.frame(height: 122) }
            Color.blue.frame(height: 20)
        }
        .frame(width: 400, height: found.model ? 700 : 578)
    }
}

/// Content that is always 10 points more than the window it is given.
private struct GrowsWithItsWindow: View {
    @State private var seen = 100.0
    var body: some View {
        ZStack {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size.height, initial: true) { seen = proxy.size.height }
            }
            Color.clear.frame(width: 100, height: seen + 10)
        }
    }
}

@MainActor @Suite struct ContentSizeTests {
    private let opened = CGSize(width: 400, height: 578)

    private func scene<V: View>(_ view: V, size: CGSize) throws -> SceneWindow<V> {
        try SceneWindow(headless: try Driven<Text>.application(), view: view, size: size)
    }

    /// The host's picture of its window: the last list sent, at the window's size. (A window never shown is never
    /// painted, so it does not tell its view a new size as one on screen does.)
    private func picture(_ window: OoidgetKit.Window) throws -> StoredPNG {
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        let file = folder.url.appendingPathComponent("window.png")
        try window.writeSnapshot(to: file.path, scale: 1)
        return try StoredPNG(contentsOf: file)
    }

    /// Refreshes until `done`: a change reaches the view a turn later.
    private func refresh<V: View>(_ scene: SceneWindow<V>, until done: () throws -> Bool) async throws {
        for _ in 0..<50 where try !done() {
            try await Task.sleep(for: .milliseconds(20))
            try scene.refresh()
        }
    }

    @Test func aContentSizedWindowGrowsAndShrinksWithAFrameLaidOutForItsSize() async throws {
        let found = Found()
        let scene = try scene(Launch(found: found), size: opened)
        scene.sizeToContent()

        for (model, height) in [(true, 700), (false, 578)] {
            found.model = model
            try await refresh(scene) { try picture(scene.window).height == height }
            // (no refresh since the one that resized: this is the frame it sent)
            let sent = try picture(scene.window)
            #expect(sent.width == 400 && sent.height == height)
            #expect(sent.rgb(200, 11) == sent.rgb(200, 41) && sent.rgb(200, 11) != sent.rgb(200, 8))
            #expect(sent.rgb(200, height - 2) == sent.rgb(200, height - 19))
            #expect(sent.rgb(200, height - 2) != sent.rgb(200, height - 23))
        }
        scene.window.close()
    }

    /// As on the Mac, where `.contentSize` takes the sizing border away: the person cannot resize the window, on Wayland
    /// it is held at its size (a tiling compositor floats it), and the limits move with the size when the content's does.
    @Test func aContentSizedWindowIsNotResizableByThePersonThroughItsChanges() async throws {
        let found = Found()
        let sized = try scene(Launch(found: found), size: opened)
        let free = try scene(Launch(found: found), size: opened)
        #expect(sized.window.isResizable && free.window.isResizable)
        sized.sizeToContent()
        #expect(!sized.window.isResizable)
        #expect(free.window.isResizable)

        found.model = true
        try await refresh(sized) { try picture(sized.window).height == 700 }
        #expect(try picture(sized.window).height == 700)
        #expect(!sized.window.isResizable)
        sized.window.close()
        free.window.close()
    }

    /// As a compositor that gives the window a size of its own: the host has it, and no slot report has said so yet.
    @Test func aFrameIsLaidOutForTheHostsSizeBeforeItsSlotsSayIt() throws {
        let found = Found()
        found.model = true
        let scene = try scene(Launch(found: found), size: opened)
        #expect(scene.window.resize(width: 640, height: 720))
        try scene.refresh()
        let sent = try picture(scene.window)
        #expect(sent.width == 640 && sent.height == 720)
        // (400 by 700 in the middle: the header's 33 rows begin 20 down and 120 in)
        #expect(sent.rgb(320, 21) == sent.rgb(320, 51) && sent.rgb(320, 21) != sent.rgb(320, 18))
        #expect(sent.rgb(121, 30) == sent.rgb(320, 30) && sent.rgb(118, 30) != sent.rgb(320, 30))
        scene.window.close()
    }

    /// Grown to its content, then given its first size back by the compositor, again before any slot report.
    @Test func aFrameIsLaidOutForTheSizeTheHostGoesBackTo() async throws {
        let found = Found()
        let scene = try scene(Launch(found: found), size: opened)
        scene.sizeToContent()
        found.model = true
        try await refresh(scene) { try picture(scene.window).height == 700 }
        #expect(scene.window.resize(width: 400, height: 578))
        try scene.refresh()
        let sent = try picture(scene.window)
        // (700 centred in 578: the header is off the top, and was at its row 11 in the frame of 700)
        #expect(sent.height == 578 && sent.rgb(200, 11) == sent.rgb(200, 8))
        scene.window.close()
    }

    @Test func anIdleWindowIsNotResized() throws {
        let scene = try scene(Launch(found: Found()), size: opened)
        scene.sizeToContent()
        for _ in 0..<3 { try scene.refresh() }
        #expect(scene.resizesAsked == 0)
        scene.window.close()
    }

    @Test func contentThatTakesAnySizeKeepsTheWindowsOwn() throws {
        let scene = try scene(Color.clear, size: opened)
        scene.sizeToContent()
        try scene.refresh()
        #expect(scene.resizesAsked == 0)
        #expect(scene.view.fittingSize(Proposal(CGSize(width: 900, height: 640))) == CGSize(width: 900, height: 640))
        scene.window.close()
    }

    @Test func contentThatGrowsWithItsWindowStopsBeingFollowed() async throws {
        let scene = try scene(GrowsWithItsWindow(), size: CGSize(width: 100, height: 100))
        scene.sizeToContent()
        for _ in 0..<30 {
            try await Task.sleep(for: .milliseconds(5))
            try scene.refresh()
        }
        #expect(scene.resizesAsked == 8)
        scene.window.close()
    }

    @Test func aWindowNotSizedByItsContentKeepsItsSize() async throws {
        let found = Found()
        let scene = try scene(Launch(found: found), size: opened)
        // (the header's row of the frame sent: in the taller state, centred in the old height, it is off the top)
        let before = try picture(scene.window).rgb(200, 11)
        found.model = true
        try await refresh(scene) { try picture(scene.window).rgb(200, 11) != before }
        let sent = try picture(scene.window)
        #expect(sent.rgb(200, 11) != before)
        #expect(sent.width == 400 && sent.height == 578)
        scene.window.close()
    }
}
