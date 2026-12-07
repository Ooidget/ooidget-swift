import Combine
import Foundation
import OoidgetDrawnUI
import Testing

enum Mode: String, Sendable { case design, agent }

@MainActor final class Store: ObservableObject {
    @Published var viewMode = Mode.design
    @Published var showsQuickPrompt = false
    @Published var a = 0
    @Published var b = 0
    @Published var name = ""
    @Published var review: Review?
}
struct Review: Identifiable { let id: Int }

/// A window's root as an app writes it: one body of many modifiers, which must type-check as they do over Apple's SwiftUI.
@MainActor private struct BigBody: View {
    @ObservedObject var store: Store
    @State private var shown = false
    @State private var saved = Mode.design
    var reduceMotion = false
    var body: some View {
        NavigationSplitView {
            ZStack {
                switch store.viewMode {
                case .design: Text("a")
                case .agent: Text("b")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                if store.viewMode == .design {
                    ToolbarItem { Text("t") }
                    ToolbarItem {
                        switch store.a {
                        case 0: Button("Group") { store.a = 1 }.disabled(store.b == 0).help("x")
                        default: Button("New") { store.a = 2 }.help("y")
                        }
                    }
                }
            }
        } detail: {
            VStack(spacing: 0) {
                Text("offers")
                ZStack {
                    switch store.viewMode {
                    case .design: Text("d").opacity(shown ? 1 : 0)
                    case .agent: Text("g")
                    }
                }
            }
            .background(Text("pane"))
            .background(Text("bridge"))
            .overlay(alignment: .topTrailing) { Text("badge") }
            .overlay(alignment: .bottom) {
                if store.viewMode == .design, store.showsQuickPrompt {
                    Text("hud").padding(.horizontal, 16).padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: store.showsQuickPrompt)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: store.a != 0)
        }
        .sheet(item: $store.review) { review in Text("\(review.id)") }
        .onAppear { shown = true }
        .onChange(of: store.a) { shown = false }
        .navigationSubtitle(([store.name] + (store.b != 0 ? ["x"] : [])).joined(separator: ": "))
        .toolbar {
            if store.a != 0, store.b == 0 {
                ToolbarItem(placement: .navigation) { Button("Done") { store.a = 0 }.help("Finish") }
            }
            if store.viewMode == .design {
                ToolbarItem(placement: .navigation) { Text("insert") }
            } else {
                ToolbarItem(placement: .navigation) { Button("New Chat") { store.a = 3 }.disabled(store.a == 0) }
            }
            if store.viewMode == .design {
                if store.showsQuickPrompt {
                    ToolbarItem(placement: .principal) { Text("tools") }
                }
            }
        }
        .sheet(isPresented: Binding(get: { store.a > 5 }, set: { _ in store.a = 0 })) { Text("s") }
        .onAppear { store.a = 1 }
        .background(Text("watch"))
        .onChange(of: store.viewMode) { _, mode in
            if mode != saved { shown = true }
            saved = mode
        }
        .onChange(of: store.a) { _, v in store.b = v }
        .onChange(of: store.b) { _, v in store.a = v }
        .onChange(of: store.name) { _, v in store.name = v }
        .onChange(of: store.showsQuickPrompt) { _, v in store.showsQuickPrompt = v }
    }
}

@Suite struct BodyTypeCheckTests {
    @Test @MainActor func aWindowRootBodyTypeChecks() {
        _ = BigBody(store: Store()).body
    }
}

@Suite struct MergeTests {
    @Test @MainActor func twoPublishersMergeInOrder() {
        let first = PassthroughSubject<Int, Never>()
        let second = PassthroughSubject<Int, Never>()
        var seen: [Int] = []
        var finished = 0
        let kept = first.merge(with: second).sink(
            receiveCompletion: { _ in finished += 1 }, receiveValue: { seen.append($0) })
        first.send(1)
        second.send(2)
        first.send(3)
        first.send(completion: .finished)
        #expect(finished == 0)
        second.send(completion: .finished)
        #expect(seen == [1, 2, 3] && finished == 1)
        kept.cancel()
    }
}
