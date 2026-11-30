import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

/// What an app's tests and pictures rest on: snapshots, and input through the host's driver.
@Suite struct HarnessTests {
    @Test func snapshotsDrawEachScreenWithItsOverrides() throws {
        try host.with { app, _ in
            let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
            let screen = FakeScreen(text: "own")
            let shots = [
                ScreenSnapshot("page", screen, [], (200, 100), ["text": "over"]),
                ScreenSnapshot("other", FakeScreen("other"), [], (40, 20)),
            ]
            #expect(shots[0].state["text"] == "over" && shots[0].state["count"] == 0 && screen.text == "own")
            let files = try app.snapshots(
                shots, bundle: testBundle.text, to: folder.url.appendingPathComponent("shots"))
            #expect(files.map(\.lastPathComponent) == ["page.png", "other.png"])
            let page = try StoredPNG(contentsOf: files[0])
            #expect(page.width == 200 && page.height == 100 && page.rgb(100, 50) == 0xFF00FF)
            let other = try StoredPNG(contentsOf: files[1])
            #expect(other.rgb(20, 10) == 0x00FF00)
        }
    }

    @Test func theDriverGivesAScreenInput() throws {
        let folder = try TemporaryFolder(prefix: "ooidget-swift-tests")
        try Data(testBundle.text.utf8).write(to: folder.url.appendingPathComponent("demo.bundle.json"))
        var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "demo"))
        drive.open("page", 200, 100, state: ["text": "salt"])
        drive.draw()
        drive.click(100, 50)
        drive.picture("after")
        drive.observe("after")
        let seen = try #require(try drive.run()["after"])
        #expect(seen.root == "page" && seen.state["text"] == "salt")
        #expect(seen.commands == ["greet {\"text\":\"salt\"}"])
        #expect(try drive.png("after").rgb(100, 50) == 0xFF00FF)
    }
}
