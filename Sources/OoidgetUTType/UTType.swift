@_exported public import Foundation

/// A kind of file, by identifier: as much of Apple's as apps and file panels ask for. The table behind it holds the kinds
/// below, with their file name extensions; there is no system database.
public struct UTType: Hashable, Sendable {
    public let identifier: String
    public let conforming: [String]

    /// A kind of an app's own, or one of the table's; the parent's identifiers and its parents' are what it conforms to.
    public init(exportedAs identifier: String, conformingTo parent: UTType? = nil) {
        self.identifier = identifier
        let known = Self.table[identifier]?.parent.flatMap { Self.table[$0] != nil ? $0 : nil }
        conforming = parent.map { [$0.identifier] + $0.conforming } ?? known.map { Self.chain(from: $0) } ?? []
    }

    /// A kind by its identifier: those of the table, and any other as an exported one (as Apple's gives nil only for none).
    public init?(_ identifier: String) {
        guard !identifier.isEmpty else { return nil }
        self.init(exportedAs: identifier)
    }

    /// The kind a file name extension names, among the table's; nil for another.
    public init?(filenameExtension: String, conformingTo supertype: UTType = .data) {
        let ending = filenameExtension.lowercased()
        guard
            let found = Self.table.first(where: { $0.value.extensions.contains(ending) })
                .map({ UTType(exportedAs: $0.key) }),
            found.conforms(to: supertype)
        else { return nil }
        self = found
    }

    public init?(mimeType: String, conformingTo supertype: UTType = .data) {
        guard
            let found = Self.table.first(where: { $0.value.mime == mimeType.lowercased() })
                .map({ UTType(exportedAs: $0.key) }),
            found.conforms(to: supertype)
        else { return nil }
        self = found
    }

    public func conforms(to other: UTType) -> Bool {
        identifier == other.identifier || conforming.contains(other.identifier)
    }

    /// The extensions files of this kind have, the first the one a new file gets.
    public var _extensions: [String] { Self.table[identifier]?.extensions ?? [] }
    public var preferredFilenameExtension: String? { _extensions.first }
    public var preferredMIMEType: String? { Self.table[identifier]?.mime }
    public var isDynamic: Bool { false }

    private static func chain(from identifier: String) -> [String] {
        var found: [String] = []
        var next: String? = identifier
        while let current = next, !found.contains(current) {
            found.append(current)
            next = table[current]?.parent
        }
        return found
    }

    private struct Entry {
        var parent: String?
        var extensions: [String] = []
        var mime: String?
    }

    private static let table: [String: Entry] = [
        "public.item": Entry(),
        "public.directory": Entry(parent: "public.item"),
        "public.folder": Entry(parent: "public.directory"),
        "com.apple.package": Entry(parent: "public.directory"),
        "public.data": Entry(parent: "public.item"),
        "public.content": Entry(parent: "public.item"),
        "public.image": Entry(parent: "public.data"),
        "public.png": Entry(parent: "public.image", extensions: ["png"], mime: "image/png"),
        "public.jpeg": Entry(parent: "public.image", extensions: ["jpg", "jpeg"], mime: "image/jpeg"),
        "com.compuserve.gif": Entry(parent: "public.image", extensions: ["gif"], mime: "image/gif"),
        "public.tiff": Entry(parent: "public.image", extensions: ["tiff", "tif"], mime: "image/tiff"),
        "public.heic": Entry(parent: "public.image", extensions: ["heic"], mime: "image/heic"),
        "org.webmproject.webp": Entry(parent: "public.image", extensions: ["webp"], mime: "image/webp"),
        "com.microsoft.bmp": Entry(parent: "public.image", extensions: ["bmp"], mime: "image/bmp"),
        "public.svg-image": Entry(parent: "public.image", extensions: ["svg"], mime: "image/svg+xml"),
        "public.audiovisual-content": Entry(parent: "public.data"),
        "public.movie": Entry(parent: "public.audiovisual-content"),
        "com.apple.quicktime-movie": Entry(parent: "public.movie", extensions: ["mov", "qt"], mime: "video/quicktime"),
        "public.mpeg-4": Entry(parent: "public.movie", extensions: ["mp4"], mime: "video/mp4"),
        "public.mpeg": Entry(parent: "public.movie", extensions: ["mpg", "mpeg"], mime: "video/mpeg"),
        "public.audio": Entry(parent: "public.audiovisual-content"),
        "public.mp3": Entry(parent: "public.audio", extensions: ["mp3"], mime: "audio/mpeg"),
        "com.microsoft.waveform-audio": Entry(parent: "public.audio", extensions: ["wav"], mime: "audio/wav"),
        "public.text": Entry(parent: "public.content"),
        "public.plain-text": Entry(parent: "public.text", extensions: ["txt", "text"], mime: "text/plain"),
        "public.utf8-plain-text": Entry(parent: "public.plain-text"),
        "public.json": Entry(parent: "public.text", extensions: ["json"], mime: "application/json"),
        "public.html": Entry(parent: "public.text", extensions: ["html", "htm"], mime: "text/html"),
        "public.xml": Entry(parent: "public.text", extensions: ["xml"], mime: "application/xml"),
        "public.source-code": Entry(parent: "public.text"),
        "com.netscape.javascript-source": Entry(
            parent: "public.source-code", extensions: ["js", "mjs"], mime: "text/javascript"),
        "net.daringfireball.markdown": Entry(
            parent: "public.plain-text", extensions: ["md", "markdown"], mime: "text/markdown"),
        "com.adobe.pdf": Entry(parent: "public.content", extensions: ["pdf"], mime: "application/pdf"),
        "com.pixar.universal-scene-description-mobile": Entry(parent: "public.data", extensions: ["usdz"]),
        "com.pixar.universal-scene-description": Entry(parent: "public.data", extensions: ["usd", "usda", "usdc"]),
        "public.zip-archive": Entry(parent: "public.data", extensions: ["zip"], mime: "application/zip"),
        "org.khronos.gltf": Entry(parent: "public.data", extensions: ["gltf"], mime: "model/gltf+json"),
        "org.khronos.glb": Entry(parent: "public.data", extensions: ["glb"], mime: "model/gltf-binary"),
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
    public static let webP = UTType(exportedAs: "org.webmproject.webp")
    public static let bmp = UTType(exportedAs: "com.microsoft.bmp")
    public static let svg = UTType(exportedAs: "public.svg-image")
    public static let audiovisualContent = UTType(exportedAs: "public.audiovisual-content")
    public static let movie = UTType(exportedAs: "public.movie")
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
