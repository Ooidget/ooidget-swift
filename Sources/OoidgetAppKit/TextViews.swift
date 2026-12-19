public import Foundation
import OoidgetCoreGraphics

// Text that is edited: a text view with a text storage, a field that is a one-line text view's with a delegate of its
// own, and a scroll view to hold one. Lines are cut at newlines only (no wrapping); indices are UTF-16 units, as
// AppKit's. Not here: undo, spelling, the find bar, input methods, drag and drop of text, rulers.

// MARK: Storage

/// The attributed text a text view shows. Edits between `beginEditing` and `endEditing` tell the views once.
@MainActor open class NSTextStorage: NSObject {
    private let backing = NSMutableAttributedString(string: "")
    private var depth = 0
    private var dirty = false
    /// Told after an edit that changed the characters or the attributes.
    package var _changed: (() -> Void)?

    public override init() { super.init() }
    public convenience init(string: String) {
        self.init()
        backing.replaceCharacters(in: NSRange(location: 0, length: 0), with: string)
    }

    open var string: String { backing.string }
    open var length: Int { backing.length }
    open var attributedString: NSAttributedString { NSAttributedString(attributedString: backing) }

    open func attributes(at index: Int, effectiveRange range: NSRangePointer?) -> [NSAttributedString.Key: Any] {
        backing.attributes(at: index, effectiveRange: range)
    }
    open func attributedSubstring(from range: NSRange) -> NSAttributedString {
        backing.attributedSubstring(from: range)
    }

    open func beginEditing() { depth += 1 }
    open func endEditing() {
        depth = max(0, depth - 1)
        if depth == 0, dirty {
            dirty = false
            _changed?()
        }
    }
    private func edited() {
        if depth > 0 { dirty = true } else { _changed?() }
    }

    open func replaceCharacters(in range: NSRange, with string: String) {
        backing.replaceCharacters(in: range, with: string)
        edited()
    }
    open func setAttributedString(_ attributed: NSAttributedString) {
        backing.setAttributedString(attributed)
        edited()
    }
    open func addAttribute(_ name: NSAttributedString.Key, value: Any, range: NSRange) {
        guard range.length > 0, NSMaxRange(range) <= length else { return }
        backing.addAttribute(name, value: value, range: range)
        edited()
    }
    open func setAttributes(_ attributes: [NSAttributedString.Key: Any]?, range: NSRange) {
        guard NSMaxRange(range) <= length else { return }
        backing.setAttributes(attributes, range: range)
        edited()
    }
}

/// Where lines sit in their boxes.
@MainActor open class NSLayoutManager: NSObject {
    open func defaultBaselineOffset(for font: NSFont) -> CGFloat { font.ascender }
    open func defaultLineHeight(for font: NSFont) -> CGFloat { font.defaultLineHeight }
}

// MARK: The editing text view

@MainActor public protocol NSTextViewDelegate: AnyObject {
    func textDidChange(_ notification: Notification)
    func textViewDidChangeSelection(_ notification: Notification)
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool
}
extension NSTextViewDelegate {
    public func textDidChange(_ notification: Notification) {}
    public func textViewDidChangeSelection(_ notification: Notification) {}
    public func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool { false }
}

@MainActor open class NSTextView: NSView {
    public static let didChangeNotification = Notification.Name("NSTextDidChangeNotification")
    public static let didChangeSelectionNotification = Notification.Name("NSTextViewDidChangeSelectionNotification")

    open weak var delegate: (any NSTextViewDelegate)?
    open private(set) var textStorage: NSTextStorage?
    open private(set) var layoutManager: NSLayoutManager? = NSLayoutManager()

