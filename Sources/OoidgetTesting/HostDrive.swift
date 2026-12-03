import Foundation
import OoidgetKit

/// A script for the host's driver (ooidget-native's `ooidget_app_drive`, which build.sh builds with `--driver`, or with
/// an app's host project that has the host's tests on; its steps are described in app/tests/Drive.cpp): one of an app's
/// screens in a headless window, given input as the window system delivers it, and what it was after. Nothing is shown,
/// and the desktop's clipboard is never touched.
public struct HostDrive {
    public let resources: UIResources
    /// Where a script writes its pictures; deleted with the value.
    public let folder: TemporaryFolder
    public private(set) var steps: [JSON] = []
    private let program: URL

    private static let timeout: TimeInterval = 120
    /// What build.sh names the driver it built with.
    public static let programVariable = "OOIDGET_APP_DRIVE"

    /// - Parameter program: the driver; nil: `$OOIDGET_APP_DRIVE`.
    public init(resources: UIResources, program: URL? = nil) throws {
        let named = ProcessInfo.processInfo.environment[Self.programVariable].map { URL(fileURLWithPath: $0) }
        guard let found = program ?? named else {
            throw OoidgetError(
                description: "no host driver: set \(Self.programVariable), or run the tests through build.sh")
        }
        self.program = found
        self.resources = resources
        folder = try TemporaryFolder(prefix: "ooidget-drive")
    }

    public mutating func step(_ verb: String, _ value: JSON = true) { steps.append(.object([verb: value])) }

    /// A headless window of `root` at `width` x `height`.
    public mutating func open(_ root: String, _ width: Int, _ height: Int, state: JSON = [:]) {
        step(
            "open",
            ["root": .string(root), "width": .number(Double(width)), "height": .number(Double(height)), "state": state])
    }
    public mutating func draw() { step("draw", .null) }
    /// A frame drawn into a picture, which `png` reads once the script ran.
    public mutating func picture(_ name: String) { step("draw", .string(file(name).path)) }
    public mutating func key(_ name: String) { step("key", .string(name)) }
    public mutating func type(_ text: String) { step("type", .string(text)) }
    public mutating func at(_ verb: String, _ x: Double, _ y: Double) { step(verb, [.number(x), .number(y)]) }
    public mutating func click(_ x: Double, _ y: Double) { at("click", x, y) }
    public mutating func shiftClick(_ x: Double, _ y: Double) { at("shiftClick", x, y) }
    public mutating func rightClick(_ x: Double, _ y: Double) { at("rightClick", x, y) }
    public mutating func set(_ state: JSON) { step("set", state) }
    /// The keyboard focus moved, as `Window.focus` does; `Seen.accepted` says whether it was, `Seen.focusError` why not.
    public mutating func focus(_ target: FocusTarget) { step("focus", target.json) }
    /// The app's answers to a multi-line input's keys, by name with `Ctrl+`, `Alt+`, `Shift+` before it as held
    /// (["Tab": .handled(text: "  ", caret: 2), "Shift+Tab": .default]); a key not named is the input's own.
    public mutating func editKeys(_ replies: [String: EditKeyReply]) {
        step("editKeys", .object(replies.mapValues { $0.json ?? .string("default") }))
    }
    public mutating func observe(_ name: String) { step("observe", .string(name)) }
    /// The pointer left where it is long enough for the tooltip of the part it is on to show.
    public mutating func rest() { step("rest") }

    public func file(_ name: String) -> URL { folder.url.appendingPathComponent(name + ".png") }
    public func png(_ name: String) throws -> StoredPNG { try StoredPNG(contentsOf: file(name)) }

