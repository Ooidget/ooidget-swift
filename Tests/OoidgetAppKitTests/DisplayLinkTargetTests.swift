import Foundation
import OoidgetAppKit
import Testing

private final class Proxy: NSObject {}

@Suite @MainActor struct DisplayLinkTargetTests {
    /// An app hands a link an object made only for it: the link is what keeps it, until it is invalidated.
    @Test func aLinkKeepsItsTargetUntilInvalidated() {
        weak var kept: Proxy?
        let link: CADisplayLink = {
            let proxy = Proxy()
            kept = proxy
            return NSView().displayLink(target: proxy, selector: Selector(("step:")))
        }()
        #expect(kept != nil)
        link.invalidate()
        #expect(kept == nil)
    }
}