    open var isEditable = true
    open var isSelectable = true
    open var isRichText = true
    open var allowsUndo = false
    open var usesFindBar = false
    open var isIncrementalSearchingEnabled = false
    open var drawsBackground = true
    open var backgroundColor = NSColor.textBackgroundColor
    open var textColor: NSColor? = nil
    open var textContainerInset = CGSize.zero
    open var isAutomaticQuoteSubstitutionEnabled = true
    open var isAutomaticDashSubstitutionEnabled = true
    open var isAutomaticTextReplacementEnabled = true
    open var isAutomaticSpellingCorrectionEnabled = true
    open var isContinuousSpellCheckingEnabled = true
    open var isGrammarCheckingEnabled = false
    open var isAutomaticTextCompletionEnabled = true
    open var isAutomaticLinkDetectionEnabled = false
    open var isFieldEditor = false
    /// What a character typed gets: the font and colour the text view has.
    open var typingAttributes: [NSAttributedString.Key: Any] = [:]

    private var selection = NSRange(location: 0, length: 0)
    /// Set by a field that draws its editor: whether the field has the focus.
    package var _forceFocus: Bool?
    private var anchor = 0
    /// The text field this edits for, if it is a field's editor: it tells the field of changes.
    package var _fieldChanged: (() -> Void)?

    public override init(frame: CGRect) {
        textStorage = NSTextStorage()
        super.init(frame: frame)
        textStorage?._changed = { [weak self] in self?.storageChanged() }
    }
    public convenience init() { self.init(frame: .zero) }
    public required init?(coder: NSCoder) { nil }

