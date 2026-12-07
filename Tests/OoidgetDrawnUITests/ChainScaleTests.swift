import Combine
import Foundation
import OoidgetDrawnUI
import Testing

/// How long a root view's chain of modifiers takes to type-check grows with its length: it must stay short.
@MainActor private struct LongChain: View {
    @State var a = 0
    @State var b = 0
    @State var c = Mode.design
    var body: some View {
        Text("x")
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
            .onChange(of: a) { _, v in
                if v > 0 { b = v }
                b += 1
            }
            .onChange(of: b) { _, v in
                if v > 0 { a = v }
                a += 1
            }
            .onChange(of: c) { _, v in
                if v == .design { a = 1 }
                b += 1
            }
    }
}

@Suite struct ChainScaleTests {
    @Test @MainActor func aLongChainOfOnChangeTypeChecks() {
        _ = LongChain().body
    }
}