    /// Runs the script: what each `observe` saw, by its name. Throws when a step could not be done.
    public func run() throws -> [String: Seen] {
        let fonts = resources.fonts.map { JSON.array([.string($0.family), .string($0.path)]) }
        let script: JSON = [
            "uiFont": .string(resources.uiFont?.path ?? ""), "fonts": .array(fonts),
            "bundle": .string(resources.bundleFile.path),
            "steps": .array(steps),
        ]
        let input = folder.url.appendingPathComponent("script.json")
        let output = folder.url.appendingPathComponent("seen.json")
        let errors = folder.url.appendingPathComponent("errors.txt")
        try Data(script.text.utf8).write(to: input)
        for file in [output, errors] { try Data().write(to: file) }
        let process = Process()
        process.executableURL = program
        process.arguments = [input.path]
        process.standardInput = FileHandle.nullDevice
        let outputHandle = try FileHandle(forWritingTo: output)
        let errorsHandle = try FileHandle(forWritingTo: errors)
        process.standardOutput = outputHandle
        process.standardError = errorsHandle
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        try process.run()
        let finished = ended.wait(timeout: .now() + Self.timeout) == .success
        if !finished { process.terminate() }
        // (closed before anything reads the files, not left to the handles' deinit: Windows refuses to read a file
        //  another handle of this process still has open for writing - a sharing violation)
        try? outputHandle.close()
        try? errorsHandle.close()
        guard finished else { throw OoidgetError(description: "the host's driver ran over \(Self.timeout) s") }
        let said = try String(contentsOf: errors, encoding: .utf8)
        guard process.terminationStatus == 0, let seen = JSON(text: try String(contentsOf: output, encoding: .utf8)),
            case .object(let observed) = seen
        else { throw OoidgetError(description: "the host's driver failed (\(process.terminationStatus)): \(said)") }
        return observed.mapValues(Seen.init)
    }
}

/// What a window was at an `observe`.
public struct Seen {
    public let json: JSON

    public var root: String { json["root"]?.string ?? "" }
    public var state: JSON { json["state"] ?? .null }
    public var editing: Bool { json["editing"]?.bool ?? false }
    public var focused: Bool { json["focused"]?.bool ?? false }
    /// The core's error: a script's, a decorator's.
    public var error: String { json["error"]?.string ?? "?" }
    /// The open menu's labels, "|" between and "-" a separator; empty: none open.
    public var menu: String { json["menu"]?.string ?? "?" }
    /// Every command so far, as "method params".
    public var commands: [String] { Self.strings(json["commands"]) }
    /// The commands told before the root an `onCommand` step asked for was shown: the old root's last among them.
    public var commandsBeforeTheSwitch: [String] { Self.strings(json["switched"]?["leaving"]) }
    private static func strings(_ json: JSON?) -> [String] {
        if case .array(let list)? = json { return list.compactMap(\.string) }
        return []
    }
    public var clipboard: String { json["clipboard"]?.string ?? "" }
    public var cursor: String { json["cursor"]?.string ?? "" }
    public var selection: JSON { json["selection"] ?? .null }
    /// The focus as `Window.focused` gives it, and every move `onFocus` heard so far (nil: none).
    public var focusNode: Focus? { Focus(json["focusNode"]) }
    public var focusChanges: [Focus?] {
        if case .array(let all)? = json["focusChanges"] { return all.map { Focus($0) } }
        return []
    }
    /// Whether the last `focus` step found its node, and the host's reason when it did not.
    public var accepted: Bool { json["accepted"]?.bool ?? false }
    public var focusError: String { json["focusError"]?.string ?? "" }
    /// The multi-line edit under way, and the keys the host offered the app so far.
    public var editState: EditState? { EditState(json["editState"]) }
    public var editKeys: [EditKey] {
        if case .array(let all)? = json["editKeyEvents"] { return all.compactMap { EditKey($0) } }
        return []
    }
    /// The tooltip shown; empty: none.
    public var tooltip: String { json["tooltip"]?.string ?? "" }

    /// A part's box in the window, by its path.
    public func box(_ path: String) -> (x: Double, y: Double, w: Double, h: Double)? {
        guard case .array(let box)? = json["boxes"]?[path], box.count == 4 else { return nil }
        let n = box.compactMap(\.number)
        return n.count == 4 ? (n[0], n[1], n[2], n[3]) : nil
    }
}