    open override var isFlipped: Bool { true }
    open override var acceptsFirstResponder: Bool { isSelectable || isEditable }
    open override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }
    open override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }

    /// A text view inside a scroll view that follows its width, as AppKit makes one.
    open class func scrollableTextView() -> NSScrollView {
        let scroll = NSScrollView(frame: .zero)
        let text = NSTextView(frame: CGRect(x: 0, y: 0, width: 0, height: 0))
        scroll.documentView = text
        scroll.hasVerticalScroller = true
        return scroll
    }

    // MARK: Contents

    open var string: String {
        get { textStorage?.string ?? "" }
        set {
            guard let textStorage else { return }
            textStorage.replaceCharacters(in: NSRange(location: 0, length: textStorage.length), with: newValue)
            selection = NSRange(location: min(selection.location, length), length: 0)
            anchor = selection.location
        }
    }
    open var font: NSFont? {
        didSet {
            guard let font, let textStorage else { return }
            textStorage.setAttributes([.font: font], range: NSRange(location: 0, length: textStorage.length))
            needsDisplay = true
        }
    }
    private var length: Int { textStorage?.length ?? 0 }
    private var nsString: NSString { string as NSString }
    private var baseFont: NSFont { font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize) }

    open func selectedRange() -> NSRange { selection }
    open func setSelectedRange(_ range: NSRange) {
        let at = min(max(range.location, 0), length)
        selection = NSRange(location: at, length: min(max(range.length, 0), length - at))
        anchor = selection.location
        selectionChanged()
    }
    open override func selectAll(_ sender: Any?) {
        selection = NSRange(location: 0, length: length)
        anchor = 0
        selectionChanged()
    }

    private func storageChanged() {
        needsDisplay = true
        let note = Notification(name: Self.didChangeNotification, object: self)
        delegate?.textDidChange(note)
        _fieldChanged?()
    }
    private func selectionChanged() {
        needsDisplay = true
        delegate?.textViewDidChangeSelection(Notification(name: Self.didChangeSelectionNotification, object: self))
        scrollRangeToVisible(selection)
    }

    /// Text in place of a range (the selection when none is given), the attributes the typing ones say.
    open func insertText(_ insertString: Any, replacementRange: NSRange) {
        guard isEditable, let textStorage else { return }
        let text = (insertString as? NSAttributedString)?.string ?? (insertString as? String) ?? "\(insertString)"
        let range = replacementRange.location == NSNotFound ? selection : replacementRange
        let clamped = NSRange(
            location: min(max(range.location, 0), length), length: min(range.length, max(0, length - range.location)))
        textStorage.replaceCharacters(in: clamped, with: text)
        let after = clamped.location + (text as NSString).length
        if !typingAttributes.isEmpty {
            textStorage.setAttributes(
                typingAttributes, range: NSRange(location: clamped.location, length: after - clamped.location))
        }
        selection = NSRange(location: after, length: 0)
        anchor = after
        selectionChanged()
    }
    open func insertText(_ insertString: Any) {
        insertText(insertString, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    // MARK: Lines

    /// The ranges of the lines, without their newlines.
    private var lines: [NSRange] {
        let text = nsString
        var found: [NSRange] = []
        var start = 0
        for index in 0..<text.length where text.character(at: index) == 10 {
            found.append(NSRange(location: start, length: index - start))
            start = index + 1
        }
        found.append(NSRange(location: start, length: text.length - start))
        return found
    }
    private func lineIndex(of position: Int, in lines: [NSRange]) -> Int {
        lines.lastIndex { $0.location <= position } ?? 0
    }
    private var lineHeight: CGFloat { baseFont.defaultLineHeight }
    /// The height the text takes: what a scroll view sizes its document to.
    package var _contentHeight: CGFloat { CGFloat(lines.count) * lineHeight + 2 * textContainerInset.height }

    /// Where a position in a line stands, from the line's start: every run of attributes is set by itself.
    func offset(of position: Int, in line: NSRange) -> CGFloat {
        guard position > line.location, let storage = textStorage else { return 0 }
        let plain = baseFont
        let words = storage.attributedSubstring(from: line)
        let (text, end) = (words.string as NSString, position - line.location)
        var offset: CGFloat = 0
        words.enumerateAttributes(in: NSRange(location: 0, length: line.length), options: []) { attributes, range, _ in
            guard range.location < end else { return }
            let face = (attributes[.font] as? NSFont) ?? plain
            let run = text.substring(with: range)
            let start = NSRange(location: range.location, length: min(end, NSMaxRange(range)) - range.location)
            let within =
                start.length < range.length
                ? face._offset(after: text.substring(with: start), in: run, face.pointSize).map { CGFloat($0) } : nil
            offset += within ?? text.substring(with: start).size(withAttributes: [.font: face]).width
        }
        return offset
    }
    private func point(of position: Int) -> CGPoint {
        let all = lines
        let row = lineIndex(of: position, in: all)
        let line = all[row]
        return CGPoint(
            x: textContainerInset.width + offset(of: min(position, NSMaxRange(line)), in: line),
            y: textContainerInset.height + CGFloat(row) * lineHeight)
    }
    func position(at point: CGPoint) -> Int {
        let all = lines
        let row = min(max(Int((point.y - textContainerInset.height) / lineHeight), 0), all.count - 1)
        let line = all[row]
        let target = point.x - textContainerInset.width
        var ends = [line.location]
        while let last = ends.last, last < NSMaxRange(line) {
            ends.append(NSMaxRange(nsString.rangeOfComposedCharacterSequence(at: last)))
        }
        // (the first place at or past the point, or the one before it where that is as near)
        var (low, high) = (0, ends.count - 1)
        while low < high {
            let middle = (low + high) / 2
            if offset(of: ends[middle], in: line) < target { low = middle + 1 } else { high = middle }
        }
        guard low > 0 else { return ends[0] }
        let (before, after) = (offset(of: ends[low - 1], in: line), offset(of: ends[low], in: line))
        return abs(before - target) <= abs(after - target) ? ends[low - 1] : ends[low]
    }

    // MARK: Drawing

    open override func draw(_ dirtyRect: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        if drawsBackground {
            context.setFillColor(backgroundColor.cgColor)
            context.fill(bounds)
        }
        let text = nsString
        let defaults = baseFont
        let ink = textColor ?? NSColor.labelColor
        let focused = _forceFocus ?? (window?.firstResponder === self)
        for (row, line) in lines.enumerated() {
            let top = textContainerInset.height + CGFloat(row) * lineHeight
            if top > bounds.maxY || top + lineHeight < bounds.minY { continue }
            // (a selection's part of this line, drawn before its words)
            let shown = NSIntersectionRange(selection, NSRange(location: line.location, length: line.length + 1))
            if shown.length > 0, focused {
                let before = offset(of: max(line.location, shown.location), in: line)
                let after = offset(of: min(NSMaxRange(shown), NSMaxRange(line)), in: line)
                let inside = after - before + (NSMaxRange(shown) > NSMaxRange(line) ? 4 : 0)
                context.setFillColor(NSColor.controlAccentColor.withAlphaComponent(0.3).cgColor)
                context.fill(CGRect(x: textContainerInset.width + before, y: top, width: inside, height: lineHeight))
            }
            var x = textContainerInset.width
            if line.length > 0, let storage = textStorage {
                storage.attributedString.enumerateAttributes(in: line, options: []) { attributes, range, _ in
                    let run = text.substring(with: range)
                    let face = (attributes[.font] as? NSFont) ?? defaults
                    let color = (attributes[.foregroundColor] as? NSColor) ?? ink
                    let advance = run.size(withAttributes: [.font: face]).width
                    if let back = attributes[.backgroundColor] as? NSColor {
                        context.setFillColor(back.cgColor)
                        context.fill(CGRect(x: x, y: top, width: advance, height: lineHeight))
                    }
                    context.drawText(
                        run, at: CGPoint(x: x, y: top + face.ascender), font: face, pointSize: face.pointSize,
                        color._resolve(.currentDrawing))
                    x += advance
                }
            }
        }
        if focused, isEditable, selection.length == 0 {
            let at = point(of: selection.location)
            context.setFillColor(NSColor.controlAccentColor.cgColor)
            context.fill(CGRect(x: at.x, y: at.y, width: 1, height: lineHeight))
        }
    }

    // MARK: Pointer

    open override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let at = position(at: convert(event.locationInWindow, from: nil))
        anchor = at
        selection = NSRange(location: at, length: 0)
        selectionChanged()
    }
    open override func mouseDragged(with event: NSEvent) {
        let at = position(at: convert(event.locationInWindow, from: nil))
        selection = NSRange(location: min(anchor, at), length: abs(at - anchor))
        selectionChanged()
    }

    // MARK: Keys

    open override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags
        if flags.contains(.command), let key = event.charactersIgnoringModifiers {
            switch key {
            case "a": return selectAll(nil)
            case "c": return copy(nil)
            case "x": return cut(nil)
            case "v": return paste(nil)
            default: break
            }
        }
        let commands: [UInt16: String] = [
            51: "deleteBackward:", 117: "deleteForward:", 123: "moveLeft:", 124: "moveRight:", 125: "moveDown:",
            126: "moveUp:", 36: "insertNewline:", 76: "insertNewline:",
            48: flags.contains(.shift) ? "insertBacktab:" : "insertTab:",
            53: "cancelOperation:", 115: "moveToBeginningOfLine:", 119: "moveToEndOfLine:",
        ]
        if let name = commands[event.keyCode] {
            doCommand(by: Selector(name))
            return
        }
        guard !flags.contains(.command), !flags.contains(.control), let typed = event.characters, !typed.isEmpty,
            typed.unicodeScalars.allSatisfy({ !(0xf700...0xf8ff).contains($0.value) && $0.value >= 32 })
        else { return }
        insertText(typed)
    }

    open override func doCommand(by selector: Selector) {
        if delegate?.textView(self, doCommandBy: selector) == true { return }
        switch selector.name {
        case "insertNewline:": insertText("\n")
        case "insertTab:": insertText("\t")
        case "deleteBackward:": remove(backward: true)
        case "deleteForward:": remove(backward: false)
        case "moveLeft:": move(by: -1, extend: false)
        case "moveRight:": move(by: 1, extend: false)
        case "moveUp:": moveLine(-1)
        case "moveDown:": moveLine(1)
        case "moveToBeginningOfLine:": setCaret(lines[lineIndex(of: selection.location, in: lines)].location)
        case "moveToEndOfLine:": setCaret(NSMaxRange(lines[lineIndex(of: selection.location, in: lines)]))
        default: super.doCommand(by: selector)
        }
    }
    open override func insertNewline(_ sender: Any?) { insertText("\n") }
    open override func insertTab(_ sender: Any?) { insertText("\t") }
    open override func deleteBackward(_ sender: Any?) { remove(backward: true) }
    open override func deleteForward(_ sender: Any?) { remove(backward: false) }

    private func setCaret(_ at: Int) {
        selection = NSRange(location: min(max(at, 0), length), length: 0)
        anchor = selection.location
        selectionChanged()
    }
    private func move(by step: Int, extend: Bool) {
        if selection.length > 0 {
            return setCaret(step < 0 ? selection.location : NSMaxRange(selection))
        }
        let at = selection.location
        if step < 0, at > 0 { setCaret(nsString.rangeOfComposedCharacterSequence(at: at - 1).location) }
        if step > 0, at < length { setCaret(NSMaxRange(nsString.rangeOfComposedCharacterSequence(at: at))) }
    }
    private func moveLine(_ step: Int) {
        let from = point(of: selection.location)
        setCaret(position(at: CGPoint(x: from.x, y: from.y + (CGFloat(step) + 0.5) * lineHeight)))
    }
    private func remove(backward: Bool) {
        guard isEditable else { return }
        var range = selection
        if range.length == 0 {
            if backward, range.location > 0 {
                range = nsString.rangeOfComposedCharacterSequence(at: range.location - 1)
            } else if !backward, range.location < length {
                range = nsString.rangeOfComposedCharacterSequence(at: range.location)
            } else {
                return
            }
        }
        insertText("", replacementRange: range)
    }

    open func copy(_ sender: Any?) {
        guard selection.length > 0 else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(nsString.substring(with: selection), forType: .string)
    }
    open func cut(_ sender: Any?) {
        copy(sender)
        if isEditable, selection.length > 0 { insertText("", replacementRange: selection) }
    }
    open func paste(_ sender: Any?) {
        if let text = NSPasteboard.general.string(forType: .string) { insertText(text) }
    }

    /// Scrolls the scroll view this is in so that the range's start shows.
    open func scrollRangeToVisible(_ range: NSRange) {
        guard let scroll = enclosingScrollView else { return }
        let at = point(of: range.location)
        scroll._reveal(CGRect(x: at.x, y: at.y, width: 1, height: lineHeight), in: self)
    }
}

