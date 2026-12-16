import Foundation
import Testing

@testable import OoidgetDrawnUI

@Suite struct SymbolTableTests {
    @MainActor @Test func aTablesMeasuredSizesAreTheSymbolsRoom() throws {
        let data = Data(#"{"grid": {"side": 24, "sizes": [[12, 14, 13], [13, 15.5, 14]]}, "bare": {"side": 24}}"#.utf8)
        let table = try #require(Symbols.table(data))
        #expect(table["grid"]?.sizes == [12: CGSize(width: 14, height: 13), 13: CGSize(width: 15.5, height: 14)])
        #expect(table["bare"]?.sizes == [:])
        #expect(Symbols.table(Data("[]".utf8)) == nil)
    }
}
