import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

@MainActor struct WindowChromeTests {
    @Test func theViewLiesUnderThePlacesThatMoveTheWindowAndTheAppsButtons() throws {
        let chrome = WindowChrome(
            bundle: ##"{"components":{"close":{"widget":{"size":[20,20],"layers":[]}}},"tokens":{"a":1}}"##,
            children: [["use": "close", "frame": ["l": 5, "t": 5, "w": 20, "h": 20]]],
            minSize: CGSize(width: 300, height: 200))
        let text = try chrome.bundle(root: "scene", slot: "view", size: CGSize(width: 400, height: 300))
        let whole = try #require(JSON(text: text))
        #expect(whole["tokens"] == ["a": 1])
        #expect(whole["components"]?["close"] != nil)
        let root = try #require(whole["components"]?["scene"]?["widget"])
        #expect(root["layers"] == [["slot": "view"]])
        #expect(root["minSize"] == [300, 200])
        guard case .array(let children)? = root["children"] else {
            Issue.record("no children")
            return
        }
        #expect(children.map { $0["use"]?.string } == ["scene_drag", "close"])
    }

    @Test func aBundleThatIsNoneIsSaid() {
        let chrome = WindowChrome(bundle: "{}", children: [])
        #expect(throws: (any Error).self) {
            try chrome.bundle(root: "scene", slot: "view", size: CGSize(width: 10, height: 10))
        }
    }

    @Test func aHiddenViewKeepsItsRoomAndTakesNoPress() throws {
        var pressed = 0
        let shown = try Driven(
            VStack(spacing: 0) {
                Button("Under") { pressed += 1 }.buttonStyle(.plain).frame(width: 100, height: 40).hidden()
                Text("Below").frame(height: 20)
            }, size: CGSize(width: 100, height: 60))
        #expect(shown.texts == ["Below"])
        shown.host.click(CGPoint(x: 50, y: 20))
        #expect(pressed == 0)
    }
}