// MARK: Scrolling

/// A view that shows part of a taller one and scrolls it with the wheel.
@MainActor open class NSScrollView: NSView {
    public enum BorderType: UInt, Sendable { case noBorder, lineBorder, bezelBorder, grooveBorder }
    open var hasVerticalScroller = false
    open var hasHorizontalScroller = false
    open var autohidesScrollers = false
    open var drawsBackground = true
    open var backgroundColor = NSColor.controlBackgroundColor
    open var borderType = BorderType.noBorder
    open var scrollsDynamically = true
    /// How far the document is scrolled down.
    open private(set) var _offset: CGFloat = 0

    open var documentView: NSView? {
        didSet {
            guard documentView !== oldValue else { return }
            oldValue?.removeFromSuperview()
            if let documentView {
                addSubview(documentView)
                needsLayout = true
            }
        }
    }
    public override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
    }
    public required init?(coder: NSCoder) { nil }
    open override var isFlipped: Bool { true }

    open override func layout() {
        super.layout()
        guard let document = documentView else { return }
        let content = (document as? NSTextView)?._contentHeight ?? document.frame.height
        let height = max(bounds.height, content)
        _offset = min(max(_offset, 0), max(0, height - bounds.height))
        document.frame = CGRect(x: 0, y: -_offset, width: bounds.width, height: height)
    }
    open override func draw(_ dirtyRect: CGRect) {
        guard drawsBackground, let context = NSGraphicsContext.current?.cgContext else { return }
        context.setFillColor(backgroundColor.cgColor)
        context.fill(bounds)
    }
    open override func scrollWheel(with event: NSEvent) {
        guard hasVerticalScroller, let document = documentView else { return super.scrollWheel(with: event) }
        let room = max(0, document.frame.height - bounds.height)
        _offset = min(max(_offset - event.scrollingDeltaY, 0), room)
        needsLayout = true
    }
    /// Scrolls so that a rect of the document shows.
    package func _reveal(_ rect: CGRect, in document: NSView) {
        if rect.minY < _offset {
            _offset = max(0, rect.minY)
        } else if rect.maxY > _offset + bounds.height {
            _offset = rect.maxY - bounds.height
        }
        needsLayout = true
    }
}

