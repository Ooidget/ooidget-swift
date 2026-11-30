import Testing

@testable import OoidgetKit

@Suite struct StateWatchTests {
    @Test func oneObservationStandsHoweverOftenItReads() {
        let watch = StateWatch()
        let note = Note()
        nonisolated(unsafe) var told = 0
        for _ in 0..<100 { _ = watch.read({ note.text }, changed: { told += 1 }) }
        #expect(told == 0, "ending the observation before is no change")
        note.text = "two"
        #expect(told == 1)
        note.text = "three"
        #expect(told == 1, "told once a read")
    }
}
