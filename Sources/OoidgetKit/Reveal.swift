import COoidgetApp
import Foundation

/// A file or folder to show in the desktop's file manager.
public struct RevealRequest: Equatable, Sendable {
    /// The absolute path.
    public var path: String
    /// `true`: the item chosen in its folder; `false`: its folder opened (the folder itself, for a folder).
    public var select: Bool

    public init(path: String, select: Bool = true) {
        self.path = path
        self.select = select
    }

    /// The host's request JSON.
    public var json: JSON { ["path": .string(path), "select": .bool(select)] }

    /// A request from the host's JSON (what a responder is shown); nil when it is none.
    public init?(json: JSON) {
        guard let path = json["path"]?.string else { return nil }
        self.init(path: path, select: json["select"]?.bool ?? true)
    }
}

/// How a reveal ended.
public enum RevealAnswer: Equatable, Sendable {
    /// The file manager was asked, and did not refuse (whether it then draws the window is its own).
    case shown
    /// Nothing is at the path.
    case missing(reason: String? = nil)
    /// No file manager to ask (a headless app, no desktop service): callers degrade - say where the file is.
    case unavailable(reason: String? = nil)

    /// The host's answer JSON.
    public var json: JSON {
        switch self {
        case .shown: return ["status": "shown"]
        case .missing(let reason): return Self.status("missing", reason)
        case .unavailable(let reason): return Self.status("unavailable", reason)
        }
    }

    private static func status(_ status: String, _ reason: String?) -> JSON {
        var members: [String: JSON] = ["status": .string(status)]
        if let reason { members["reason"] = .string(reason) }
        return .object(members)
    }

    /// An answer from the host's JSON; a status it does not know is "unavailable", the safe one.
    public init(json: JSON?) {
        let reason = json?["reason"]?.string
        switch json?["status"]?.string {
        case "shown": self = .shown
        case "missing": self = .missing(reason: reason)
        default: self = .unavailable(reason: reason)
        }
    }
}

extension Application {
    /// Shows a file or folder in the desktop's file manager; `done` is called once, on the UI thread, from the run loop and
    /// never from inside this call (also when the app ends first: then "unavailable", from its release). Where it comes
    /// from: the responder, when the app has one; else, while a window is shown, the file manager (Linux:
    /// org.freedesktop.FileManager1, else the desktop portal, else xdg-open); else "unavailable". A path that is not there is
    /// "missing". UI thread only.
    /// - Throws: when the host refuses the request (a path that is not absolute, or no window for the work to run on).
    public func reveal(path: String, select: Bool = true, done: @escaping (RevealAnswer) -> Void) throws {
        let box = Unmanaged.passRetained(RevealDone(done)).toOpaque()
        let taken = oo_app_reveal(
            handle, RevealRequest(path: path, select: select).json.text,
            { ctx, answer in
                let done = Unmanaged<RevealDone>.fromOpaque(ctx!).takeRetainedValue()
                done.run(RevealAnswer(json: answer.flatMap { JSON(text: String(cString: $0)) }))
            }, box)
        if taken == 0 {
            Unmanaged<RevealDone>.fromOpaque(box).release()
            throw OoidgetError.last("reveal \(path)")
        }
    }

    /// The same, awaited: the answer when the file manager has been asked. UI thread only.
    public func reveal(path: String, select: Bool = true) async throws -> RevealAnswer {
        try await withCheckedThrowingContinuation { continuation in
            do {
                try reveal(path: path, select: select) { continuation.resume(returning: $0) }
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    /// For tests: `responder` answers every reveal asked for (of a path that exists), in place of any file manager,
    /// deterministically and headless; `nil` takes it away. It runs on the UI thread.
    public func setRevealResponder(_ responder: ((RevealRequest) -> RevealAnswer)?) {
        revealResponder = responder
        guard responder != nil else {
            oo_app_set_reveal_responder(handle, nil, nil)
            return
        }
        // (unretained: the host calls it only while the app lives - oo_app_free ends it)
        oo_app_set_reveal_responder(
            handle,
            { ctx, request in
                let app = Unmanaged<Application>.fromOpaque(ctx!).takeUnretainedValue()
                let asked = JSON(text: String(cString: request!)).flatMap(RevealRequest.init(json:))
                // (a request the library cannot read is not answered: unavailable)
                let answer = asked.flatMap { app.revealResponder?($0) } ?? .unavailable()
                // (the host copies the text before its next call: kept here until the next answer)
                app.revealResponderAnswer = Array(answer.json.text.utf8CString)
                return app.revealResponderAnswer.withUnsafeBufferPointer { $0.baseAddress }
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    final class RevealDone {
        let run: (RevealAnswer) -> Void
        init(_ run: @escaping (RevealAnswer) -> Void) { self.run = run }
    }
}
