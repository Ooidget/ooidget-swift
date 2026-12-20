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
