import Foundation
import OoidgetUTType
import Testing

@testable import OoidgetAppKit
@testable import OoidgetCoreGraphics
@testable import OoidgetQuartzCore

private final class Target: NSObject, SelectorDispatching, NSMenuItemValidation {
    var heard: [String] = []
    var allows = true
    func _perform(_ selector: Selector, with argument: Any?) -> Bool {
        guard selector.name == "go:" else { return false }
        heard.append((argument as? NSMenuItem)?.title ?? "?")
        return true
    }
    func _responds(to selector: Selector) -> Bool { selector.name == "go:" }
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool { allows }
}

@MainActor @Suite(.serialized) struct ValueTypeTests {
    // MARK: Fonts

    @Test func theSystemFontHasTheMacsMetrics() {
        // (tasks/mac/r6/fonts.json: SF Pro regular at 13 pt)
        let font = NSFont.systemFont(ofSize: 13)
        #expect(abs(font.ascender - 12.568) < 0.01 && abs(font.descender + 2.742) < 0.01)
        #expect(abs(font.capHeight - 9.16) < 0.01 && abs(font.xHeight - 6.843) < 0.01)
        #expect(font.defaultLineHeight == 16)
        #expect(NSFont.systemFont(ofSize: 8).defaultLineHeight == 10)
        #expect(NSFont.systemFont(ofSize: 12).defaultLineHeight == 15)
        #expect(NSFont.systemFont(ofSize: 22).defaultLineHeight == 26)
        #expect(NSFont.systemFont(ofSize: 13, weight: .semibold)._weight == 600)
        #expect(NSFont.monospacedSystemFont(ofSize: 11, weight: .regular).isMonospaced)
        #expect(NSFont.systemFont(ofSize: 13) == NSFont.systemFont(ofSize: 13))
        #expect(NSFont.systemFont(ofSize: 13) != NSFont.boldSystemFont(ofSize: 13))
        #expect(NSFont.systemFontSize(for: .small) == 11)
    }

    @Test func aStringIsMeasuredInItsFontAsTheHostSetsText() {
        _CGText.install(width: { text, _, _, _, _ in Double(text.count) * 7 }, line: { _, _, _, _ in nil })
        defer { _CGText.install(width: nil, line: nil) }
        let font = NSFont.systemFont(ofSize: 13)
        let size = ("Hello" as NSString).size(withAttributes: [.font: font])
        #expect(size.width == 35 && size.height == 16)
        #expect(("a\nbcd" as NSString).size(withAttributes: [.font: font]) == CGSize(width: 21, height: 32))
        // (without the host: a guess, not a trap)
        _CGText.install(width: nil, line: nil)
        #expect(("Hello" as NSString).size(withAttributes: nil).width > 0)
    }

    // MARK: Menus

    @Test func aMenuItemSendsItsActionToItsTargetAndAMenuEnablesItemsBySayingSo() {
        let target = Target()
        let menu = NSMenu(title: "Edit")
        let item = menu.addItem(withTitle: "Go", action: Selector("go:"), keyEquivalent: "g")
        item.target = target
        menu.addItem(.separator())
        let orphan = menu.addItem(withTitle: "Nowhere", action: Selector("nowhere:"), keyEquivalent: "")
        orphan.target = target
        #expect(menu.items.count == 3 && menu.items[1].isSeparatorItem && item.menu === menu)
        menu.update()
        #expect(item.isEnabled)
        target.allows = false
        menu.update()
        #expect(!item.isEnabled)
        // (an item that is disabled sends nothing)
        item._perform()
        #expect(target.heard.isEmpty)
        target.allows = true
        menu.update()
        item._perform()
        #expect(target.heard == ["Go"])
        // (autoenabling off leaves the flags as set)
        menu.autoenablesItems = false
        item.isEnabled = true
        target.allows = false
        menu.update()
        #expect(item.isEnabled)
        menu.removeItem(item)
        #expect(item.menu == nil && menu.items.count == 2)
    }

    @Test func aMenuIsShownByWhateverShowsMenusAndTheChoiceIsSent() {
        let target = Target()
        let menu = NSMenu()
        let item = menu.addItem(withTitle: "Pick", action: Selector("go:"), keyEquivalent: "")
        item.target = target
        #expect(!menu.popUp(positioning: nil, at: .zero, in: nil))
        _Desktop.popUp = { menu, _, _ in menu.items.first }
        defer { _Desktop.popUp = nil }
        #expect(menu.popUp(positioning: nil, at: .zero, in: nil))
        #expect(target.heard == ["Pick"])
    }

    // MARK: Alerts and panels

    @Test func anAlertAnswersWithItsLastButtonUnlessSomethingShowsIt() {
        let alert = NSAlert()
        alert.messageText = "Allow?"
        alert.addButton(withTitle: "Allow")
        alert.addButton(withTitle: "Don’t Allow")
        #expect(alert.buttons.map(\.title) == ["Allow", "Don’t Allow"] && alert.buttons[0].keyEquivalent == "\r")
        #expect(alert.runModal() == .alertSecondButtonReturn)
        let single = NSAlert()
        single.addButton(withTitle: "OK")
        #expect(single.runModal() == .alertFirstButtonReturn)
        _Desktop.runAlert = { _ in .alertFirstButtonReturn }
        defer { _Desktop.runAlert = nil }
        #expect(alert.runModal() == .alertFirstButtonReturn)
    }

