import Foundation
import Testing

@testable import OoidgetAppKit
@testable import OoidgetDrawnUI

@MainActor private final class Target: NSObject, NSMenuDelegate {
    var closed = 0
    func menuDidClose(_ menu: NSMenu) { closed += 1 }
}

@Suite @MainActor struct AppKitMenuTests {
    private func menu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let checked = NSMenuItem(title: "One", action: nil, keyEquivalent: "")
        checked.state = .on
        menu.addItem(checked)
        menu.addItem(.separator())
        let more = NSMenuItem(title: "More", action: nil, keyEquivalent: "")
        let inner = NSMenu()
        inner.addItem(NSMenuItem(title: "Two", action: nil, keyEquivalent: ""))
        more.submenu = inner
        menu.addItem(more)
        let hidden = NSMenuItem(title: "Hidden", action: nil, keyEquivalent: "")
        hidden.isHidden = true
        menu.addItem(hidden)
        return menu
    }

    @Test func aMenusItemsKeepTheirMarksAndASubmenusAreNamedUnderIt() {
        let items = menuItems(of: menu())
        #expect(items.map(\.title) == ["One", "", "More \u{25b8} Two"])
        #expect(items[0].selected && items[1].isDivider)
    }

    /// Shown by the window's content, it is drawn there and says once when it is gone.
    @Test func aShownMenuIsDrawnAndClosesFromOutside() throws {
        let view = try Driven(Text("under"), size: CGSize(width: 300, height: 200))
        _ = view.frame
        var closed = 0
        view.host.show(menuItems(of: menu()), at: CGPoint(x: 20, y: 20)) { closed += 1 }
        #expect(view.texts.contains("One") && closed == 0)
        view.host.click(CGPoint(x: 280, y: 190))
        #expect(!view.texts.contains("One") && closed == 1)
    }

    @Test func aMenuTallerThanTheWindowIsAllWithinIt() throws {
        let view = try Driven(Text("under"), size: CGSize(width: 500, height: 120))
        _ = view.frame
        let menu = NSMenu()
        menu.autoenablesItems = false
        for index in 0..<14 { menu.addItem(NSMenuItem(title: "Item \(index)", action: nil, keyEquivalent: "")) }
        view.host.show(menuItems(of: menu), at: CGPoint(x: 10, y: 60)) {}
        let shown = view.frame.elements.filter { $0.role == "menuitem" }
        #expect(shown.count == 14)
        #expect(shown.allSatisfy { $0.frame.minY >= 0 && $0.frame.maxY <= 120 && $0.frame.maxX <= 500 })
    }
}