extension NSView {
    /// The scroll view whose document this is, or is in.
    public var enclosingScrollView: NSScrollView? {
        var view: NSView? = superview
        while let current = view {
            if let scroll = current as? NSScrollView { return scroll }
            view = current.superview
        }
        return nil
    }
}

// MARK: Fields

public struct NSTextMovement: Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let other = NSTextMovement(rawValue: 0)
    public static let `return` = NSTextMovement(rawValue: 0x10)
    public static let tab = NSTextMovement(rawValue: 0x11)
    public static let backtab = NSTextMovement(rawValue: 0x12)
    public static let cancel = NSTextMovement(rawValue: 0x17)
}

@MainActor public protocol NSTextFieldDelegate: AnyObject {
    func controlTextDidChange(_ obj: Notification)
    func controlTextDidBeginEditing(_ obj: Notification)
    func controlTextDidEndEditing(_ obj: Notification)
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool
}
extension NSTextFieldDelegate {
    public func controlTextDidChange(_ obj: Notification) {}
    public func controlTextDidBeginEditing(_ obj: Notification) {}
    public func controlTextDidEndEditing(_ obj: Notification) {}
    public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        false
    }
}

/// What a field's cell says of how its text sits.
@MainActor open class NSTextFieldCell: NSObject {
    open var wraps = false
    open var isScrollable = false
    open var lineBreakMode = 0
    open var truncatesLastVisibleLine = false
}

