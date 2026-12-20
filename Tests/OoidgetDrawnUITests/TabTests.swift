import Foundation
import Testing

@testable import OoidgetDrawnUI

private struct OptionalTabs: View {
    @State private var picked: String? = "b"
    var body: some View {
        VStack {
            TabView(selection: $picked) {
                Tab("Alpha", image: "star", value: "a") { Text("A page") }
                Tab(value: "b", role: .search) {
                    Text("B page")
                } label: {
                    Text("Beta")
                }
                Tab("Gamma", systemImage: "circle", value: "c", role: .prominent) { Text("C page") }

            }
            Text("picked \(picked ?? "none")")
        }
    }
}

private struct LabeledTabs: View {
    @State private var picked = 1
    var body: some View {
        TabView(selection: $picked) {
            Tab(value: 1) {
                Text("one page")
            } label: {
                Text("First")
            }
            Tab(value: 2, role: .prominent) {
                Text("two page")
            } label: {
                Text("Second")
            }
        }
        .onAppear { _ = TabRole.search == TabRole.search && TabRole.prominent != TabRole.search }
    }
}

@MainActor @Suite struct TabTests {
    @Test func tabsWithLabelsImagesAndOptionalValuesChooseTheirPages() throws {
        let view = try Driven(OptionalTabs(), size: CGSize(width: 420, height: 300))
        #expect(view.texts.contains("B page"))
        #expect(view.texts.contains("picked b"))
        #expect(view.frame.lines.map(\.words).contains("Alpha"))
        view.click(try view.element("Alpha"))
        #expect(view.texts.contains("A page"))
        #expect(view.texts.contains("picked a"))
        view.click(try view.element("Beta"))
        #expect(view.texts.contains("B page") && view.texts.contains("picked b"))
    }

    @Test func aTabWithALabelViewTitlesItselfByItsWords() throws {
        let view = try Driven(LabeledTabs(), size: CGSize(width: 420, height: 300))
        #expect(view.texts.contains("one page"))
        #expect(view.frame.lines.map(\.words).contains("First"))
        view.click(try view.element("Second"))
        #expect(view.texts.contains("two page"))
    }
}
