import Foundation
import Testing

@testable import OoidgetAppKit

@MainActor private final class Watcher: NSObject, NSTextViewDelegate, NSTextFieldDelegate {
    var changes = 0
    var ended = 0
    var intercept = false
    func textDidChange(_ notification: Notification) { changes += 1 }
    func controlTextDidChange(_ obj: Notification) { changes += 1 }
    func controlTextDidEndEditing(_ obj: Notification) { ended += 1 }
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        intercept && selector.name == "insertTab:"
    }
}

@MainActor private func key(_ code: UInt16, _ characters: String) -> NSEvent {
    NSEvent(_type: .keyDown, window: nil)._typed(keyCode: code, characters: characters)
}

@MainActor @Suite(.serialized) struct TextViewTests {
    @Test func aTextStorageTellsOnceForTheEditsOfAGroupAndKeepsAttributes() {
        let storage = NSTextStorage(string: "let x = 1")
        var told = 0
        storage._changed = { told += 1 }
        storage.beginEditing()
        storage.setAttributes([.foregroundColor: NSColor.systemRed], range: NSRange(location: 0, length: 3))
        storage.addAttribute(.backgroundColor, value: NSColor.systemYellow, range: NSRange(location: 4, length: 1))
        storage.endEditing()
        #expect(told == 1 && storage.length == 9)
        #expect(storage.attributes(at: 1, effectiveRange: nil)[.foregroundColor] != nil)
        #expect(storage.attributes(at: 5, effectiveRange: nil)[.foregroundColor] == nil)
    }

    @Test func aTextViewTypesDeletesMovesAndKeepsTheLineOfIndentation() {
        let view = NSTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
        let watcher = Watcher()
        view.delegate = watcher
        view.keyDown(with: key(0, "a"))
        view.keyDown(with: key(11, "b"))
        #expect(view.string == "ab" && view.selectedRange() == NSRange(location: 2, length: 0) && watcher.changes == 2)
        view.keyDown(with: key(123, "\u{f702}"))
        view.keyDown(with: key(0, "X"))
        #expect(view.string == "aXb")
        view.keyDown(with: key(51, "\u{7f}"))
        #expect(view.string == "ab")
        view.setSelectedRange(NSRange(location: 2, length: 0))
        view.keyDown(with: key(36, "\r"))
        #expect(view.string == "ab\n" && view.selectedRange().location == 3)
        // (up goes to the line above, at the same place along it)
        view.keyDown(with: key(126, "\u{f700}"))
        #expect(view.selectedRange().location <= 2)
        // (the delegate may take a command: the default does not run)
        watcher.intercept = true
        view.keyDown(with: key(48, "\t"))
        #expect(!view.string.contains("\t"))
        watcher.intercept = false
        view.keyDown(with: key(48, "\t"))
        #expect(view.string.contains("\t"))
    }

    @Test func aPositionInALineStandsWhereItsRunIsDrawn() {
        // (the host's letters are 7 wide, and a one 3)
        _CGText.install(
            width: { text, _, _, _, _ in text.reduce(0) { $0 + ($1 == "1" ? 3 : 7) } }, line: { _, _, _, _ in nil })
        defer { _CGText.install(width: nil, line: nil) }
        let view = NSTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
        view.string = "1100xxxx"
        let font = NSFont.systemFont(ofSize: 13)
        view.font = font
        view.textStorage?.addAttribute(
            .foregroundColor, value: NSColor.systemRed, range: NSRange(location: 0, length: 4))
        let line = NSRange(location: 0, length: 8)
        let first = "1100".size(withAttributes: [.font: font]).width
        #expect(view.offset(of: 4, in: line) == first)
        #expect(view.offset(of: 8, in: line) == first + "xxxx".size(withAttributes: [.font: font]).width)
        // (two ones are 6 of the host's 20, and two of the three gaps are before the zero)
        #expect(abs(view.offset(of: 2, in: line) - (6 + (first - 20) / 3 * 2)) < 0.001)
    }

    @Test func aClickGoesToTheNearestLetter() throws {
        _CGText.install(width: { text, _, _, _, _ in Double(text.count) * 7 }, line: { _, _, _, _ in nil })
        defer { _CGText.install(width: nil, line: nil) }
        let view = NSTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
        view.string = "a👍🏽bc"
        let line = NSRange(location: 0, length: (view.string as NSString).length)
        let inset = view.textContainerInset
        // (the thumb and its colour are four units and one letter)
        for place in [0, 1, 5, 6, 7] {
            for slip in [-1.0, 1] {
                let x = inset.width + view.offset(of: place, in: line) + slip
                #expect(view.position(at: CGPoint(x: x, y: inset.height + 2)) == place)
            }
        }
        #expect(view.position(at: CGPoint(x: 290, y: inset.height + 2)) == 7)
    }

    @Test func insertTextReplacesTheGivenRangeAndSelectionsAreClamped() {
        let view = NSTextView(frame: .zero)
        view.string = "hello"
        view.setSelectedRange(NSRange(location: 99, length: 5))
        #expect(view.selectedRange() == NSRange(location: 5, length: 0))
        view.insertText("J", replacementRange: NSRange(location: 0, length: 1))
        #expect(view.string == "Jello")
        view.isEditable = false
        view.insertText("no", replacementRange: NSRange(location: 0, length: 0))
        #expect(view.string == "Jello")
    }

    @Test func aFieldEditsItsTextTellsItsDelegateAndSendsItsActionOnReturn() {
        final class Receiver: NSObject { var sent = 0 }
        let field = NSTextField(string: "hi")
        let watcher = Watcher()
        field.delegate = watcher
        #expect(field.stringValue == "hi")
        field.keyDown(with: key(0, "!"))
        #expect(field.stringValue == "hi!" || field.stringValue == "!hi")
        #expect(watcher.changes >= 1)
        field.keyDown(with: key(36, "\r"))
        #expect(watcher.ended == 1)
        let label = NSTextField(labelWithString: "Name")
        label.keyDown(with: key(0, "x"))
        #expect(label.stringValue == "Name" && !label.isEditable)
        #expect(label.intrinsicContentSize.width > 0)
    }

    @Test func aScrollViewHoldsADocumentAndScrollsItWithinItsBounds() {
        let scroll = NSTextView.scrollableTextView()
        scroll.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
        let text = scroll.documentView as? NSTextView
        text?.string = (0..<20).map { "line \($0)" }.joined(separator: "\n")
        scroll.layoutSubtreeIfNeeded()
        #expect((text?.frame.height ?? 0) > 50 && text?.frame.width == 200)
        let wheel = NSEvent(_type: .scrollWheel, window: nil)._scrolled(x: 0, y: -30)
        scroll.scrollWheel(with: wheel)
        scroll.layoutSubtreeIfNeeded()
        #expect(text?.frame.minY == -30 && text?.enclosingScrollView === scroll)
    }
}