    @Test func aFilePanelIsCancelledUnlessSomethingShowsItAndAnswersWithWhatWasChosen() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        #expect(panel.runModal() == .cancel && panel.url == nil)
        _Desktop.runFilePanel = { panel in [URL(fileURLWithPath: "/tmp/a.png"), URL(fileURLWithPath: "/tmp/b.png")] }
        defer { _Desktop.runFilePanel = nil }
        #expect(panel.runModal() == .OK)
        #expect(panel.url?.lastPathComponent == "a.png" && panel.urls.count == 2)
    }

    @Test func theColourPanelSendsAPickedColourToItsAction() {
        let target = Target()
        let panel = NSColorPanel.shared
        panel.setTarget(target)
        panel.setAction(Selector("go:"))
        defer {
            panel.setTarget(nil)
            panel.setAction(nil)
        }
        panel._pick(NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        // (the action is `go:` of the target, which names its argument's title: the panel is no menu item)
        #expect(target.heard == ["?"])
    }

    // MARK: Observation

    @Test func anObserverIsToldOfWhatItsObjectSaysChangedUntilItIsInvalidated() {
        final class Thing: NSObject {
            var value = 1
        }
        let thing = Thing()
        var seen: [Int] = []
        let observation = thing.observe(\.value, options: [.new, .initial]) { _, change in
            seen.append(change.newValue ?? -1)
        }
        #expect(seen == [1])
        thing.value = 2
        thing._notify(\.value)
        #expect(seen == [1, 2])
        observation.invalidate()
        thing.value = 3
        thing._notify(\.value)
        #expect(seen == [1, 2])
    }

    // MARK: Pasteboard

    @Test func thePasteboardKeepsWhatIsPutOnItByKind() {
        let board = NSPasteboard()
        let kind = NSPasteboard.PasteboardType("com.tango.fragment")
        #expect(board.types == nil)
        board.clearContents()
        board.setData(Data([1, 2, 3]), forType: kind)
        board.setString("hello", forType: .string)
        #expect(board.data(forType: kind) == Data([1, 2, 3]) && board.string(forType: .string) == "hello")
        #expect(board.availableType(from: [.png, kind]) == kind)
        #expect(board.changeCount == 1)
        board.clearContents()
        #expect(board.data(forType: kind) == nil && board.changeCount == 2)
        board.writeObjects([URL(fileURLWithPath: "/tmp/x.txt") as NSURL])
        let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        #expect(urls?.first?.path == "/tmp/x.txt")
    }

    // MARK: File kinds

    @Test func fileKindsAreByTheirExtensionAndConformTheirParents() {
        #expect(UTType(filenameExtension: "mov") == .quickTimeMovie)
        #expect(UTType.quickTimeMovie.conforms(to: .movie) && UTType.movie.conforms(to: .audiovisualContent))
        #expect(UTType.png.conforms(to: .image) && !UTType.png.conforms(to: .movie))
        #expect(UTType.png.preferredFilenameExtension == "png" && UTType.jpeg._extensions == ["jpg", "jpeg"])
        #expect(UTType(filenameExtension: "nothing") == nil)
        #expect(UTType(filenameExtension: "png", conformingTo: .movie) == nil)
        #expect(UTType(mimeType: "image/jpeg") == .jpeg)
        #expect(UTType(exportedAs: "com.tango.x", conformingTo: .json).conforms(to: .text))
    }

    // MARK: Gradient and cursor

    @Test func aGradientFillsItsRectAlongItsAngle() throws {
        let context = CGContext()
        let before = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        defer { NSGraphicsContext.current = before }
        let gradient = try #require(
            NSGradient(
                starting: NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1),
                ending: NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)))
        gradient.draw(in: CGRect(x: 0, y: 0, width: 100, height: 40), angle: 0)
        guard
            case .fill(_, .linear(let from, let to, 2))? = Drawn.read(context.painter.bytes).first(where: {
                if case .fill = $0 { true } else { false }
            })
        else {
            Issue.record("no linear fill")
            return
        }
        #expect(from == CGPoint(x: 0, y: 20) && to == CGPoint(x: 100, y: 20))
    }

    @Test func aCursorIsSetThroughTheHostAndPopsBack() {
        var set: [String] = []
        _Desktop.setCursor = { set.append($0._name) }
        defer { _Desktop.setCursor = nil }
        NSCursor.openHand.set()
        NSCursor.closedHand.push()
        NSCursor.pop()
        #expect(set == ["openHand", "closedHand", "arrow"])
        #expect(NSCursor.frameResize(position: .topLeft, directions: .all)._name == "resizeNWSE")
    }
}
