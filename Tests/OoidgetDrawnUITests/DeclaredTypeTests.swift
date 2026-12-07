import Foundation
import Testing

@testable import OoidgetUTType

@Suite struct DeclaredTypeTests {
    @Test func anAppsDeclaredKindsHaveTheirExtensions() {
        let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <plist version="1.0"><dict><key>UTExportedTypeDeclarations</key><array><dict>
            <key>UTTypeIdentifier</key><string>com.example.thing</string>
            <key>UTTypeTagSpecification</key><dict><key>public.filename-extension</key>
            <array><string>thing</string></array></dict>
            </dict></array></dict></plist>
            """
        #expect(UTType._declared(in: Data(plist.utf8)) == ["com.example.thing": ["thing"]])
    }
}
