import Foundation

/// The interface an app shows: its packed bundle (`<name>.bundle.json`, tools/pack.mjs) and the fonts it declares.
public struct UIResources {
    /// The folder holding the bundle and the fonts' files.
    public let folder: URL
    /// The app's name in files (its id): the bundle's, and the installed folder's and the variable's (`locate`).
    public let name: String
    /// The bundle's JSON text, as a window takes it, and as a value.
    public let bundle: String
    public let document: JSON

    /// A font the bundle declares: the family it is asked for by, and the file it is read from.
    public struct Font {
        public let family: String
        public let file: URL
        public var path: String { file.path }
    }

    /// The bundle's font declarations (including shared files): the interface face first.
    public let fonts: [Font]
    /// The interface's face: `Application.init`'s; nil when the bundle declares none.
    public var uiFont: URL? { fonts.first?.file }
    public var bundleFile: URL { folder.appendingPathComponent(Self.bundleName(name)) }

    public static func bundleName(_ name: String) -> String { name + ".bundle.json" }

    /// - Parameter uiFamily: the interface face's family, as the bundle's document says it (its tokens); nil: the first
    ///   font declared.
    public init(folder: URL, name: String, uiFamily: (JSON) -> String? = { _ in nil }) throws {
        self.folder = folder
        self.name = name
        let file = folder.appendingPathComponent(Self.bundleName(name))
        guard let text = try? String(contentsOf: file, encoding: .utf8), let json = JSON(text: text) else {
            throw OoidgetError(description: "cannot read the interface's bundle \(file.path)")
        }
        bundle = text
        document = json
        fonts = try Self.fonts(of: json, in: folder, first: uiFamily(json))
    }

    /// The bundle's faces declared under `family`, in its order.
    public func faces(of family: String) -> [Font] { fonts.filter { $0.family == family } }

    /// A CSS font list's first family (`'Source Serif 4', Georgia` → Source Serif 4).
    public static func firstFamily(_ list: String) -> String {
        let first = list.split(separator: ",").first.map(String.init) ?? list
        return first.trimmingCharacters(in: CharacterSet(charactersIn: " '\""))
    }

    /// The folder holding the app's bundle: the first that has it of `$<NAME>_UI`, a `<name>-ui` folder beside the
    /// executable (a packaged app), and `source`, the source tree's (`swift run`, the build folder) - the same lookup
    /// on every platform.
    public static func locate(_ name: String, source: URL) throws -> URL {
        let folders = candidates(name, source: source, environment: ProcessInfo.processInfo.environment)
        for folder in folders
        where FileManager.default.fileExists(atPath: folder.appendingPathComponent(bundleName(name)).path) {
            return folder
        }
        throw OoidgetError(
            description: "no \(bundleName(name)): looked in " + folders.map(\.path).joined(separator: ", ")
                + " (set \(variable(name)))")
    }

    /// The environment variable naming the folder: the name in capitals, what is neither letter nor digit "_".
    static func variable(_ name: String) -> String {
        String(name.uppercased().map { $0.isLetter || $0.isNumber ? $0 : "_" }) + "_UI"
    }

    /// Where `locate` looks, in order.
    static func candidates(_ name: String, source: URL, environment: [String: String]) -> [URL] {
        var folders: [URL] = []
        if let env = environment[variable(name)], !env.isEmpty { folders.append(URL(fileURLWithPath: env)) }
        let executable = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        folders.append(executable.deletingLastPathComponent().appendingPathComponent(name + "-ui"))
        folders.append(source)
        return folders
    }

    private static func fonts(of bundle: JSON, in folder: URL, first: String?) throws -> [Font] {
        guard case .array(let list)? = bundle["fonts"] else { return [] }
        var fonts: [Font] = []
        var uiIndex: Int?
        for entry in list {
            guard let src = entry["src"]?.string, let family = entry["family"]?.string else { continue }
            let file = folder.appendingPathComponent(src)
            guard FileManager.default.fileExists(atPath: file.path) else {
                throw OoidgetError(description: "the bundle's font \(src) is not in \(folder.path)")
            }
            if uiIndex == nil, family == first, entry["style"] == nil { uiIndex = fonts.count }
            fonts.append(Font(family: family, file: file))
        }
        if let uiIndex, uiIndex > 0 {
            let uiFont = fonts.remove(at: uiIndex)
            fonts.insert(uiFont, at: 0)
        }
        return fonts
    }
}

extension Application {
    /// The app with its interface's fonts: the interface face, and every face the bundle declares under its family -
    /// but those of the families in `deferring`, left for `addFonts` when they are first wanted (a host reads each
    /// face's file into memory as it registers it).
    public convenience init(name: String, resources: UIResources, deferring: Set<String> = []) throws {
        try self.init(name: name, uiFont: resources.uiFont?.path)
        for font in resources.fonts where !deferring.contains(font.family) {
            try addFont(file: font.path, family: font.family)
        }
    }

    /// The faces `resources` declares under `family` registered, for the windows open and those after. Once a family:
    /// a face registered again is kept twice.
    public func addFonts(_ family: String, of resources: UIResources) throws {
        for font in resources.faces(of: family) { try addFont(file: font.path, family: family) }
    }
}