@MainActor open class NSTextField: NSControl {
    public enum FocusRingType: UInt, Sendable { case `default`, none, exterior }
    public static let textDidChangeNotification = Notification.Name("NSControlTextDidChangeNotification")
    public static let textDidEndEditingNotification = Notification.Name("NSControlTextDidEndEditingNotification")

    open weak var delegate: (any NSTextFieldDelegate)?
    open var cell: NSTextFieldCell? = NSTextFieldCell()
    open var isBordered = true
    open var isBezeled = true
    open var drawsBackground = true
    open var backgroundColor: NSColor? = .textBackgroundColor
    open var textColor: NSColor? = .labelColor
    open var isEditable = true
    open var isSelectable = true
    open var placeholderString: String?
    public enum BezelStyle: Int, Sendable {
        case squareBezel = 0
        case roundedBezel
    }
    open var bezelStyle = BezelStyle.squareBezel
    open var lineBreakMode = NSLineBreakMode.byWordWrapping
    open var usesSingleLineMode = false
    /// The editor of the field while it has the focus: its own text view.
    open func currentEditor() -> NSTextView? { window?.firstResponder === self ? editor : nil }
    open var focusRingType = FocusRingType.default
    open var alignment = NSTextAlignment.natural
    private let editor: NSTextView
    private var editing = false

    public override init(frame: CGRect) {
        editor = NSTextView(frame: frame)
        super.init(frame: frame)
        editor.drawsBackground = false
        editor.isFieldEditor = true
        editor.font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        editor._fieldChanged = { [weak self] in self?.edited() }
        let proxy = FieldProxy(self)
        editor.delegate = proxy
        self.proxy = proxy
    }
    private var proxy: FieldProxy?
    public required init?(coder: NSCoder) { nil }

