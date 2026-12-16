import Foundation
import Testing

@testable import OoidgetDrawnUI

@Suite struct ShippedFilesTests {
    private func folder(_ files: [String]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        for file in files {
            let url = folder.appendingPathComponent(file)
            let parent = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            try Data(file.utf8).write(to: url)
        }
        return folder
    }

    @Test func aFileIsFoundInTheProgramsOwnBundleOnly() throws {
        let made = try folder(["Kit_Other.bundle/table.json", "Kit_App.bundle/table.json"])
        defer { try? FileManager.default.removeItem(at: made) }
        #expect(ShippedFiles.path(of: "table.json", in: made, program: "App") == "Kit_App.bundle/table.json")
        #expect(ShippedFiles.path(of: "none.json", in: made, program: "App") == nil)
        #expect(ShippedFiles.path(of: "table.json", in: made, program: "Absent") == nil)
    }

    @Test @MainActor func entriesAreAddedToWhatTheMainBundleSaysAndReplaceNothing() {
        // (asked first, as an app may have: what is added is still seen)
        #expect(Bundle.main.object(forInfoDictionaryKey: "OoidgetShippedTest") == nil)
        ShippedFiles.addToMainBundle([
            "OoidgetShippedTest": "0.2",
            "OoidgetShippedTestKinds": [["UTTypeIdentifier": "com.example.thing"]],
        ])
        ShippedFiles.addToMainBundle(["OoidgetShippedTest": "9"])
        #expect(Bundle.main.object(forInfoDictionaryKey: "OoidgetShippedTest") as? String == "0.2")
        let kinds = Bundle.main.infoDictionary?["OoidgetShippedTestKinds"] as? [[String: Any]]
        #expect(kinds?.first?["UTTypeIdentifier"] as? String == "com.example.thing")
    }
}
