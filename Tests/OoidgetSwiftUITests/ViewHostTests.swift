import Foundation
import OoidgetKit
import OoidgetSwiftUI
import OoidgetTesting
import Testing

/// Every character as wide as half the size: layout without a host.
private struct HalfEm: TextMeasuring {
    func width(_ text: String, size: Double, weight: Int) -> Double { Double(text.count) * size / 2 }
}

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

private struct Sample: View {
    @State private var names = ["one", "two"]
    @State private var typed = ""
    @State private var changes = 0

    var body: some View {
        VStack(alignment: .leading) {
            TextField("Filter", text: $typed)
            ForEach(names.filter { $0.hasPrefix(typed) }, id: \.self) { Row(name: $0) }
            if changes > 0 {
                Text("changed \(changes)")
            }
        }
        .padding(10)
        .frame(width: 200, height: 160)
        .onChange(of: typed) { changes += 1 }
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

private let size = CGSize(width: 200, height: 160)

@MainActor private func control(_ label: String, in host: ViewHost<some View>) throws -> Control {
    try #require(host.render().controls.first { $0.label == label }, "no control labelled \(label)")
}

private let application = SharedApplication<Void> { (try Application(name: "ooidget-swiftui-tests"), ()) }

@Suite(.serialized) @MainActor struct ViewHostTests {
    @Test func aViewThatComesBackStartsAfresh() async throws {
        var starts = 0
        let host = ViewHost(Switching { starts += 1 }, size: size, measure: HalfEm())
        await host.settle()
        for label in ["Taps 0", "Switch", "Switch"] {
            let id = try control(label, in: host).id
            #expect(host.send("sui.press", ["id": .string(id)]))
        }
        await host.settle()
        #expect(host.render().controls.contains { $0.label == "Taps 0" })
        #expect(starts == 2)
    }

    @Test func aLineLimitUnderOneShowsOneLine() {
        let texts = ViewHost(Switching {}, size: size, measure: HalfEm()).render().texts
        #expect(texts.contains { $0.hasPrefix("first line") })
        #expect(!texts.contains("second line"))
    }

    @Test func aStackSharesItsWidthAndASpacerTakesTheRest() throws {
        let host = ViewHost(Sample(), size: size, measure: HalfEm())
        let button = try control("Tap 0", in: host)
        #expect(button.frame.maxX == 190)
        // (a text takes whole units)
        #expect(button.frame.width == (5 * 6.5).rounded(.up) + 20)
    }

    @Test func stateStaysWithItsElement() throws {
        let host = ViewHost(Sample(), size: size, measure: HalfEm())
        let second = host.render().controls.filter { $0.label == "Tap 0" }[1]
        #expect(host.send("sui.press", ["id": .string(second.id)]))
        #expect(host.render().texts == ["one", "Tap 0", "two", "Tap 1"])
        // The first row filtered away: the second keeps its count.
        let field = try control("Filter", in: host)
        #expect(host.send("sui.edit", ["id": .string(field.id), "value": "tw"]))
        #expect(host.render().texts == ["two", "Tap 1", "changed 1"])
    }

    @Test func commandsForNothingShownAreRefused() throws {
        let host = ViewHost(Sample(), size: size, measure: HalfEm())
        let field = try control("Filter", in: host)
        #expect(!host.send("sui.press", ["id": "nothing"]))
        #expect(!host.send("sui.press", ["id": .string(field.id)]))
        #expect(!host.send(observed: "window.close"))
    }

    @Test func theHostsClicksAndTypingReachTheView() throws {
        try application.with { app, _ in
            let host = ViewHost(Sample(), size: size, measure: HostTextMeasure(app))
            let folder = try TemporaryFolder(prefix: "ooidget-swiftui")
            @MainActor func drive(_ label: String, type text: String? = nil) throws {
                let frame = try control(label, in: host).frame
                try Data(host.bundle().utf8).write(to: folder.url.appendingPathComponent("view.bundle.json"))
                var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "view"))
                drive.open(SceneBundle.root, 200, 160)
                drive.draw()
                drive.click(frame.midX, frame.midY)
                if let text { drive.type(text) }
                drive.draw()
                drive.observe("after")
                let seen = try #require(try drive.run()["after"])
                #expect(seen.error == "")
                for command in seen.commands { host.send(observed: command) }
            }
            try drive("Tap 0")
            #expect(host.render().texts.contains("Tap 1"))
            try drive("Filter", type: "tw")
            #expect(!host.render().texts.contains("one"))
        }
    }
}
