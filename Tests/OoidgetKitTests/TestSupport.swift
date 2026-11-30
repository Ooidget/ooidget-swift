import Foundation
import OoidgetKit
import OoidgetTesting

/// The tests' components: a page showing a text, a second root, and a button sending its command.
let testBundle: JSON = [
    "components": [
        "page": [
            "module": "export const interaction = { click(s) { return { $cmd: 'greet', $args: { text: s.text } }; } };",
            "widget": [
                "size": [200, 100], "state": ["text": "", "count": 0],
                "layers": [["shape": "rect", "effects": [["type": "fill", "color": "#ff00ff"]]]],
            ],
        ],
        // (a root with props, which the host checks a state against)
        "checked": [
            "interface": ["props": ["text": ["type": "string"], "count": ["type": "integer", "minimum": 0]]],
            "widget": ["size": [200, 100], "state": ["text": "", "count": 0], "layers": []],
        ],
        "other": [
            "widget": [
                "size": [200, 100], "state": ["text": ""],
                "layers": [["shape": "rect", "effects": [["type": "fill", "color": "#00ff00"]]]],
            ]
        ],
    ]
]

/// The app the tests share (the host has one a process).
let host = SharedApplication<Void> { (try Application(name: "ooidget-swift-tests"), ()) }

/// A screen that records what it is told, and does what the test has it do.
final class FakeScreen: Screen {
    let root: String
    let title: String
    var text = ""
    var count = 0
    /// A long member, when it has any.
    var items: [JSON] = []
    /// Commands heard, "method params".
    private(set) var heard: [String] = []
    private(set) var reported: [String] = []
    private(set) var sizes: [(Double, Double)] = []
    /// The members each push changed, as `keepsSelection` was asked about them.
    private(set) var changes: [[String]] = []
    var answers: [String: [ScreenAction]] = [:]
    /// Slices of work left.
    var slices = 0
    private(set) var worked = 0

    init(_ root: String = "page", text: String = "") {
        self.root = root
        title = root
        self.text = text
    }

    var state: JSON {
        var members: [String: JSON] = ["text": .string(text), "count": .number(Double(count))]
        if !items.isEmpty { members["items"] = .array(items) }
        return .object(members)
    }
    func handle(_ command: String, _ params: JSON) -> [ScreenAction] {
        heard.append("\(command) \(params.text)")
        return answers[command] ?? []
    }
    func report(_ failure: String) -> [ScreenAction] {
        reported.append(failure)
        return []
    }
    func resized(width: Double, height: Double) { sizes.append((width, height)) }
    var hasWork: Bool { slices > 0 }
    func work(for budget: Duration) {
        slices -= 1
        worked += 1
        count += 1
    }
    func keepsSelection(across changed: [String: JSON]) -> Bool {
        changes.append(changed.keys.sorted())
        return true
    }
}

/// Runs the app's loop until `done` holds, asked on the loop every few milliseconds; false after `seconds` (a test that
/// would hang fails instead). The app needs a window.
@discardableResult
func runLoop(_ app: Application, seconds: Double = 20, until done: @escaping () -> Bool) -> Bool {
    let deadline = ContinuousClock.now + .seconds(seconds)
    nonisolated(unsafe) let check = done
    let ticks = DispatchSource.makeTimerSource()
    ticks.schedule(deadline: .now(), repeating: .milliseconds(5))
    ticks.setEventHandler { app.post { if check() || ContinuousClock.now >= deadline { app.quit() } } }
    ticks.resume()
    defer { ticks.cancel() }
    // (again after a quit that is not ours: a window closed by an earlier test left one queued)
    while !done(), ContinuousClock.now < deadline { app.run() }
    return done()
}
