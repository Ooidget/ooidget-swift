import Foundation
import OoidgetKit
import Testing

@testable import OoidgetDrawnUI

/// A switch is as large as the Mac's at each control size (tango tasks/linux/oracle, h4_toggle_switch_*).
@MainActor @Suite struct SwitchTests {
    private static let sizes: [(ControlSize, CGSize, CGSize)] = [
        (.mini, CGSize(width: 36, height: 16), CGSize(width: 21, height: 13)),
        (.small, CGSize(width: 44, height: 20), CGSize(width: 26, height: 16)),
        (.regular, CGSize(width: 54, height: 24), CGSize(width: 32, height: 20)),
        (.large, CGSize(width: 64, height: 28), CGSize(width: 38, height: 24)),
        (.extraLarge, CGSize(width: 80, height: 36), CGSize(width: 47, height: 30)),
    ]
    private func drawn<V: View>(_ view: V) throws -> (view: Driven<V>, track: CGRect, knob: CGRect) {
        let view = try Driven(view, size: CGSize(width: 300, height: 160))
        let track = try #require(view.frame.boxes.first { $0.role == "switch" }).frame
        let fills = Drawn.read(view.frame.bytes).fills.map(\.0)
        let knob = try #require(fills.last { track.insetBy(dx: 0.5, dy: 0.5).contains($0) })
        return (view, track, knob)
    }

    @Test(arguments: 0..<5) func aSwitchHasTheSizeOfItsControlSize(_ index: Int) throws {
        let (size, track, knob) = Self.sizes[index]
        for on in [false, true] {
            let toggle = Toggle("Wi-Fi", isOn: .constant(on)).toggleStyle(.switch).controlSize(size)
            let shown = try drawn(toggle)
            #expect(shown.track.size == track && shown.knob.size == knob, "\(shown.track) \(shown.knob)")
            // (as far in from the track's end as from its top)
            let aside = on ? shown.track.maxX - shown.knob.maxX : shown.knob.minX - shown.track.minX
            #expect(aside == shown.knob.minY - shown.track.minY)
            // (the words are 8 from it, and as large at every size)
            let whole = try shown.view.element("Wi-Fi", role: "checkbox").frame
            #expect(whole.maxX == shown.track.maxX && whole.height == track.height)
            #expect(try #require(shown.view.frame.lines.first).size == 13)
        }
    }

    @Test func aSwitchWithItsLabelHiddenIsItsTrackAlone() throws {
        let shown = try drawn(Toggle("Wi-Fi", isOn: .constant(true)).labelsHidden().toggleStyle(.switch))
        #expect(shown.track == CGRect(x: 123, y: 68, width: 54, height: 24))
    }

    @Test func aSwitchInAFormIsTheMiniOneAtItsEdge() throws {
        let shown = try drawn(Form { Toggle("On", isOn: .constant(true)) }.formStyle(.grouped))
        #expect(shown.track.size == CGSize(width: 36, height: 16))
        #expect(try shown.view.element("On", role: "checkbox").frame.maxX == shown.track.maxX)
    }

    @Test func aFontAskedForIsKeptAtASmallSize() throws {
        let toggle = Toggle("Wi-Fi", isOn: .constant(true)).toggleStyle(.switch)
        let asked = try drawn(toggle.font(.subheadline).controlSize(.mini)).view
        #expect(try #require(asked.frame.lines.first).size == 11)
    }

    @Test func aSwitchIsTheMiniOneAnywhereInAForm() throws {
        let toggle = Toggle("", isOn: .constant(true)).labelsHidden().toggleStyle(.switch)
        let mini = CGSize(width: 36, height: 16)
        let labeled = try drawn(Form { LabeledContent("Wi-Fi") { toggle } }.formStyle(.grouped))
        #expect(labeled.track.size == mini)
        let alone = try drawn(Form { toggle }.formStyle(.grouped))
        #expect(alone.track.size == mini)
        // (with no words of its own it is no wider than its track, and leads)
        #expect(alone.track.maxX < 100 && alone.track.maxX < labeled.track.minX)
    }

    @Test func aSwitchBesideWordsInAFormKeepsToTheEdge() throws {
        let form = Form {
            HStack {
                Text("Wi-Fi")
                Toggle("On", isOn: .constant(true))
            }
            Toggle("Bluetooth", isOn: .constant(true))
        }
        let view = try Driven(form.formStyle(.grouped), size: CGSize(width: 300, height: 160))
        let tracks = view.frame.boxes.filter { $0.role == "switch" }.map(\.frame)
        #expect(tracks.count == 2 && tracks.first?.maxX == tracks.last?.maxX, "\(tracks)")
    }

    @Test func aLargeSwitchInAFormHasItsWordsAtTheTop() throws {
        let toggle = Toggle("Wi-Fi", isOn: .constant(true)).controlSize(.large)
        let shown = try drawn(Form { toggle }.formStyle(.grouped))
        let words = try #require(shown.view.frame.boxes.first { $0.role == "text" }).frame
        #expect(shown.track.height == 28 && words.minY == shown.track.minY)
    }
}
