import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// The Mac's own glass probe (`tango tasks/mac/glass-probe/main.swift`): a 300 by 80 capsule over
/// the same patterns, in the same 360 by 200 window, so a frame can be compared with
/// `tasks/mac/windows/glass/offscreen`. Run by hand, with a dump path:
///
///     TANGO_GLASS_PROBE=stripes OOIDGET_UI_FRAME_DUMP=/tmp/probe-stripes \
///         cage -- swift test --filter GlassProbeTests
private enum ProbeBackdrop: String {
    case checker, stripes, edge, white, black, gray
}

private struct ProbeBehind: View {
    let kind: ProbeBackdrop

    var body: some View {
        switch kind {
        case .white: Color.white
        case .black: Color.black
        case .gray: Color(red: 0.5, green: 0.5, blue: 0.5)
        case .edge:
            HStack(spacing: 0) {
                Color.black.frame(width: 180)
                Color.white.frame(width: 180)
            }
        case .stripes:
            HStack(spacing: 0) {
                ForEach(0..<15, id: \.self) { column in
                    Rectangle()
                        .fill(
                            column % 4 == 0
                                ? Color(red: 1, green: 0, blue: 0)
                                : column % 4 == 1
                                    ? Color(red: 0, green: 1, blue: 0)
                                    : column % 4 == 2
                                        ? Color(red: 0, green: 0, blue: 1)
                                        : Color(red: 1, green: 1, blue: 0))
                        .frame(width: 24)
                }
            }
        case .checker:
            VStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<18, id: \.self) { column in
                            Rectangle()
                                .fill((row + column) % 2 == 0 ? Color.white : Color.black)
                                .frame(width: 20, height: 20)
                        }
                    }
                }
            }
        }
    }
}

private struct Probe: View {
    let kind: ProbeBackdrop

    var body: some View {
        ZStack {
            ProbeBehind(kind: kind)
            Color.clear
                .frame(width: 300, height: 80)
                .glassEffect(.regular, in: .capsule)
        }
        .frame(width: 360, height: 200)
    }
}

private let probe = ProcessInfo.processInfo.environment["TANGO_GLASS_PROBE"]

@MainActor @Suite(.enabled(if: probe != nil)) struct GlassProbeTests {
    @Test func theProbeDraws() throws {
        let kind = try #require(ProbeBackdrop(rawValue: probe ?? ""))
        let application = try Driven<Probe>.application()
        let scene = try SceneWindow(
            application, title: "glass-probe", view: Probe(kind: kind), size: CGSize(width: 360, height: 200),
            dark: false)
        let end = try application.startTimer(ms: 900) { application.quit() }
        application.run()
        withExtendedLifetime((scene, end)) {}
    }
}
