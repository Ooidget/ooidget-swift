import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

@testable import OoidgetDrawnUI

private struct Row: View {
    let name: String
    @State private var taps = 0

    var body: some View {
        HStack {
            Text(name)
            Spacer()
            Button("Tap \(taps)") { taps += 1 }
        }
    }
}

private struct Filtered: View {
    @State private var typed = ""

    var body: some View {
        VStack(alignment: .leading) {
            // (comes before the field once something is typed: the field moves down while it is being edited)
            if !typed.isEmpty { Text("Filtering") }
            TextField("Filter", text: $typed)
            ForEach(["one", "two"].filter { $0.hasPrefix(typed) }, id: \.self) { Row(name: $0) }
            Button("Clear") { typed = "" }
        }
        .padding(10)
        .frame(width: 200, height: 200)
    }
}

/// A part that comes and goes, with state and a task of its own.
private struct Passing: View {
    let started: @MainActor () -> Void
    @State private var taps = 0

    var body: some View {
        Button("Taps \(taps)") { taps += 1 }
            .task { started() }
    }
}

private struct Switching: View {
    let started: @MainActor () -> Void
    @State private var shown = true

    var body: some View {
        VStack {
            Button("Switch") { shown.toggle() }
            if shown {
                Passing(started: started)
            }
            Text("first line\nsecond line").lineLimit(0)
        }
        .frame(width: 200, height: 160)
    }
}

private struct Leaving: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Text("Leaving").task { dismiss() }
    }
}

private let size = CGSize(width: 200, height: 200)

@MainActor @Suite struct IdentityTests {
    @Test func aViewThatComesBackStartsAfresh() async throws {
        var starts = 0
        let view = try Driven(Switching { starts += 1 }, size: size)
        await view.host.settle()
        for label in ["Taps 0", "Switch", "Switch"] { view.click(try view.element(label)) }
        await view.host.settle()
        #expect(view.texts.contains("Taps 0"))
        #expect(starts == 2)
    }

    @Test func aLineLimitUnderOneShowsOneLine() throws {
        // (the lines drawn, not the words the view was given, which hold both: one line, the rest cut off)
        let drawn = try Driven(Switching {}, size: size).frame.lines.map(\.words)
        #expect(drawn.filter { $0.hasPrefix("first line") }.count == 1)
        #expect(!drawn.contains("second line"))
    }

    @Test func aSpacerPushesWhatFollowsItToTheEdge() throws {
        let view = try Driven(Filtered(), size: size)
        #expect(try view.element("Tap 0").frame.maxX == 190)
    }

    @Test func stateStaysWithItsElementAndAnEditGoesOnAsPartsComeBeforeTheField() throws {
        let view = try Driven(Filtered(), size: size)
        let second = view.frame.elements.filter { $0.label == "Tap 0" }[1]
        view.click(second)
        view.click(second)
        view.click(try view.element("Filter"))
        view.type("t")
        // (the first row filtered away: the second keeps its count; the field, now lower, still takes the keys)
        view.type("w")
        #expect(view.texts.contains("Tap 2"))
        #expect(!view.texts.contains("one"))
        #expect(try view.element("Filter").value == "tw")
        view.click(try view.element("Clear"))
        #expect(try view.element("Filter").value == "")
        view.click(try view.element("Filter"))
        view.type("o")
        #expect(try view.element("Filter").value == "o")
    }

    @Test func aViewDismissedFromItsTaskClosesItsWindow() async throws {
        let application = try Driven<Leaving>.application()
        let scene = try SceneWindow(headless: application, view: Leaving(), size: size)
        await scene.view.settle()
        try scene.refresh()
        #expect(!scene.window.isOpen)
    }
}
