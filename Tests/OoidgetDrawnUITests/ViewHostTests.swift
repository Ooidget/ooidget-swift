import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

/// A list to choose from, a field, a button that opens a sheet, and the choice said.
private struct Browsing: View {
    @State private var chosen: String?
    @State private var typed = ""
    @State private var reviewing: Review?

    var body: some View {
        VStack(alignment: .leading) {
            TextField("Filter", text: $typed)
            List(selection: $chosen) {
                ForEach(["Alpha", "Beta", "Gamma"].filter { typed.isEmpty || $0.contains(typed) }, id: \.self) {
                    Text($0).tag($0)
                }
            }
            Text("Chosen: \(chosen ?? "none")")
            Button("Review") { reviewing = Review(id: 1) }
        }
        .padding(10)
        .sheet(item: $reviewing) { _ in Sheet() }
    }

    private struct Review: Identifiable { let id: Int }

    private struct Sheet: View {
        @Environment(\.dismiss) private var dismiss
        var body: some View {
            VStack {
                Text("Reviewing")
                Button("Cancel", role: .cancel) { dismiss() }
            }
            .padding(30)
        }
    }
}

private let shared = SharedApplication<Void> { (try AdapterFonts.application(name: "drawn-tests"), ()) }

@MainActor struct Driven<Root: View> {
    let host: ViewHost<Root>

    static func application() throws -> Application { try shared.with { app, _ in app } }

    init(_ view: Root, size: CGSize = CGSize(width: 360, height: 320)) throws {
        host = ViewHost(try Self.application(), view: view, size: size)
    }

    var frame: RenderedFrame { host.render() }

    func element(_ label: String, role: String? = nil) throws -> Element {
        try #require(
            frame.elements.last { $0.label == label && (role == nil || $0.role == role) },
            "no \(role ?? "element") \(label) in \(frame.elements.map { "\($0.role) \($0.label)" })")
    }

    func click(_ element: Element) { host.click(CGPoint(x: element.frame.midX, y: element.frame.midY)) }
    func press(_ key: Int, ctrl: Bool = false) { host.handle(.key(key: key, modifiers: .init(ctrl: ctrl))) }
    func type(_ text: String) { host.handle(.char(text: text, modifiers: .init())) }
    var texts: [String] { frame.texts }
}

@MainActor @Suite struct ViewHostTests {
    @Test func aRowIsChosenByClickingAndByTheArrowKeys() throws {
        let view = try Driven(Browsing())
        #expect(view.texts.contains("Chosen: none"))
        view.click(try view.element("Beta"))
        #expect(view.texts.contains("Chosen: Beta"))
        view.press(VirtualKey.down)
        #expect(view.texts.contains("Chosen: Gamma"))
    }

    @Test func typingFiltersTheList() throws {
        let view = try Driven(Browsing())
        view.click(try view.element("Filter"))
        view.type("Al")
        #expect(view.texts.contains("Alpha"))
        #expect(!view.texts.contains("Beta"))
        view.press(VirtualKey.backspace)
        view.press(VirtualKey.backspace)
        #expect(view.texts.contains("Beta"))
    }

    @Test func aSheetOpensAndEscapeCancelsIt() async throws {
        let view = try Driven(Browsing())
        view.click(try view.element("Review"))
        await view.host.settle()
        #expect(view.texts.contains("Reviewing"))
        view.press(VirtualKey.escape)
        #expect(!view.texts.contains("Reviewing"))
    }
}
