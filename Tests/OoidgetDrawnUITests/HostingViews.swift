import OoidgetAppKit
// (not a testable import: `Context` in the representable below is the protocol's, as in an app's own source)
import OoidgetDrawnUI

/// What the AppKit view among the SwiftUI parts did.
@MainActor final class Log {
    var lines: [String] = []
}

final class Pad: NSView {
    var log: Log?
    var value = 0
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func mouseDown(with event: NSEvent) {
        let at = convert(event.locationInWindow, from: nil)
        log?.lines.append("down \(Int(at.x)),\(Int(at.y)) value \(value)")
    }
    override func scrollWheel(with event: NSEvent) {
        let at = convert(event.locationInWindow, from: nil)
        log?.lines.append("wheel \(Int(at.x)),\(Int(at.y)) \(Int(event.scrollingDeltaY))")
    }
    override func keyDown(with event: NSEvent) {
        // (Return is left to the SwiftUI view)
        guard event.keyCode != 36 else { return super.keyDown(with: event) }
        log?.lines.append("key \(event.characters ?? "")")
    }
}

struct PadView: NSViewRepresentable {
    let value: Int
    let log: Log

    func makeCoordinator() -> Log { log }
    func makeNSView(context: Context) -> Pad {
        log.lines.append("made")
        let pad = Pad(frame: .zero)
        pad.log = context.coordinator
        return pad
    }
    func updateNSView(_ pad: Pad, context: Context) { pad.value = value }
    static func dismantleNSView(_ pad: Pad, coordinator: Log) { coordinator.lines.append("dismantled") }
}

struct Padded: View {
    let log: Log
    @State private var count = 0
    @State private var typed = ""
    @State private var shown = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button("Count \(count)") { count += 1 }.frame(height: 30)
            if shown { PadView(value: count, log: log).frame(width: 120, height: 60) }
            TextField("Field", text: $typed)
            Button("Done") { log.lines.append("done \(typed)") }.keyboardShortcut(.defaultAction)
            Button("Remove") { shown = false }
        }
        .frame(width: 200, height: 200, alignment: .topLeading)
    }
}

/// An AppKit view that says "o" opens what its holder shows.
final class Opener: NSView {
    var log: Log?
    var open: (() -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.characters == "o" { open?() } else { log?.lines.append("key \(event.characters ?? "")") }
    }
}

struct OpenerView: NSViewRepresentable {
    let open: () -> Void
    let log: Log

    func makeNSView(context: Context) -> Opener {
        log.lines.append("made")
        let opener = Opener(frame: .zero)
        opener.log = log
        return opener
    }
    func updateNSView(_ opener: Opener, context: Context) { opener.open = open }
}

struct Opening: View {
    let log: Log
    @State private var asked: Asked?

    private struct Asked: Identifiable { let id = 1 }

    var body: some View {
        OpenerView(open: { asked = Asked() }, log: log)
            .frame(width: 200, height: 200)
            .sheet(item: $asked) { _ in
                Button("Accept") {
                    log.lines.append("accepted")
                    asked = nil
                }
                .keyboardShortcut(.defaultAction)
                .padding(30)
            }
    }
}

/// An AppKit view that tells its holder something as it is brought up to date: 7, or one more each time with `step`.
private struct Teller: NSViewRepresentable {
    @Binding var said: Int
    let step: Int

    func makeNSView(context: Context) -> NSView { NSView(frame: .zero) }
    func updateNSView(_ view: NSView, context: Context) { said = step == 0 ? 7 : said + step }
}

struct Reporting: View {
    let step: Int
    @State private var said = 0

    var body: some View {
        VStack {
            Text("said \(said)")
            Teller(said: $said, step: step).frame(width: 20, height: 20)
        }
    }
}

/// An AppKit view whose height is known only once it has been laid out.
final class Grower: NSView {
    var log: Log?
    private var tall: CGFloat = 10
    override var intrinsicContentSize: CGSize { CGSize(width: Self.noIntrinsicMetric, height: tall) }
    override func layout() {
        super.layout()
        log?.lines.append("height \(Int(bounds.height))")
        guard tall != 30 else { return }
        tall = 30
        invalidateIntrinsicContentSize()
    }
}

struct GrowerView: NSViewRepresentable {
    let log: Log

    func makeNSView(context: Context) -> Grower {
        let grower = Grower(frame: .zero)
        grower.log = log
        return grower
    }
    func updateNSView(_ grower: Grower, context: Context) {}
}

struct Growing: View {
    let log: Log

    var body: some View {
        VStack { GrowerView(log: log) }
    }
}

/// An AppKit view whose size is no number.
final class Unsized: NSView {
    override var intrinsicContentSize: CGSize { CGSize(width: CGFloat.nan, height: CGFloat.nan) }
}

struct UnsizedView: NSViewRepresentable {
    func makeNSView(context: Context) -> Unsized { Unsized(frame: .zero) }
    func updateNSView(_ view: Unsized, context: Context) {}
}

struct Unmeasured: View {
    var body: some View { VStack { UnsizedView() } }
}

/// An AppKit view that finds its height as it is drawn, which its holder does not draw its views for.
final class LateGrower: NSView {
    var log: Log?
    private var tall: CGFloat = 10
    override var intrinsicContentSize: CGSize { CGSize(width: Self.noIntrinsicMetric, height: tall) }
    override func layout() {
        super.layout()
        log?.lines.append("height \(Int(bounds.height))")
    }
    override func draw(_ dirtyRect: CGRect) {
        guard tall != 30 else { return }
        tall = 30
        invalidateIntrinsicContentSize()
    }
}

struct LateGrowerView: NSViewRepresentable {
    let log: Log

    func makeNSView(context: Context) -> LateGrower {
        let grower = LateGrower(frame: .zero)
        grower.log = log
        return grower
    }
    func updateNSView(_ grower: LateGrower, context: Context) {}
}

struct LateGrowing: View {
    let log: Log

    var body: some View { VStack { LateGrowerView(log: log) } }
}
