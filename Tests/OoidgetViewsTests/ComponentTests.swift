import OoidgetKit
import OoidgetViews
import Testing

@Suite struct ComponentTests {
    private func leaf(_ about: String = "A leaf.") -> Component {
        Component("leaf", about: about, size: (10, 10)) {}
    }

    @Test func aBodyMayChooseAndRepeat() {
        func page(titled: Bool) -> Component {
            Component("page", about: "A page.", size: (10, 10)) {
                if titled { Text(verbatim: "It's \"here\"") }
                for index in 0..<2 {
                    if index == 0 { Shape(.ellipse) } else { Shape() }
                }
                Child(named: "row").each("rows", bindItem: ["title": "name"]).basis(20).flex(1)
                    .bind(["selected": "current"])
            }
            .property("virtual", true)
        }
        #expect(
            page(titled: true).json["widget"] == [
                "size": [10, 10], "virtual": true,
                "layers": [["text": #""It's \"here\"""#], ["shape": "ellipse"], ["shape": "rect"]],
                "children": [
                    [
                        "use": "row", "each": "rows", "bindItem": ["title": "name"], "basis": 20, "flex": 1,
                        "bind": ["selected": "current"],
                    ]
                ],
            ])
        #expect(page(titled: false).json["widget"]?["layers"] == [["shape": "ellipse"], ["shape": "rect"]])
        #expect(leaf().json == ["about": "A leaf.", "widget": ["size": [10, 10]]])
    }

    @Test func theBundleHasWhatItsComponentsUseOverTheOnesItHad() throws {
        let inner = Component("inner", about: "Inner.", size: (10, 10)) { Child(leaf()) }
        let page = Component("page", about: "A page.", size: (10, 10)) {
            Child(inner)
            Child(named: "given")
        }
        let had: JSON = ["tokens": [:], "components": ["given": ["about": "Given."], "leaf": ["about": "Old."]]]
        let bundle = try Component.bundle([page], into: had)
        guard case .object(let components)? = bundle["components"] else { return #expect(Bool(false)) }
        #expect(components.keys.sorted() == ["given", "inner", "leaf", "page"])
        #expect(components["leaf"] == leaf().json, "the one in Swift takes the place of the bundle's")
        #expect(bundle["tokens"] == [:] && bundle["spec"] == "0.1")
    }

    @Test func aMissingNameOrASecondDefinitionIsSaid() {
        let page = Component("page", about: "A page.", size: (10, 10)) { Child(named: "nowhere") }
        #expect {
            try Component.bundle([page], into: [:])
        } throws: { "\($0)" == "page uses nowhere, which is not in the bundle" }
        #expect {
            try Component.bundle([leaf(), leaf("Another.")], into: [:])
        } throws: { "\($0)" == "two components are named leaf" }
        // (found among the children of components that read the same)
        let holders = [leaf(), leaf("Another.")].map { inner in
            Component("holder", about: "Holds a leaf.", size: (10, 10)) { Child(inner) }
        }
        #expect {
            try Component.bundle(holders, into: [:])
        } throws: { "\($0)" == "two components are named leaf" }
        // (the same one twice is one)
        #expect(throws: Never.self) { try Component.bundle([leaf(), leaf()], into: [:]) }
    }
}
