import Combine
import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

@MainActor private final class Counter: ObservableObject {
    @Published var count = 0
}

private struct Counting: View {
    @StateObject private var counter = Counter()
    let signal: PassthroughSubject<Int, Never>
    @State private var heard = "none"
    var body: some View {
        VStack {
            Text("count \(counter.count)")
            Button("Add") { counter.count += 1 }
            Shown(counter: counter)
            Text("heard \(heard)")
        }
        .onReceive(signal) { heard = "\($0)" }
    }
}

private struct Shown: View {
    @ObservedObject var counter: Counter
    var body: some View { Text("seen \(counter.count)") }
}

@MainActor @Suite struct ObjectTests {
    @Test func aStateObjectAndAnObservedObjectBringAnotherFrameWhenTheyChange() throws {
        let signal = PassthroughSubject<Int, Never>()
        let view = try Driven(Counting(signal: signal))
        #expect(view.texts.contains("count 0") && view.texts.contains("seen 0"))
        view.click(try view.element("Add"))
        view.click(try view.element("Add"))
        #expect(view.texts.contains("count 2") && view.texts.contains("seen 2"))
    }

    @Test func aPublishersValuesReachTheViewThatListens() async throws {
        let signal = PassthroughSubject<Int, Never>()
        let view = try Driven(Counting(signal: signal))
        _ = view.frame
        signal.send(7)
        // (told on the main queue)
        for _ in 0..<50 where !view.texts.contains("heard 7") {
            try await Task.sleep(nanoseconds: 10_000_000)
            _ = view.frame
        }
        #expect(view.texts.contains("heard 7"))
    }
}
