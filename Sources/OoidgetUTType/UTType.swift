@_exported public import Foundation

/// A kind of file, by identifier: as much of Apple's as apps and file panels ask for. The table behind it holds the kinds
/// below, with their file name extensions; there is no system database. Two are equal when their identifiers are.
public struct UTType: Hashable, Sendable {
    public let identifier: String
    /// The identifiers it conforms to beyond its own: every ancestor in the table, and those of a kind of the app's.
    public let conforming: [String]

    /// A kind of an app's own, or one of the table's. For an app's own, `parent` is what it conforms to; for one of the
    /// table's, what the table says (and `parent` too, if given).
    public init(exportedAs identifier: String, conformingTo parent: UTType? = nil) {
        self.identifier = identifier
        var ancestors = Self.ancestors(of: identifier)
        if let parent {
            for name in [parent.identifier] + parent.conforming where !ancestors.contains(name) {
                ancestors.append(name)
            }
        }
        conforming = ancestors
    }

    /// A kind by its identifier: those of the table, and any other as an exported one.
    public init?(_ identifier: String) {
        guard !identifier.isEmpty else { return nil }
        self.init(exportedAs: identifier)
    }

    /// The kind a file name extension names, among the table's; nil for another or one that is not a `supertype`.
    public init?(filenameExtension: String, conformingTo supertype: UTType = .data) {
        let ending = filenameExtension.lowercased()
        guard
            let found = Self.table.first(where: { $0.value.extensions.contains(ending) }).map({
                UTType(exportedAs: $0.key)
            }),
            found.conforms(to: supertype)
        else { return nil }
        self = found
    }

    public init?(mimeType: String, conformingTo supertype: UTType = .data) {
        guard
            let found = Self.table.first(where: { $0.value.mime == mimeType.lowercased() }).map({
                UTType(exportedAs: $0.key)
            }),
            found.conforms(to: supertype)
        else { return nil }
        self = found
    }

    public func conforms(to other: UTType) -> Bool {
        identifier == other.identifier || conforming.contains(other.identifier)
    }

    public static func == (a: UTType, b: UTType) -> Bool { a.identifier == b.identifier }
    public func hash(into hasher: inout Hasher) { hasher.combine(identifier) }

    /// The extensions files of this kind have, the first the one a new file gets.
    public var _extensions: [String] { Self.table[identifier]?.extensions ?? Self.declared[identifier] ?? [] }
    /// The app's own kinds, as its `Info.plist` declares them (`UTExportedTypeDeclarations`): what `Bundle.main` says.
    private static let declared: [String: [String]] = _declared(in: Bundle.main.infoDictionary ?? [:])
    static func _declared(in plist: Data) -> [String: [String]] {
        let all = (try? PropertyListSerialization.propertyList(from: plist, format: nil)) as? [String: Any]
        return _declared(in: all ?? [:])
    }
    private static func _declared(in all: [String: Any]) -> [String: [String]] {
        var found: [String: [String]] = [:]
        for kind in all["UTExportedTypeDeclarations"] as? [[String: Any]] ?? [] {
            let tags = kind["UTTypeTagSpecification"] as? [String: Any]
            if let name = kind["UTTypeIdentifier"] as? String,
                let endings = tags?["public.filename-extension"] as? [String]
            {
                found[name] = endings
            }
        }
        return found
    }
    /// The extensions of this kind and of every kind in the table that conforms to it: what a panel that allows the kind
    /// shows (`.image` shows png, jpg...).
    public var _allExtensions: [String] {
        var found = _extensions
        for (name, entry) in Self.table.sorted(by: { $0.key < $1.key })
        where name != identifier && Self.ancestors(of: name).contains(identifier) {
            for ending in entry.extensions where !found.contains(ending) { found.append(ending) }
        }
        return found
    }
    public var preferredFilenameExtension: String? { _extensions.first }
    public var preferredMIMEType: String? { Self.table[identifier]?.mime }
    public var isDynamic: Bool { false }

    private static func ancestors(of identifier: String) -> [String] {
        var found: [String] = []
        var queue = Self.table[identifier]?.parents ?? []
        while !queue.isEmpty {
            let next = queue.removeFirst()
            guard !found.contains(next) else { continue }
            found.append(next)
            queue += Self.table[next]?.parents ?? []
        }
        return found
    }

    private struct Entry {
        var parents: [String] = []
        var extensions: [String] = []
        var mime: String?
    }

