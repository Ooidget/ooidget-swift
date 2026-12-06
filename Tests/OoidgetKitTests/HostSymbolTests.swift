import Testing

@testable import OoidgetKit

@Suite struct HostSymbolTests {
    private typealias Nothing = @convention(c) () -> Void

    @Test func aSymbolThatIsInTheProcessIsFoundAndOneThatIsNotIsNil() {
        #expect(hostSymbol("getpid", as: Nothing.self) != nil)
        #expect(hostSymbol("oo_no_such_call_in_any_host", as: Nothing.self) == nil)
    }
}
