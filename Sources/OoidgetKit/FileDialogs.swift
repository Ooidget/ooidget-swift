import COoidgetApp
import Foundation

/// A file dialog to ask for: open, choose a folder, or save.
public struct FileDialogRequest: Equatable, Sendable {
    /// What the dialog chooses: a file to open, a folder, or the place of a file to save.
    public enum Kind: String, Sendable { case open, folder, save }

    /// A group of files the dialog may be narrowed to, as "Images" with `["*.png", "*.jpg"]`.
    public struct Filter: Equatable, Sendable {
        public var name: String
        public var patterns: [String]
        public init(name: String, patterns: [String]) {
            self.name = name
            self.patterns = patterns
        }
    }

    public var kind: Kind
    public var title: String?
    /// The suggested file name (save).
    public var name: String?
    /// Where the dialog starts.
    public var directory: String?
    public var filters: [Filter]
    /// More than one file may be chosen (open).
    public var multiple: Bool

    public init(
        kind: Kind, title: String? = nil, name: String? = nil, directory: String? = nil, filters: [Filter] = [],
        multiple: Bool = false
    ) {
        self.kind = kind
        self.title = title
        self.name = name
        self.directory = directory
        self.filters = filters
        self.multiple = multiple
    }

    /// The host's request JSON.
    public var json: JSON {
        var members: [String: JSON] = ["kind": .string(kind.rawValue)]
        if let title { members["title"] = .string(title) }
        if let name { members["name"] = .string(name) }
        if let directory { members["directory"] = .string(directory) }
        if !filters.isEmpty {
            members["filters"] = .array(
                filters.map { ["name": .string($0.name), "patterns": .array($0.patterns.map(JSON.string))] })
        }
        if multiple { members["multiple"] = .bool(true) }
        return .object(members)
    }

    /// A request from the host's JSON (what a responder is shown); nil when it is none.
    public init?(json: JSON) {
        guard let kind = json["kind"]?.string.flatMap(Kind.init(rawValue:)) else { return nil }
        var filters: [Filter] = []
        if case .array(let list)? = json["filters"] {
            for item in list {
                guard let name = item["name"]?.string, case .array(let patterns)? = item["patterns"] else { continue }
                filters.append(Filter(name: name, patterns: patterns.compactMap(\.string)))
            }
        }
        self.init(
            kind: kind, title: json["title"]?.string, name: json["name"]?.string, directory: json["directory"]?.string,
            filters: filters, multiple: json["multiple"]?.bool ?? false)
    }
}

/// How a file dialog ended.
public enum FileDialogAnswer: Equatable, Sendable {
    /// Paths were picked; `filter`: the index of the filter that was on, when the dialog says.
    case chosen(paths: [String], filter: Int? = nil)
    /// Nothing was picked (`reason`, when the dialog failed to open: another was open).
    case cancelled(reason: String? = nil)
    /// This system has no dialog to ask (a headless app): callers degrade - a typed path, a default folder.
    case unavailable(reason: String? = nil)

    /// The host's answer JSON.
    public var json: JSON {
        switch self {
        case .chosen(let paths, let filter):
            var members: [String: JSON] = ["status": "chosen", "paths": .array(paths.map(JSON.string))]
            if let filter { members["filter"] = .number(Double(filter)) }
            return .object(members)
        case .cancelled(let reason): return Self.status("cancelled", reason)
        case .unavailable(let reason): return Self.status("unavailable", reason)
        }
    }

    private static func status(_ status: String, _ reason: String?) -> JSON {
        var members: [String: JSON] = ["status": .string(status)]
        if let reason { members["reason"] = .string(reason) }
        return .object(members)
    }

    /// An answer from the host's JSON. Anything the host did not mean as a choice is "cancelled" (as it reads a responder's
    /// null); a status it does not know is "unavailable", the safe one.
    public init(json: JSON?) {
        let reason = json?["reason"]?.string
        switch json?["status"]?.string {
        case "chosen":
            guard case .array(let list)? = json?["paths"] else {
                self = .cancelled(reason: reason)
                return
            }
            self = .chosen(paths: list.compactMap(\.string), filter: json?["filter"]?.number.map { Int($0) })
        case "cancelled", nil: self = .cancelled(reason: reason)
        default: self = .unavailable(reason: reason)
        }
    }
}

extension Application {
    /// Asks for a file dialog; `done` is called once, on the UI thread, from the run loop and never from inside this call
    /// (also when the app ends first: then "unavailable", from its release). Only one dialog is open at a time. Where it
    /// comes from: the responder, when the app has one; else the system's panel while a window is shown; else "unavailable".
    /// UI thread only.
    /// - Throws: when the host refuses the request (not valid, or no window for the work to run on).
    public func fileDialog(_ request: FileDialogRequest, done: @escaping (FileDialogAnswer) -> Void) throws {
        let box = Unmanaged.passRetained(DialogDone(done)).toOpaque()
        let taken = oo_app_file_dialog(
            handle, request.json.text,
            { ctx, answer in
                let done = Unmanaged<DialogDone>.fromOpaque(ctx!).takeRetainedValue()
                done.run(FileDialogAnswer(json: answer.flatMap { JSON(text: String(cString: $0)) }))
            }, box)
        if taken == 0 {
            Unmanaged<DialogDone>.fromOpaque(box).release()
            throw OoidgetError.last("a file dialog")
        }
    }

    /// The same, awaited: the answer when the dialog ends. UI thread only.
    public func fileDialog(_ request: FileDialogRequest) async throws -> FileDialogAnswer {
        try await withCheckedThrowingContinuation { continuation in
            do {
                try fileDialog(request) { continuation.resume(returning: $0) }
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    /// For tests: `responder` answers every dialog asked for, in place of any panel, deterministically and headless;
    /// `nil` takes it away. It runs on the UI thread.
    public func setFileDialogResponder(_ responder: ((FileDialogRequest) -> FileDialogAnswer)?) {
        fileDialogResponder = responder
        guard responder != nil else {
            oo_app_set_file_dialog_responder(handle, nil, nil)
            return
        }
        // (unretained: the host calls it only while the app lives - oo_app_free ends it)
        oo_app_set_file_dialog_responder(
            handle,
            { ctx, request in
                let app = Unmanaged<Application>.fromOpaque(ctx!).takeUnretainedValue()
                let asked = JSON(text: String(cString: request!)).flatMap(FileDialogRequest.init(json:))
                // (a request the library cannot read is not answered: cancelled)
                let answer = asked.flatMap { app.fileDialogResponder?($0) } ?? .cancelled()
                // (the host copies the text before its next call: kept here until the next answer)
                app.responderAnswer = Array(answer.json.text.utf8CString)
                return app.responderAnswer.withUnsafeBufferPointer { $0.baseAddress }
            }, Unmanaged.passUnretained(self).toOpaque())
    }

    final class DialogDone {
        let run: (FileDialogAnswer) -> Void
        init(_ run: @escaping (FileDialogAnswer) -> Void) { self.run = run }
    }
}