    private static let table: [String: Entry] = [
        "public.item": Entry(),
        "public.directory": Entry(parents: ["public.item"]),
        "public.folder": Entry(parents: ["public.directory"]),
        "com.apple.package": Entry(parents: ["public.directory"]),
        "public.data": Entry(parents: ["public.item"]),
        "public.content": Entry(parents: ["public.item"]),
        "public.image": Entry(parents: ["public.data", "public.content"]),
        "public.png": Entry(parents: ["public.image"], extensions: ["png"], mime: "image/png"),
        "public.jpeg": Entry(parents: ["public.image"], extensions: ["jpg", "jpeg"], mime: "image/jpeg"),
        "com.compuserve.gif": Entry(parents: ["public.image"], extensions: ["gif"], mime: "image/gif"),
        "public.tiff": Entry(parents: ["public.image"], extensions: ["tiff", "tif"], mime: "image/tiff"),
        "public.heic": Entry(parents: ["public.image"], extensions: ["heic"], mime: "image/heic"),
        "org.webmproject.webp": Entry(parents: ["public.image"], extensions: ["webp"], mime: "image/webp"),
        "com.microsoft.bmp": Entry(parents: ["public.image"], extensions: ["bmp"], mime: "image/bmp"),
        "public.svg-image": Entry(parents: ["public.image", "public.xml"], extensions: ["svg"], mime: "image/svg+xml"),
        "public.audiovisual-content": Entry(parents: ["public.data", "public.content"]),
        "public.movie": Entry(parents: ["public.audiovisual-content"]),
        "com.apple.quicktime-movie": Entry(
            parents: ["public.movie"], extensions: ["mov", "qt"], mime: "video/quicktime"),
        "public.mpeg-4": Entry(parents: ["public.movie"], extensions: ["mp4"], mime: "video/mp4"),
        "public.mpeg": Entry(parents: ["public.movie"], extensions: ["mpg", "mpeg"], mime: "video/mpeg"),
        "public.audio": Entry(parents: ["public.audiovisual-content"]),
        "public.mp3": Entry(parents: ["public.audio"], extensions: ["mp3"], mime: "audio/mpeg"),
        "com.microsoft.waveform-audio": Entry(parents: ["public.audio"], extensions: ["wav"], mime: "audio/wav"),
        "public.text": Entry(parents: ["public.data", "public.content"]),
        "public.plain-text": Entry(parents: ["public.text"], extensions: ["txt", "text"], mime: "text/plain"),
        "public.utf8-plain-text": Entry(parents: ["public.plain-text"]),
        "public.json": Entry(parents: ["public.text"], extensions: ["json"], mime: "application/json"),
        "public.html": Entry(parents: ["public.text"], extensions: ["html", "htm"], mime: "text/html"),
        "public.xml": Entry(parents: ["public.text"], extensions: ["xml"], mime: "application/xml"),
        "public.source-code": Entry(parents: ["public.plain-text"]),
        "com.netscape.javascript-source": Entry(
            parents: ["public.source-code"], extensions: ["js", "mjs"], mime: "text/javascript"),
        "net.daringfireball.markdown": Entry(
            parents: ["public.plain-text"], extensions: ["md", "markdown"], mime: "text/markdown"),
        "com.adobe.pdf": Entry(
            parents: ["public.data", "public.content"], extensions: ["pdf"], mime: "application/pdf"),
        "com.pixar.universal-scene-description-mobile": Entry(parents: ["public.data"], extensions: ["usdz"]),
        "com.pixar.universal-scene-description": Entry(parents: ["public.data"], extensions: ["usd", "usda", "usdc"]),
        "public.zip-archive": Entry(parents: ["public.data"], extensions: ["zip"], mime: "application/zip"),
        "org.khronos.gltf": Entry(parents: ["public.data"], extensions: ["gltf"], mime: "model/gltf+json"),
        "org.khronos.glb": Entry(parents: ["public.data"], extensions: ["glb"], mime: "model/gltf-binary"),
    ]

    public static let item = UTType(exportedAs: "public.item")
    public static let directory = UTType(exportedAs: "public.directory")
    public static let folder = UTType(exportedAs: "public.folder")
    public static let package = UTType(exportedAs: "com.apple.package")
    public static let data = UTType(exportedAs: "public.data")
    public static let content = UTType(exportedAs: "public.content")
    public static let image = UTType(exportedAs: "public.image")
    public static let png = UTType(exportedAs: "public.png")
    public static let jpeg = UTType(exportedAs: "public.jpeg")
    public static let gif = UTType(exportedAs: "com.compuserve.gif")
    public static let tiff = UTType(exportedAs: "public.tiff")
    public static let heic = UTType(exportedAs: "public.heic")
    public static let heif = UTType(exportedAs: "public.heif")
    public static let webP = UTType(exportedAs: "org.webmproject.webp")
    public static let bmp = UTType(exportedAs: "com.microsoft.bmp")
    public static let svg = UTType(exportedAs: "public.svg-image")
    public static let audiovisualContent = UTType(exportedAs: "public.audiovisual-content")
    public static let movie = UTType(exportedAs: "public.movie")
    public static let video = UTType(exportedAs: "public.video")
    public static let quickTimeMovie = UTType(exportedAs: "com.apple.quicktime-movie")
    public static let mpeg4Movie = UTType(exportedAs: "public.mpeg-4")
    public static let mpeg = UTType(exportedAs: "public.mpeg")
    public static let audio = UTType(exportedAs: "public.audio")
    public static let mp3 = UTType(exportedAs: "public.mp3")
    public static let wav = UTType(exportedAs: "com.microsoft.waveform-audio")
    public static let text = UTType(exportedAs: "public.text")
    public static let plainText = UTType(exportedAs: "public.plain-text")
    public static let utf8PlainText = UTType(exportedAs: "public.utf8-plain-text")
    public static let json = UTType(exportedAs: "public.json")
    public static let html = UTType(exportedAs: "public.html")
    public static let xml = UTType(exportedAs: "public.xml")
    public static let sourceCode = UTType(exportedAs: "public.source-code")
    public static let javaScript = UTType(exportedAs: "com.netscape.javascript-source")
    public static let markdown = UTType(exportedAs: "net.daringfireball.markdown")
    public static let pdf = UTType(exportedAs: "com.adobe.pdf")
    public static let usdz = UTType(exportedAs: "com.pixar.universal-scene-description-mobile")
    public static let usd = UTType(exportedAs: "com.pixar.universal-scene-description")
    public static let zip = UTType(exportedAs: "public.zip-archive")
}
