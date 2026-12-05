import Foundation
import OoidgetKit
import OoidgetTesting
import Testing

@testable import OoidgetSwiftUI

/// A field whose typing brings another control into being before it, and a button that does as much.
private struct Growing: View {
    @State private var typed = ""
    @State private var added = false

    var body: some View {
        VStack(alignment: .leading) {
            if !typed.isEmpty || added {
                Button("Extra") {}
            }
            TextField("Filter", text: $typed)
            Button("Add") { added = true }
        }
        .padding(10)
        .frame(width: 200, height: 160)
    }
}

private struct Many: View {
    @State private var count = 0

    var body: some View {
        VStack {
            Button("Count \(count)") { count += 1 }
            ForEach(0..<499, id: \.self) { Button("Row \($0)") {} }
        }
    }
}

private struct Cleared: View {
    @State private var typed = ""

    var body: some View {
        VStack(alignment: .leading) {
            TextField("Filter", text: $typed)
            Button("Clear") { typed = "" }
        }
        .padding(10)
        .frame(width: 200, height: 160)
    }
}

private struct Choosing: View {
    @State private var choices = ["one", "two"]
    @State private var chosen = "one"

    var body: some View {
        VStack {
            Picker("Choice", selection: $chosen) {
                ForEach(choices, id: \.self) { Text($0).tag($0) }
            }
            Button("More") { choices.insert("zero", at: 0) }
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

private let size = CGSize(width: 200, height: 160)
private let application = SharedApplication<Void> { (try Application(name: "ooidget-swiftui-live-tests"), ()) }

/// Drives the view's current bundle in the host's driver, replacing it where `script` says, and returns what was last
/// observed ("after").
@MainActor private func drive(
    _ host: ViewHost<some View>, _ script: (inout HostDrive, _ replace: (inout HostDrive) throws -> Void) throws -> Void
) throws -> Seen {
    let folder = try TemporaryFolder(prefix: "ooidget-swiftui-live")
    try Data(host.bundle().utf8).write(to: folder.url.appendingPathComponent("view.bundle.json"))
    var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "view"))
    drive.open(SceneBundle.root, 200, 160)
    drive.draw()
    var replaced = 0
    try script(&drive) { drive in
        replaced += 1
        let file = folder.url.appendingPathComponent("next\(replaced).json")
        try Data(host.bundle().utf8).write(to: file)
        drive.step("bundle", .string(file.path))
        drive.observe("replaced\(replaced)")
    }
    drive.draw()
    drive.observe("after")
    let seen = try drive.run()
    for number in 0..<replaced { #expect(seen["replaced\(number + 1)"]?.accepted == true) }
    return try #require(seen["after"])
}

@MainActor private func control(_ label: String, _ host: ViewHost<some View>) throws -> Control {
    try #require(host.render().controls.first { $0.label == label }, "no control labelled \(label)")
}

@MainActor private func centre(_ label: String, _ host: ViewHost<some View>) throws -> CGPoint {
    let frame = try control(label, host).frame
    return CGPoint(x: frame.midX, y: frame.midY)
}

@Suite(.serialized, .enabled(if: Window.canReplaceBundle, "needs a host built with host/patches")) @MainActor
struct LiveWindowTests {
    @Test func aPartKeepsItsPlaceWhenOthersComeAndGo() throws {
        var places = ChildPlaces()
        let first = places.arrange([("a", "A"), ("b", "B")], in: "g")
        let second = places.arrange([("new", "N"), ("b", "B2")], in: "g")
        #expect(first == ["A", "B"])
        #expect(second.count == 3)
        #expect(second[1] == "B2")
        #expect(second[2] == "N")
    }

    @Test func anEditGoesOnInTheReplacedBundle() throws {
        try application.with { app, _ in
            let host = ViewHost(Growing(), size: size, measure: HostTextMeasure(app))
            let field = try centre("Filter", host)
            let seen = try drive(host) { drive, replace in
                drive.click(field.x, field.y)
                drive.type("ab")
                // (the view as it is after that typing: the field has moved down, a button before it)
                let id = try #require(host.render().controls.first { $0.label == "Filter" }).id
                #expect(host.send("sui.edit", ["id": .string(id), "value": "ab"]))
                try replace(&drive)
                drive.type("cd")
            }
            #expect(seen.error == "")
            #expect(seen.editing)
            #expect(seen.commands.last?.contains("\"value\":\"abcd\"") == true, "\(seen.commands)")
        }
    }

    @Test func aFieldShowsWhatTheViewGivesItAfterTyping() throws {
        try application.with { app, _ in
            let host = ViewHost(Cleared(), size: size, measure: HostTextMeasure(app))
            let field = try control("Filter", host)
            let clear = try centre("Clear", host)
            let seen = try drive(host) { drive, replace in
                drive.click(field.frame.midX, field.frame.midY)
                drive.type("ab")
                #expect(host.send("sui.edit", ["id": .string(field.id), "value": "ab"]))
                try replace(&drive)
                drive.click(clear.x, clear.y)
                #expect(host.send("sui.press", ["id": .string(try control("Clear", host).id)]))
                try replace(&drive)
                drive.click(field.frame.midX, field.frame.midY)
                drive.type("c")
            }
            #expect(seen.error == "")
            #expect(seen.commands.last?.contains("\"value\":\"c\"") == true, "\(seen.commands)")
        }
    }

    @Test func aChoiceFromAMenuOpenAsTheViewChangesIsTheOneItSaid() throws {
        try application.with { app, _ in
            let host = ViewHost(Choosing(), size: size, measure: HostTextMeasure(app))
            let menu = try #require(host.render().controls.first { if case .menu = $0.kind { true } else { false } })
            let seen = try drive(host) { drive, replace in
                drive.click(menu.frame.midX, menu.frame.midY)
                // (a choice comes before the two shown while their menu is open)
                #expect(host.send("sui.press", ["id": .string(try control("More", host).id)]))
                try replace(&drive)
                drive.key("Down")
                drive.key("Down")
                drive.key("Enter")
            }
            #expect(seen.error == "")
            #expect(seen.menu == "")
            let pick = try #require(seen.commands.last { $0.hasPrefix("sui.pick") }, "\(seen.commands)")
            #expect(host.send(observed: pick))
            #expect(host.render().texts.contains { $0.hasPrefix("two") }, "\(host.render().texts)")
        }
    }

    @Test func aRootTheWaitingBundleLacksIsRefused() throws {
        try application.with { app, _ in
            let host = ViewHost(Growing(), size: size, measure: HostTextMeasure(app))
            let add = try centre("Add", host)
            var both = try #require(JSON(text: host.bundle()))
            guard case .object(var whole) = both, case .object(var components)? = whole["components"] else {
                Issue.record("no components")
                return
            }
            components["other"] = ["widget": ["size": [10, 10]]]
            whole["components"] = .object(components)
            both = .object(whole)
            let folder = try TemporaryFolder(prefix: "ooidget-swiftui-live")
            try Data(both.text.utf8).write(to: folder.url.appendingPathComponent("view.bundle.json"))
            let next = folder.url.appendingPathComponent("next.json")
            try Data(host.bundle().utf8).write(to: next)
            var drive = try HostDrive(resources: UIResources(folder: folder.url, name: "view"))
            drive.open(SceneBundle.root, 200, 160)
            drive.draw()
            drive.at("down", add.x, add.y)
            drive.step("bundle", .string(next.path))
            drive.step("root", ["root": "other"])
            drive.observe("asked")
            drive.at("up", add.x, add.y)
            drive.draw()
            drive.observe("after")
            let seen = try drive.run()
            #expect(seen["asked"]?.accepted == false)
            #expect(seen["after"]?.error == "")
            #expect(seen["after"]?.root == SceneBundle.root)
        }
    }

    @Test func aViewDismissedFromItsTaskClosesItsWindow() async throws {
        let app = try application.with { app, _ in app }
        let live = try LiveWindow(headless: app, view: Leaving(), size: size)
        await live.view.settle()
        try live.refresh()
        #expect(!live.window.isOpen)
    }

    @Test func aClickUnderWayLandsBeforeTheBundleIsReplaced() throws {
        try application.with { app, _ in
            let host = ViewHost(Growing(), size: size, measure: HostTextMeasure(app))
            let add = try centre("Add", host)
            let seen = try drive(host) { drive, replace in
                drive.at("down", add.x, add.y)
                try replace(&drive)
                drive.at("up", add.x, add.y)
            }
            #expect(seen.error == "")
            #expect(seen.commands.contains { $0.hasPrefix("sui.press") }, "\(seen.commands)")
        }
    }

    @Test func aLiveWindowKeepsItsFocusAsTheViewChanges() throws {
        try application.with { app, _ in
            let live = try LiveWindow(headless: app, view: Growing(), size: size)
            defer { live.window.close() }
            let field = try #require(live.view.render().controls.first { $0.label == "Filter" }).id
            // (a window never drawn is laid out first by a replaced bundle)
            #expect(live.view.send("sui.edit", ["id": .string(field), "value": "a"]))
            try live.refresh()
            try live.window.focus(.id(field))
            let focused = try #require(live.window.focused)
            // The button before the field goes: the field keeps its place, and the focus.
            #expect(live.view.send("sui.edit", ["id": .string(field), "value": ""]))
            try live.refresh()
            #expect(!live.view.render().texts.contains("Extra"))
            #expect(live.window.focused == focused)
        }
    }

    /// The cost of one change in a large tree: said, for the plan's budget (8 ms), rather than held to it here.
    @Test func replacingABundleOfFiveHundredControlsIsTimed() throws {
        try application.with { app, _ in
            let host = ViewHost(Many(), size: size, measure: HostTextMeasure(app))
            let window = try Window(
                headless: app, width: 200, height: 160, bundle: host.bundle(), root: SceneBundle.root)
            defer { window.close() }
            let id = try #require(host.render().controls.first).id
            var made: [Double] = []
            var replaced: [Double] = []
            for _ in 0..<40 {
                #expect(host.send("sui.press", ["id": .string(id)]))
                let begun = Date()
                let bundle = host.bundle()
                let between = Date()
                try window.replaceBundle(bundle)
                made.append(between.timeIntervalSince(begun) * 1000)
                replaced.append(Date().timeIntervalSince(between) * 1000)
            }
            for (what, times) in [("the view into a bundle", made), ("the host replacing it", replaced)] {
                let sorted = times.sorted()
                print("500 controls, \(what): median \(sorted[20]) ms, p95 \(sorted[37]) ms")
            }
        }
    }

    @Test func aBundleWithoutTheRootShownIsRefused() throws {
        try application.with { app, _ in
            let live = try LiveWindow(headless: app, view: Growing(), size: size)
            defer { live.window.close() }
            #expect(throws: OoidgetError.self) {
                try live.window.replaceBundle(#"{"spec":"0.1","components":{}}"#)
            }
        }
    }
}
