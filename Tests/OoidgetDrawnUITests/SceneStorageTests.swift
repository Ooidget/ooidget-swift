import Foundation
import Testing

@testable import OoidgetDrawnUI

private struct Stored: View {
    @SceneStorage("optional.number") var number: Int?
    @SceneStorage("optional.name") var name: String?
    @SceneStorage("always.text") var text = "first"
    var body: some View {
        VStack {
            Text("\(number.map(String.init) ?? "none") \(name ?? "none") \(text)")
            Button("Set") {
                number = 7
                name = "Ada"
                text = "second"
            }
        }
    }
}

@MainActor @Suite struct SceneStorageTests {
    @Test func anOptionalStartsNilAndKeepsWhatIsSet() throws {
        UserDefaults.standard.removeObject(forKey: "scene.optional.number")
        UserDefaults.standard.removeObject(forKey: "scene.optional.name")
        UserDefaults.standard.removeObject(forKey: "scene.always.text")
        let view = try Driven(Stored(), size: CGSize(width: 200, height: 100))
        #expect(view.texts.contains("none none first"))
        view.click(try view.element("Set"))
        #expect(view.texts.contains("7 Ada second"))
        // (what was set is there in another view, as the defaults keep it)
        let again = try Driven(Stored(), size: CGSize(width: 200, height: 100))
        #expect(again.texts.contains("7 Ada second"))
        UserDefaults.standard.removeObject(forKey: "scene.optional.number")
        UserDefaults.standard.removeObject(forKey: "scene.optional.name")
        UserDefaults.standard.removeObject(forKey: "scene.always.text")
    }
}

private struct StoredInOwnDefaults: View {
    @SceneStorage("answer", store: UserDefaults(suiteName: "cs2skin.tests.scene")) var answer = 42
    var body: some View {
        VStack {
            Text("answer \(answer)")
            Button("Set") { answer = 7 }
        }
    }
}

@MainActor @Suite struct SceneStorageStoreTests {
    @Test func aStoreOfItsOwnHoldsTheValue() throws {
        let defaults = try #require(UserDefaults(suiteName: "cs2skin.tests.scene"))
        defaults.removePersistentDomain(forName: "cs2skin.tests.scene")
        let view = try Driven(StoredInOwnDefaults(), size: CGSize(width: 200, height: 80))
        #expect(view.texts.contains("answer 42"))
        view.click(try view.element("Set"))
        #expect(view.texts.contains("answer 7"))
        #expect(defaults.integer(forKey: "scene.answer") == 7)
        defaults.removePersistentDomain(forName: "cs2skin.tests.scene")
    }
}
