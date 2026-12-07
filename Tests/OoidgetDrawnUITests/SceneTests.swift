import Foundation
import Testing

@testable import OoidgetDrawnUI

private struct Bold: ViewModifier {
    func body(content: Content) -> some View { content.padding(4).opacity(1) }
}

private struct Menus: Commands {
    var body: some Commands {
        CommandGroup(after: .appInfo) { Button("Check") {} }
        CommandMenu("Tools") { Button("One") {} }
    }
}

private struct Sample: App {
    var body: some Scene {
        Window("Welcome", id: "welcome") { Text("Hello").modifier(Bold()) }
            .defaultSize(width: 400, height: 300)
            .defaultLaunchBehavior(.presented)
            .commands { Menus() }
        Window("Gallery", id: "gallery") { Text("Gallery") }
        Settings { Text("Settings") }
    }
}

@MainActor @Suite struct SceneTests {
    @Test func anAppSaysItsWindowsAndWhichOnesLaunchAndItsMenus() {
        var found: [_SceneInfo] = []
        Sample().body._describe(&found)
        #expect(found.map(\.id) == ["welcome", "gallery", _Scenes.settingsID])
        #expect(found[0].size == CGSize(width: 400, height: 300) && found[0].launch == .presented)
        #expect(found[1].launch == .automatic && found[1].kind == .window && found[2].kind == .settings)
        var menus: [_CommandMenu] = []
        for command in found[0].commands { command._menus(&menus) }
        #expect(menus.map(\.title) == [nil, "Tools"] && menus[0].placement == .appInfo && menus[0].edge == "after")
    }

    @Test func aViewModifierWrapsTheViewItIsGiven() throws {
        let view = try Driven(Text("Hello").modifier(Bold()))
        #expect(view.texts.contains("Hello"))
    }
}