    public convenience init(string: String) {
        self.init(frame: .zero)
        stringValue = string
    }
    public convenience init(labelWithString string: String) {
        self.init(string: string)
        isEditable = false
        isSelectable = false
        isBordered = false
        isBezeled = false
        drawsBackground = false
    }
    public convenience init(wrappingLabelWithString string: String) {
        self.init(labelWithString: string)
        cell?.wraps = true
    }

    open override var stringValue: String {
        get { editor.string }
        set {
            guard editor.string != newValue else { return }
            editor.string = newValue
            needsDisplay = true
        }
    }
    open override var font: NSFont? {
        get { editor.font }
        set {
            editor.font = newValue
            needsDisplay = true
        }
    }
    open override var intrinsicContentSize: CGSize {
        let size = stringValue.size(withAttributes: [.font: font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)])
        return CGSize(width: size.width + 4, height: size.height + 2)
    }
    open override var acceptsFirstResponder: Bool { isEditable || isSelectable }
    open override var frame: CGRect {
        didSet { editor.frame = CGRect(origin: .zero, size: frame.size) }
    }

    open override func becomeFirstResponder() -> Bool {
        editing = false
        needsDisplay = true
        return true
    }
    open override func resignFirstResponder() -> Bool {
        if editing {
            delegate?.controlTextDidEndEditing(Notification(name: Self.textDidEndEditingNotification, object: self))
        }
        editing = false
        needsDisplay = true
        return true
    }

    fileprivate func edited() {
        if !editing {
            editing = true
            delegate?.controlTextDidBeginEditing(Notification(name: Self.textDidChangeNotification, object: self))
        }
        needsDisplay = true
        delegate?.controlTextDidChange(Notification(name: Self.textDidChangeNotification, object: self))
    }
    fileprivate func command(_ selector: Selector, _ editor: NSTextView) -> Bool {
        if delegate?.control(self, textView: editor, doCommandBy: selector) == true { return true }
        guard selector.name == "insertNewline:" else { return false }
        // (Return in a field ends the editing and sends its action)
        editing = false
        delegate?.controlTextDidEndEditing(Notification(name: Self.textDidEndEditingNotification, object: self))
        _ = sendAction(action, to: target)
        return true
    }

    open override func draw(_ dirtyRect: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        if drawsBackground, let backgroundColor {
            context.setFillColor(backgroundColor.cgColor)
            context.fill(bounds)
        }
        editor.textColor = textColor
        editor.textContainerInset = CGSize(width: isBordered || isBezeled ? 3 : 0, height: 1)
        let focused = window?.firstResponder === self
        if stringValue.isEmpty, let placeholderString, !focused {
            let face = font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
            context.drawText(
                placeholderString, at: CGPoint(x: editor.textContainerInset.width, y: 1 + face.ascender),
                font: face, pointSize: face.pointSize,
                NSColor.tertiaryLabelColor._resolve(.currentDrawing))
        }
        // (the editor is not a subview: it draws here, and is focused as this is)
        editor._drawing(focused: focused, in: context)
    }

    open override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        editor.mouseDown(with: event)
    }
    open override func mouseDragged(with event: NSEvent) { editor.mouseDragged(with: event) }
    open override func keyDown(with event: NSEvent) {
        guard isEditable else { return }
        editor.keyDown(with: event)
    }
    open override func selectAll(_ sender: Any?) { editor.selectAll(sender) }
}

/// A field's editor tells the field of the commands it has no use for.
@MainActor private final class FieldProxy: NSTextViewDelegate {
    weak var field: NSTextField?
    init(_ field: NSTextField) { self.field = field }
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        field?.command(selector, textView) ?? false
    }
}

extension NSTextView {
    /// Drawn by a field in its own space, with the focus the field has.
    package func _drawing(focused: Bool, in context: CGContext) {
        _forceFocus = focused
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        draw(CGRect(origin: .zero, size: frame.size))
    }
}
