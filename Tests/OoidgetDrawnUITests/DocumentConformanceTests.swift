import Foundation
import OoidgetDrawnUI
import OoidgetUTType
import Synchronization
import Testing

/// A document written as an app writes it: a nonisolated class that holds its latest contents under a lock, so that the
/// conformance's types are all found from its methods.
final class Wrapped {}
extension ReferenceFileDocument { typealias Wrapper = Wrapped }
private struct Contents: Sendable { var text = "" }
private nonisolated final class SampleDocument: ReferenceFileDocument {
    static let readableContentTypes: [UTType] = [.data]
    private let latest: Mutex<Contents>
    init(contents: Contents = Contents()) { latest = Mutex(contents) }
    init(configuration: ReadConfiguration) throws { latest = Mutex(Contents()) }
    func snapshot(contentType: UTType) throws -> Contents { latest.withLock { $0 } }
    func fileWrapper(snapshot: Contents, configuration: WriteConfiguration) throws -> Wrapped { Wrapped() }
}

@Suite struct DocumentConformanceTests {
    @Test func aNonisolatedDocumentConformsWithItsTypesFoundFromItsMethods() throws {
        let document = SampleDocument()
        #expect(try document.snapshot(contentType: .data).text == "")
    }
}
