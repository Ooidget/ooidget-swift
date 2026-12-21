// Metal Shading Language said again in GLSL 4.50, for the OpenGL device (GLDevice.swift): the part of the language
// that small shaders are written in. Everything stays on the line it was on, so what the GLSL compiler says names the
// lines of the Metal source.
//
// What it takes: scalar, vector and matrix types (float2, half4, int3, float3x3 ...), structs (their member defaults
// dropped), functions and their overloads, `thread`, `constant` and `device` (references as `inout`), Metal's maths
// (saturate, fmod, atan2, rsqrt, ...), `constexpr sampler` and a `texture2d` read with `sample`, `read`, `get_width` and
// `get_height` (textures are numbers in GLSL: a struct may hold one), and `vertex` and `fragment` entry points whose
// parameters carry [[stage_in]], [[vertex_id]], [[instance_id]], [[position]], [[front_facing]], [[point_coord]],
// [[buffer(n)]], [[texture(n)]] or [[sampler(n)]]. Not taken: kernels, templates, `as_type`, pointers outside an entry
// point's parameters, threadgroup memory, and vector comparisons (`a < b` on vectors).
//
// Layout: a struct's float3 is 16 bytes, as Metal's (a padding member follows it), so a buffer's struct is laid out as
// Metal lays it out, but for `bool` and `half` members, which are four bytes here: reflection gives the offsets used.
import Foundation

package enum MetalStage: Sendable { case vertex, fragment }

/// A buffer an entry point reads, as `MTLRenderPipelineReflection` tells of it.
package struct MetalBufferReflection: Sendable {
    package var name: String
    package var index: Int
    package var size: Int
    package var alignment: Int
    /// The struct's members by their Metal names, at their offsets here.
    package var members: [(name: String, offset: Int)]
}

/// A `vertex` or `fragment` function, as a whole GLSL stage of its own.
package struct MetalEntryPoint: Sendable {
    package var name: String
    package var stage: MetalStage
    package var glsl: String
    package var buffers: [MetalBufferReflection]
}

/// What the source does that this does not take, at its place in the source (lines and columns from 1).
package struct MetalTranslationError: Error, CustomStringConvertible, Sendable {
    package var line: Int
    package var column: Int
    package var message: String
    package var description: String { "program_source:\(line):\(column): error: \(message)" }
}

package enum MetalTranslation {
    /// The source's entry points, each as GLSL; the fragment stage's textures are units 0 to 15 and its buffers bindings
    /// 0 to 15, the vertex stage's from 16 (`GLDevice` binds them so).
    package static func translate(_ source: String) throws -> [MetalEntryPoint] {
        // (a shader comes with a document, from anyone: what it can ask of the translator is bounded)
        guard source.utf8.count <= sourceLimit else {
            throw MetalTranslationError(line: 1, column: 1, message: "the source is longer than \(sourceLimit) bytes")
        }
        // (GLSL ends a line at a CR too: one kind of end, so both read the same lines)
        let lines = source.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\n\r", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        if lines.contains("\\\n") {
            throw MetalTranslationError(line: 1, column: 1, message: "no line may be joined to the next with '\\' here")
        }
        // (GLSL wants an array's length written: an initializer says it as well as the brackets do)
        let sized = fillingArrayLengths(lines)
        let translator = Translator(sized)
        try translator.read()
        let entries = translator.functions.filter { $0.stage != nil }
        // (each is a whole stage of its own: Tango's shaders have two)
        guard entries.count <= entryLimit else {
            throw MetalTranslationError(
                line: 1, column: 1, message: "at most \(entryLimit) vertex and fragment functions")
        }
        return try entries.map { try translator.entry($0) }
    }

    /// GLSL wants an array's length written out. Where a declaration leaves it to its
    /// initializer (`float2 road[] = { … };`), the elements are counted and the brackets filled:
    /// `float2 road[65] = { … };`. Lines keep their lines; only the columns after it move.
    static func fillingArrayLengths(_ source: String) -> String {
        var out = ""
        out.reserveCapacity(source.count + 16)
        var i = source.startIndex
        let end = source.endIndex
        while i < end {
            let c = source[i]
            let next = source.index(after: i)
            if c == "/", next < end, source[next] == "/" {
                while i < end {
                    out.append(source[i])
                    i = source.index(after: i)
                    if source[source.index(before: i)] == "\n" { break }
                }
                continue
            }
            if c == "/", next < end, source[next] == "*" {
                out.append(c)
                out.append(source[next])
                i = source.index(after: next)
                while i < end {
                    out.append(source[i])
                    if source[i] == "*", source.index(after: i) < end, source[source.index(after: i)] == "/" {
                        out.append(source[source.index(after: i)])
                        i = source.index(after: source.index(after: i))
                        break
                    }
                    i = source.index(after: i)
                }
                continue
            }
            if c == "\"" || c == "'" {
                out.append(c)
                i = next
                while i < end {
                    let d = source[i]
                    out.append(d)
                    i = source.index(after: i)
                    if d == "\\", i < end {
                        out.append(source[i])
                        i = source.index(after: i)
                    } else if d == c {
                        break
                    }
                }
                continue
            }
            if c == "[" {
                var close = next
                while close < end, source[close].isWhitespace { close = source.index(after: close) }
                if close < end, source[close] == "]" {
                    var equals = source.index(after: close)
                    while equals < end, source[equals].isWhitespace { equals = source.index(after: equals) }
                    if equals < end, source[equals] == "=" {
                        var open = source.index(after: equals)
                        while open < end, source[open].isWhitespace { open = source.index(after: open) }
                        if open < end, source[open] == "{",
                            let counted = initializerCount(source, at: open),
                            (1...arrayLimit).contains(counted.count)
                        {
                            out += "[\(counted.count)]"
                            i = source.index(after: close)
                            continue
                        }
                    }
                }
            }
            out.append(c)
            i = next
        }
        return out
    }

    /// How many entries the initializer at `open` holds, and where its own `}` is: a comma
    /// outside the entries' brackets and parentheses separates two. A trailing comma adds none.
    static func initializerCount(_ source: String, at open: String.Index) -> (count: Int, close: String.Index)? {
        var i = source.index(after: open)
        let end = source.endIndex
        var depth = 0
        var count = 1
        var empty = true
        var trailingComma = false
        while i < end {
            let c = source[i]
            let next = source.index(after: i)
            if c == "/", next < end, source[next] == "/" {
                while i < end, source[i] != "\n" { i = source.index(after: i) }
                continue
            }
            if c == "/", next < end, source[next] == "*" {
                i = source.index(after: next)
                while i < end {
                    if source[i] == "*", source.index(after: i) < end, source[source.index(after: i)] == "/" {
                        i = source.index(after: source.index(after: i))
                        break
                    }
                    i = source.index(after: i)
                }
                continue
            }
            if c == "\"" || c == "'" {
                i = next
                while i < end {
                    let d = source[i]
                    i = source.index(after: i)
                    if d == "\\", i < end { i = source.index(after: i) } else if d == c { break }
                }
                empty = false
                trailingComma = false
                continue
            }
            switch c {
            case "{", "(", "[":
                depth += 1
                empty = false
                trailingComma = false
            case "}", ")", "]":
                if depth == 0 {
                    guard !empty else { return nil }
                    return (trailingComma ? count - 1 : count, i)
                }
                depth -= 1
                empty = false
                trailingComma = false
            case "," where depth == 0:
                count += 1
                trailingComma = true
            default:
                if !c.isWhitespace {
                    empty = false
                    trailingComma = false
                }
            }
            i = next
        }
        return nil
    }

    /// A GLSL compiler's log said as Metal's: "program_source:LINE:COLUMN: error: …" for each error it names (NVIDIA's
    /// "0(12) : error C1008: …" and Mesa's "0:12(5): error: …"), or the log as it is when it names none.
    package static func metalLog(_ log: String) -> String {
        var said: [String] = []
        for line in log.split(separator: "\n") {
            let text = String(line)
            if let found = text.firstMatch(of: #/^\d+\((\d+)\) : error \w*: ?(.*)$/#) {
                said.append("program_source:\(found.1):1: error: \(found.2)")
            } else if let found = text.firstMatch(of: #/^\d+:(\d+)\((\d+)\): error: ?(.*)$/#) {
                said.append("program_source:\(found.1):\(found.2): error: \(found.3)")
            }
        }
        return said.isEmpty ? log : said.joined(separator: "\n")
    }

    /// The longest source taken, the largest buffer a function may declare, and the longest array in one.
    static let sourceLimit = 256 * 1024
    static let bufferLimit = 64 * 1024
    static let arrayLimit = 4096
    /// How many turns all of a shader's loops may take for one pixel: Metal stops a shader that runs too long, where
    /// OpenGL would hang the GPU.
    static let loopLimit = 131_072
    static let entryLimit = 16
    static let callLimit = 4096
    static let macroLimit = 200
    static let writtenLimit = 65536

    /// Texture units and buffer bindings of the vertex stage start here.
    package static let vertexBase = 16
}

// MARK: Tokens

struct MetalToken {
    enum Kind { case word, number, symbol, space, comment, directive }
    var kind: Kind
    var text: String
    var line: Int
    var column: Int
}

private let symbols3: Set<String> = ["<<=", ">>="]
private let symbols2: Set<String> = [
    "<<", ">>", "<=", ">=", "==", "!=", "&&", "||", "++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "->",
    "::",
]

func metalTokens(_ source: String) -> [MetalToken] {
    let c = Array(source.unicodeScalars)
    var out: [MetalToken] = []
    var i = 0
    var line = 1
    var column = 1
    var lineStart = true
    func isWordStart(_ s: Unicode.Scalar) -> Bool { s == "_" || s.properties.isAlphabetic }
    func isWordPart(_ s: Unicode.Scalar) -> Bool { isWordStart(s) || ("0"..."9").contains(s) }
    func isDigit(_ s: Unicode.Scalar) -> Bool { ("0"..."9").contains(s) }
    func emit(_ kind: MetalToken.Kind, _ end: Int) {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: c[i..<end])
        out.append(MetalToken(kind: kind, text: String(scalars), line: line, column: column))
        for s in c[i..<end] {
            if s == "\n" {
                line += 1
                column = 1
            } else {
                column += 1
            }
        }
        i = end
    }
    while i < c.count {
        let s = c[i]
        let next = i + 1 < c.count ? c[i + 1] : "\0"
        if s == " " || s == "\t" || s == "\r" || s == "\n" {
            var j = i
            var newline = false
            while j < c.count, c[j] == " " || c[j] == "\t" || c[j] == "\r" || c[j] == "\n" {
                if c[j] == "\n" { newline = true }
                j += 1
            }
            emit(.space, j)
            if newline { lineStart = true }
            continue
        }
        if s == "/", next == "/" {
            var j = i
            while j < c.count, c[j] != "\n" { j += 1 }
            emit(.comment, j)
            continue
        }
        if s == "/", next == "*" {
            var j = i + 2
            while j + 1 < c.count, !(c[j] == "*" && c[j + 1] == "/") { j += 1 }
            emit(.comment, min(j + 2, c.count))
            continue
        }
        if s == "#", lineStart {
            var j = i
            while j < c.count, c[j] != "\n" || (j > i && c[j - 1] == "\\") { j += 1 }
            emit(.directive, j)
            continue
        }
        lineStart = false
        if isWordStart(s) {
            var j = i
            while j < c.count, isWordPart(c[j]) { j += 1 }
            emit(.word, j)
        } else if isDigit(s) || (s == "." && isDigit(next)) {
            var j = i
            while j < c.count {
                let d = c[j]
                if isWordPart(d) || d == "." {
                    j += 1
                } else if d == "+" || d == "-", j > i, "eEpP".unicodeScalars.contains(c[j - 1]),
                    !(c[i] == "0" && i + 1 < c.count && "xX".unicodeScalars.contains(c[i + 1])
                        && "eE".unicodeScalars.contains(c[j - 1]))
                {
                    j += 1
                } else {
                    break
                }
            }
            emit(.number, j)
        } else {
            var length = 1
            if i + 3 <= c.count, symbols3.contains(String(String.UnicodeScalarView(c[i..<i + 3]))) {
                length = 3
            } else if i + 2 <= c.count, symbols2.contains(String(String.UnicodeScalarView(c[i..<i + 2]))) {
                length = 2
            }
            emit(.symbol, i + length)
        }
    }
    return out
}

// MARK: Types

private let vectorBases: [String: String] = [
    "float": "vec", "half": "vec", "int": "ivec", "short": "ivec", "char": "ivec", "uint": "uvec", "ushort": "uvec",
    "uchar": "uvec", "bool": "bvec",
]
private let scalars: [String: String] = [
    "float": "float", "half": "float", "int": "int", "short": "int", "char": "int", "int8_t": "int", "int16_t": "int",
    "int32_t": "int", "uint": "uint", "ushort": "uint", "uchar": "uint", "uint8_t": "uint", "uint16_t": "uint",
    "uint32_t": "uint", "size_t": "uint", "bool": "bool", "void": "void", "sampler": "int",
]

/// The GLSL type for a Metal type's name, nil for a name that is no built-in type (a struct's, kept as it is).
func glslType(_ metal: String) -> String? {
    if let scalar = scalars[metal] { return scalar }
    // floatCxR, halfCxR: C columns of R rows
    for element in ["float", "half"] where metal.hasPrefix(element) {
        let rest = metal.dropFirst(element.count)
        guard let x = rest.firstIndex(of: "x") else { continue }
        let columns = rest[..<x]
        let rows = rest[rest.index(after: x)...]
        if let c = Int(columns), let r = Int(rows), (2...4).contains(c), (2...4).contains(r) {
            return c == r ? "mat\(c)" : "mat\(c)x\(r)"
        }
    }
    if let last = metal.last, let n = Int(String(last)), (2...4).contains(n) {
        let base = String(metal.dropLast())
        if let vector = vectorBases[base] { return vector + String(n) }
    }
    return nil
}

private let textureTypes: Set<String> = [
    "texture1d", "texture2d", "texture3d", "texturecube", "texture2d_array", "texture2d_ms", "depth2d",
    "depth2d_array", "depthcube", "texture1d_array", "texturecube_array", "depth2d_ms",
]

private let functionNames: [String: String] = [
    "atan2": "atan", "rsqrt": "inversesqrt", "dfdx": "dFdx", "dfdy": "dFdy", "powr": "pow", "fmin": "min",
    "fmax": "max", "fabs": "abs", "rint": "roundEven", "popcount": "bitCount", "mad": "fma",
]

/// GLSL's keywords and reserved words that Metal lets a program use as names (Metal's own keywords are dealt with
/// before this), and GLSL's type names, which a Metal program may use as names too.
private let reserved: Set<String> = [
    "attribute", "uniform", "varying", "buffer", "shared", "coherent", "volatile", "restrict", "readonly",
    "writeonly", "atomic_uint", "layout", "centroid", "flat", "smooth", "noperspective", "patch", "sample",
    "subroutine", "in", "out", "inout", "invariant", "precise", "discard", "lowp", "mediump", "highp", "precision",
    "common", "partition", "active", "asm", "class", "union", "enum", "typedef", "template", "this", "resource",
    "goto", "noinline", "public", "extern", "external", "interface", "long", "fixed", "unsigned", "superp", "input",
    "output", "filter", "sizeof", "cast", "namespace", "double", "dvec2", "dvec3", "dvec4", "vec2", "vec3", "vec4",
    "ivec2", "ivec3", "ivec4", "uvec2", "uvec3", "uvec4", "bvec2", "bvec3", "bvec4", "mat2", "mat3", "mat4",
    "mat2x2", "mat2x3", "mat2x4", "mat3x2", "mat3x3", "mat3x4", "mat4x2", "mat4x3", "mat4x4", "sampler1D",
    "sampler2D", "sampler3D", "samplerCube", "image2D", "texture", "hvec2", "hvec3", "hvec4", "fvec2", "fvec3",
    "fvec4", "dmat2", "dmat3", "dmat4", "main",
]

// MARK: Reading the source

private final class Translator {
    struct Member {
        var metalType: String
        var type: String
        var name: String
        var glslName: String
        var count: Int?
        var attributes: [String]
        var semicolon: Int
        /// The ',' after this name, when the declaration names more.
        var comma: Int
    }
    struct StructInfo {
        var name: String
        var members: [Member]
    }
    struct Parameter {
        var type: String
        var metalType: String
        var name: String
        var reference: Bool
        var pointer: Bool
        var constant: Bool
        var attributes: [String]
        var first: Int
        var ampersand: Int?
    }
    struct Function {
        var name: String
        var stage: MetalStage?
        var kernel: Bool
        var returnType: String
        var headStart: Int
        var bodyOpen: Int?
        var end: Int
        var parameters: [Parameter]
    }

    let tokens: [MetalToken]
    /// The significant tokens (words, numbers, symbols), as indices into `tokens`.
    let sig: [Int]
    /// What each token becomes.
    var out: [String]
    var match: [Int: Int] = [:]
    var structs: [String: StructInfo] = [:]
    var structSizes: [String: (size: Int, alignment: Int)] = [:]
    var functions: [Function] = []
    var attributes: [(start: Int, end: Int)] = []
    /// Each attribute's end by its start.
    var attributeEnds: [Int: Int] = [:]

    init(_ source: String) {
        let all = metalTokens(source)
        tokens = all
        sig = all.indices.filter {
            switch all[$0].kind {
            case .word, .number, .symbol: true
            default: false
            }
        }
        out = all.map(\.text)
    }

    func text(_ k: Int) -> String { k >= 0 && k < sig.count ? tokens[sig[k]].text : "" }
    func isWord(_ k: Int) -> Bool { k >= 0 && k < sig.count && tokens[sig[k]].kind == .word }
    func fail(_ k: Int, _ message: String) -> MetalTranslationError {
        let token = k >= 0 && k < sig.count ? tokens[sig[k]] : tokens.last
        var line = token?.line ?? 1
        // (counted as the compiler counts: from the last `#line N` before it)
        let directive = tokens.last {
            $0.kind == .directive && $0.line < line && $0.text.dropFirst().drop(while: \.isWhitespace).hasPrefix("line")
        }
        if let directive, let first = directive.text.split(whereSeparator: \.isWhitespace).compactMap({ Int($0) }).first
        {
            line = first + line - directive.line - 1
        }
        return MetalTranslationError(line: line, column: token?.column ?? 1, message: message)
    }
    /// What a token becomes is nothing but its line breaks.
    func blank(_ index: Int) {
        out[index] = String(repeating: "\n", count: tokens[index].text.filter { $0 == "\n" }.count)
    }
    func blankSig(_ k: Int) { blank(sig[k]) }
    /// Every token from significant `from` through `to`, the spaces between them kept.
    func blankRange(_ from: Int, _ to: Int) {
        guard from <= to else { return }
        for index in sig[from]...sig[to] where tokens[index].kind != .space { blank(index) }
    }

    func read() throws {
        try matchBrackets()
        try readDirectives()
        findAttributes()
        // (words first: what the rest blanks or rewrites stays so)
        mapWords()
        try scanTopLevel()
        try boundExpansion()
        try rewriteSamplers()
        try rewriteTextureCalls()
        try rewriteCasts()
        try boundLoops()
        for (start, end) in attributes { blankRange(start, end) }
        rewriteStructs()
        for function in functions where function.stage == nil { try rewriteParameters(function) }
    }

    /// Nothing reaches GLSL that the translator has not read as GLSL will. Comments are blanked. `#include` and
    /// `#pragma` are dropped, `#line` and `#error` go on, and a `#define` only of a constant: a name in capitals (none
    /// of GLSL's or the translator's own is), no parameters, and a body of numbers, operators, constructors
    /// (`float3(...)`) and constants defined above it, short once those are written out. Anything else is refused:
    /// `#extension` would open what GLSL otherwise forbids, pointers among it; a condition could hide what was read;
    /// and what a macro with parameters unfolds into cannot be bounded by looking at it.
    func readDirectives() throws {
        /// Each constant's length in words, once the constants it names are written out.
        var constants: [String: Int] = [:]
        var written = 0
        for index in tokens.indices {
            let token = tokens[index]
            func refuse(_ message: String) -> MetalTranslationError {
                MetalTranslationError(line: token.line, column: token.column, message: message)
            }
            if token.kind == .comment { blank(index) }
            if token.kind == .word, let words = constants[token.text] {
                written += words
                if written > MetalTranslation.writtenLimit { throw refuse("the constants used here come to too much") }
            }
            // (a `#` that starts no line, or a `\`: GLSL may read them as a directive or join the lines about them)
            if token.kind == .symbol, token.text == "#" || token.text == "\\" {
                throw refuse("no '\(token.text)' here")
            }
            guard token.kind == .directive else { continue }
            let body = token.text.dropFirst().drop(while: \.isWhitespace)
            let name = body.prefix(while: \.isLetter)
            if name == "include" || name == "pragma" {
                blank(index)
                continue
            }
            let parts = metalTokens(String(body.dropFirst(name.count))).filter {
                $0.kind != .space && $0.kind != .comment
            }
            if name == "line" || name == "error" {
                guard parts.allSatisfy({ $0.kind == .number || ($0.kind == .word && name == "error") }) else {
                    throw refuse("#\(name) takes numbers\(name == "error" ? " and words" : "") here")
                }
                out[index] = "#\(name) " + parts.map(\.text).joined(separator: " ")
                continue
            }
            guard name == "define" else { throw refuse("no #\(name) here") }
            func isConstant(_ word: String) -> Bool {
                !word.hasPrefix("GL_") && !word.contains("__") && word.contains(where: \.isUppercase)
                    && word.allSatisfy { $0.isUppercase || $0.isNumber || $0 == "_" }
            }
            guard let macro = parts.first, macro.kind == .word, isConstant(macro.text) else {
                throw refuse("a #define names a constant in capitals here")
            }
            // (`NAME(` with nothing between them is a macro with parameters)
            let after = body.dropFirst(name.count).drop(while: \.isWhitespace).dropFirst(macro.text.count)
            if after.first == "(" { throw refuse("no macros with parameters here: write a function") }
            var said: [String] = []
            var length = 0
            var depth = 0
            for (position, part) in parts.enumerated().dropFirst() {
                length += 1
                switch part.kind {
                case .number: said.append(number(part.text))
                case .word:
                    if let words = constants[part.text] {
                        length += words
                        said.append(part.text)
                    } else if let type = glslType(part.text), position + 1 < parts.count,
                        parts[position + 1].text == "("
                    {
                        said.append(type)
                    } else {
                        throw refuse(
                            "a constant is made of numbers, constructors and constants above it, not '\(part.text)'")
                    }
                default:
                    guard
                        ["+", "-", "*", "/", "%", "(", ")", ",", ".", "<<", ">>", "&", "|", "^", "~"].contains(
                            part.text)
                    else { throw refuse("no '\(part.text)' in a constant here") }
                    if part.text == "(" { depth += 1 }
                    if part.text == ")" { depth -= 1 }
                    if depth < 0 { throw refuse("a constant closes its brackets") }
                    said.append(part.text)
                }
                if length > MetalTranslation.macroLimit { throw refuse("a constant is short here") }
            }
            if depth != 0 { throw refuse("a constant closes its brackets") }
            constants[macro.text] = length
            out[index] = "#define \(macro.text) " + said.joined(separator: " ")
        }
    }

    /// A number as GLSL writes it: no `f` or `h` after one.
    func number(_ t: String) -> String {
        guard !t.hasPrefix("0x"), !t.hasPrefix("0X"), let last = t.last else { return t }
        if t.contains(".") || t.contains("e") || t.contains("E"), "fFhH".contains(last) { return String(t.dropLast()) }
        if "hH".contains(last) { return String(t.dropLast()) + ".0" }
        return t
    }

    /// What a few lines could ask for is bounded. A function called twice by one that is called twice by another runs
    /// 2^n times with no loop to count: a function makes at most `callLimit` calls, counting those its callees make.
    /// An array is one number long, written out, and a source's arrays come to at most `bufferLimit` bytes.
    func boundExpansion() throws {
        try boundArrays()
        // (by function, not by name: an overload may call another of its name)
        var named: [String: [Int]] = [:]
        for (index, function) in functions.enumerated() where function.bodyOpen != nil {
            named[function.name, default: []].append(index)
        }
        var called: [Int: [String]] = [:]
        for (index, function) in functions.enumerated() {
            guard let open = function.bodyOpen else { continue }
            called[index] = (open..<function.end).compactMap {
                isWord($0) && text($0 + 1) == "(" && text($0 - 1) != "." && named[text($0)] != nil ? text($0) : nil
            }
        }
        var costs: [Int: Int] = [:]
        var under: Set<Int> = []
        func cost(_ index: Int) throws -> Int {
            if let known = costs[index] { return known }
            let head = functions[index].headStart
            // (GLSL has no recursion either)
            guard under.count < 64, under.insert(index).inserted else {
                throw fail(head, "functions here call no deeper than 64, and none itself")
            }
            var all = 0
            for callee in called[index] ?? [] {
                var most = 0
                for other in named[callee] ?? [] where !under.contains(other) { most = max(most, try cost(other)) }
                all += 1 + most
                if all > MetalTranslation.callLimit {
                    throw fail(head, "'\(functions[index].name)' makes more than \(MetalTranslation.callLimit) calls")
                }
            }
            under.remove(index)
            costs[index] = all
            return all
        }
        for index in called.keys.sorted() { _ = try cost(index) }
    }

    func boundArrays() throws {
        func isType(_ k: Int) -> Bool {
            isWord(k) && (glslType(text(k)) != nil || structs[text(k)] != nil || textureTypes.contains(text(k)))
        }
        // a struct is declared by itself, outside any function: what it declares is then always of a known type
        var inStruct: Set<Int> = []
        for k in sig.indices where text(k) == "struct" {
            guard structs[text(k + 1)] != nil, text(k + 2) == "{", let close = match[k + 2], text(close + 1) == ";",
                !functions.contains(where: { $0.headStart < k && k < $0.end })
            else { throw fail(k, "a struct is declared on its own, outside functions: struct Name { ... };") }
            inStruct.formUnion(k...close)
        }
        /// A length, written out: `[8]`, and only one.
        func length(at k: Int) throws -> Int {
            guard let length = Int(text(k + 1)), text(k + 2) == "]",
                (1...MetalTranslation.arrayLimit).contains(length), text(k + 3) != "["
            else { throw fail(k, "an array here holds a number of 1 to \(MetalTranslation.arrayLimit) elements") }
            return length
        }
        var bytes = 0
        var k = 0
        while k < sig.count {
            guard isType(k) else {
                k += 1
                continue
            }
            if text(k + 1) == "[", attributeEnds[k + 1] == nil {
                throw fail(k, "an array's length follows its name here")
            }
            var name = k + 1
            var after = k + 1
            // each variable this type declares: `float a[2], b = 1.0, c[3];`. Every one is counted, an array or not;
            // a struct's members are sized with their struct.
            while isWord(name), text(name + 1) != "(" {
                var next = name + 1
                var count: Int?
                if text(next) == "[", attributeEnds[next] == nil {
                    count = try length(at: next)
                    next += 3
                }
                if !inStruct.contains(name) {
                    bytes += layout(of: glslType(text(k)) ?? text(k), count: count).size
                    if bytes > MetalTranslation.bufferLimit {
                        throw fail(
                            name, "a shader's variables here come to at most \(MetalTranslation.bufferLimit) bytes")
                    }
                }
                if text(next) == "=" {
                    while next < sig.count, ![",", ";", ")", "}"].contains(text(next)) {
                        if let close = match[next], ["(", "[", "{"].contains(text(next)) { next = close }
                        next += 1
                    }
                }
                after = next
                guard text(next) == ",", isWord(next + 1), !isType(next + 1) else { break }
                name = next + 1
            }
            // (on from where this one ended: nothing is read twice)
            k = max(after, k + 1)
        }
    }

    /// Every loop's condition also counts a turn against the pixel's budget, on the line it is on.
    func boundLoops() throws {
        for k in sig.indices where isWord(k) && ["for", "while", "goto"].contains(text(k)) {
            if text(k) == "goto" { throw fail(k, "no goto here") }
            // (one a macro would complete could not be counted)
            guard text(k + 1) == "(", let close = match[k + 1] else { throw fail(k, "'\(text(k))' is followed by '('") }
            var from = k + 2
            var to = close
            if text(k) == "for" {
                var semicolons: [Int] = []
                var j = k + 2
                while j < close {
                    if let other = match[j], ["(", "[", "{"].contains(text(j)) { j = other }
                    if text(j) == ";" { semicolons.append(j) }
                    j += 1
                }
                guard semicolons.count == 2 else { throw fail(k, "a for loop has two ';' here") }
                (from, to) = (semicolons[0] + 1, semicolons[1])
            }
            if from == to {
                out[sig[to]] = " mtl_turn()" + out[sig[to]]
            } else {
                out[sig[from]] = "mtl_turn() && (" + out[sig[from]]
                out[sig[to - 1]] += ")"
            }
        }
    }

    func matchBrackets() throws {
        var open: [Int] = []
        let pairs: [String: String] = [")": "(", "]": "[", "}": "{"]
        for k in sig.indices {
            let t = text(k)
            if t == "(" || t == "[" || t == "{" {
                open.append(k)
            } else if let opener = pairs[t] {
                guard let last = open.popLast(), text(last) == opener else { throw fail(k, "unbalanced '\(t)'") }
                match[last] = k
                match[k] = last
            }
        }
        if let last = open.last { throw fail(last, "'\(text(last))' is never closed") }
    }

    func findAttributes() {
        var k = 0
        while k + 1 < sig.count {
            if text(k) == "[", text(k + 1) == "[", let close = match[k + 1], text(close + 1) == "]" {
                attributes.append((k, close + 1))
                attributeEnds[k] = close + 1
                k = close + 2
            } else {
                k += 1
            }
        }
    }

    /// The attribute starting at significant `k`, as its words ("buffer(1)", "stage_in"), when one starts there.
    func attribute(at k: Int) -> (text: String, end: Int)? {
        guard let end = attributeEnds[k] else { return nil }
        return ((k + 2..<end - 1).map { text($0) }.joined(), end)
    }

    func scanTopLevel() throws {
        var k = 0
        while k < sig.count {
            let word = text(k)
            if word == "struct", isWord(k + 1), text(k + 2) == "{", let close = match[k + 2] {
                try readStruct(name: text(k + 1), open: k + 2, close: close)
                k = text(close + 1) == ";" ? close + 2 : close + 1
                continue
            }
            if word == "using" {
                var end = k
                while end < sig.count, text(end) != ";" { end += 1 }
                blankRange(k, min(end, sig.count - 1))
                k = end + 1
                continue
            }
            if word == ";" {
                k += 1
                continue
            }
            if word == "constexpr" || word == "constant" {
                // (a constant, a sampler among them: through its ";")
                var end = k
                while end < sig.count, text(end) != ";" {
                    if let close = match[end], ["(", "[", "{"].contains(text(end)) { end = close }
                    end += 1
                }
                k = end + 1
                continue
            }
            // a declaration: a function's head reaches its "(", a variable's its "=", "[" or ";"
            var j = k
            while j < sig.count {
                if let end = attributeEnds[j] {
                    j = end + 1
                    continue
                }
                let t = text(j)
                if t == "(" || t == ";" || t == "=" || t == "{" { break }
                if t == "<", let end = templateEnd(j) {
                    j = end + 1
                    continue
                }
                j += 1
            }
            if text(j) == "(", j > k, isWord(j - 1), let close = match[j] {
                try readFunction(head: k, name: j - 1, open: j, close: close)
                k = (functions.last?.end ?? close) + 1
                continue
            }
            // (a variable: through its ";" at this depth)
            while j < sig.count, text(j) != ";" {
                if let close = match[j], ["(", "[", "{"].contains(text(j)) { j = close }
                j += 1
            }
            k = j + 1
        }
    }

    /// The ">" closing a template's "<" at `k` (texture2d<float, access::read>), when there is one before a ";".
    func templateEnd(_ k: Int) -> Int? {
        var depth = 0
        var j = k
        while j < min(sig.count, k + 32) {
            switch text(j) {
            case "<": depth += 1
            case ">":
                depth -= 1
                if depth == 0 { return j }
            case ">>":
                depth -= 2
                if depth <= 0 { return j }
            case ";", "{", "}", "(", ")": return nil
            default: break
            }
            j += 1
        }
        return nil
    }

    /// A type's words from `from` up to (not through) `to`: its Metal spelling and its GLSL one.
    func typeName(_ from: Int, _ to: Int) -> (metal: String, glsl: String) {
        let words = (from..<to).map { text($0) }.filter {
            !["const", "constant", "device", "thread", "threadgroup", "static", "inline", "metal", "::"].contains($0)
        }
        guard let first = words.first else { return ("", "") }
        if textureTypes.contains(first) { return (words.joined(), "int") }
        return (first, glslType(first) ?? first)
    }

    func readStruct(name: String, open: Int, close: Int) throws {
        var members: [Member] = []
        var k = open + 1
        while k < close {
            var end = k
            while end < close, text(end) != ";" {
                if let other = match[end], ["(", "[", "{"].contains(text(end)) { end = other }
                end += 1
            }
            guard end < close else { throw fail(k, "a struct's member ends with ';'") }
            let declared = (k..<end).first { text($0) == "=" } ?? end
            // (an attribute, as a vertex stage's [[attribute(0)]], is not a call)
            var call = false
            var scan = k
            while scan < declared {
                if let found = attribute(at: scan) {
                    scan = found.end + 1
                    continue
                }
                if text(scan) == "(" {
                    call = true
                    break
                }
                scan += 1
            }
            if text(k) == "struct" || call {
                throw fail(k, "a struct's own functions and types are not taken here")
            }
            // type name [count] [[attributes]] [= default], name ...;
            var declarators: [(name: Int, count: Int?, attributes: [String])] = []
            var typeEnd: Int?
            var j = k
            while j < end {
                if let found = attribute(at: j) {
                    if !declarators.isEmpty { declarators[declarators.count - 1].attributes.append(found.text) }
                    j = found.end + 1
                    continue
                }
                let t = text(j)
                if t == "<", let close = templateEnd(j) {
                    j = close + 1
                    continue
                }
                if t == "=" {
                    // (a default, which GLSL's members cannot have: dropped)
                    var stop = j
                    var next = j + 1
                    while next < end, text(next) != "," {
                        if let close = match[next], ["(", "[", "{"].contains(text(next)) { next = close }
                        stop = next
                        next += 1
                    }
                    blankRange(j, stop)
                    j = stop + 1
                    continue
                }
                let following = text(j + 1)
                if isWord(j), j > k, ["[", ",", "=", ";"].contains(following) || attribute(at: j + 1) != nil {
                    if typeEnd == nil { typeEnd = j }
                    var count: Int?
                    var next = j + 1
                    if following == "[", attribute(at: j + 1) == nil, let close = match[j + 1] {
                        guard let length = Int(text(j + 2)), (1...MetalTranslation.arrayLimit).contains(length) else {
                            throw fail(
                                j + 2, "an array here holds a number of 1 to \(MetalTranslation.arrayLimit) elements")
                        }
                        count = length
                        next = close + 1
                    }
                    declarators.append((j, count, []))
                    j = next
                    continue
                }
                j += 1
            }
            guard let typeEnd, !declarators.isEmpty else { throw fail(k, "a struct's member has a type and a name") }
            let type = typeName(k, typeEnd)
            for declarator in declarators {
                var comma = declarator.name
                while comma < end, text(comma) != "," {
                    if let other = match[comma], ["(", "[", "{"].contains(text(comma)) { comma = other }
                    comma += 1
                }
                let memberName = text(declarator.name)
                members.append(
                    Member(
                        metalType: type.metal, type: type.glsl, name: memberName, glslName: renamed(memberName),
                        count: declarator.count, attributes: declarator.attributes, semicolon: end,
                        comma: comma))
            }
            k = end + 1
        }
        guard structs[name] == nil else { throw fail(open - 1, "two structs named '\(name)'") }
        // (its size, from those declared before it: a struct holding itself, or one not yet declared, is refused)
        var offset = 0
        var alignment = 4
        for member in members {
            if member.type == name { throw fail(open - 1, "a struct cannot hold itself") }
            let part = layout(of: member.type, count: member.count)
            offset = (offset + part.alignment - 1) / part.alignment * part.alignment + part.size
            alignment = max(alignment, part.alignment)
            guard offset <= MetalTranslation.bufferLimit else {
                throw fail(open - 1, "a struct here holds at most \(MetalTranslation.bufferLimit) bytes")
            }
        }
        structSizes[name] = ((offset + alignment - 1) / alignment * alignment, alignment)
        structs[name] = StructInfo(name: name, members: members)
    }

    func readFunction(head: Int, name: Int, open: Int, close: Int) throws {
        var stage: MetalStage?
        var kernel = false
        var typeStart = head
        var k = head
        while k < name {
            if let end = attributeEnds[k] {
                k = end + 1
                typeStart = k
                continue
            }
            switch text(k) {
            case "vertex": stage = .vertex
            case "fragment": stage = .fragment
            case "kernel": kernel = true
            case "static", "inline": break
            default:
                k = name
                continue
            }
            k += 1
            typeStart = k
        }
        if text(typeStart) == "template" { throw fail(typeStart, "templates are not taken here") }
        let returnType = typeName(typeStart, name).glsl
        var parameters: [Parameter] = []
        var start = open + 1
        if close > start, !(close == start + 1 && text(start) == "void") {
            var j = start
            while j <= close {
                if j == close || text(j) == "," {
                    parameters.append(try readParameter(start, j))
                    start = j + 1
                } else if text(j) == "<", let end = templateEnd(j) {
                    j = end
                } else if let other = match[j], ["(", "["].contains(text(j)) {
                    j = other
                }
                j += 1
            }
        }
        var after = close + 1
        while let end = attributeEnds[after] { after = end + 1 }
        var bodyOpen: Int?
        var end = after
        if text(after) == "{", let bodyClose = match[after] {
            bodyOpen = after
            end = bodyClose
        } else if text(after) != ";" {
            throw fail(after, "a function's parameters are followed by its body or ';'")
        }
        functions.append(
            Function(
                name: text(name), stage: stage, kernel: kernel, returnType: returnType, headStart: head,
                bodyOpen: bodyOpen, end: end, parameters: parameters))
        if kernel { throw fail(head, "kernel functions are not taken here: only vertex and fragment ones") }
    }

    func readParameter(_ from: Int, _ to: Int) throws -> Parameter {
        var words: [Int] = []
        var found: [String] = []
        var reference = false
        var pointer = false
        var ampersand: Int?
        var constant = false
        var k = from
        while k < to {
            if let a = attribute(at: k) {
                found.append(a.text)
                k = a.end + 1
                continue
            }
            switch text(k) {
            case "&":
                reference = true
                ampersand = k
            case "*": pointer = true
            case "const", "constant": constant = true
            case "<": if let end = templateEnd(k) { k = end }
            default: if isWord(k) { words.append(k) }
            }
            k += 1
        }
        guard let nameIndex = words.last, words.count >= 2 else {
            throw fail(from, "a parameter has a type and a name")
        }
        let type = typeName(from, nameIndex)
        return Parameter(
            type: type.glsl, metalType: type.metal, name: renamed(text(nameIndex)), reference: reference,
            pointer: pointer, constant: constant, attributes: found, first: from, ampersand: ampersand)
    }

    // MARK: Rewriting

    func renamed(_ name: String) -> String {
        if reserved.contains(name) { return name + "_" }
        if name.hasPrefix("gl_") || name.hasPrefix("mtl_") { return "user_" + name }
        return name
    }

    /// Each word as GLSL says it: types, Metal's maths, qualifiers, names GLSL keeps for itself; numbers' suffixes.
    func mapWords() {
        var k = 0
        while k < sig.count {
            let index = sig[k]
            let token = tokens[index]
            if token.kind == .number {
                out[index] = number(token.text)
                k += 1
                continue
            }
            guard token.kind == .word else {
                k += 1
                continue
            }
            let word = token.text
            if ["metal", "fast", "precise"].contains(word), text(k + 1) == "::" {
                blankSig(k)
                blankSig(k + 1)
                k += 2
                continue
            }
            if textureTypes.contains(word) {
                out[index] = "int"
                if text(k + 1) == "<", let end = templateEnd(k + 1) {
                    blankRange(k + 1, end)
                    k = end + 1
                    continue
                }
            } else if word == "discard_fragment", text(k + 1) == "(", text(k + 2) == ")" {
                out[index] = "discard"
                blankSig(k + 1)
                blankSig(k + 2)
                k += 3
                continue
            } else if ["static", "inline", "thread", "device", "threadgroup", "vertex", "fragment"].contains(word) {
                blank(index)
            } else if word == "constant" || word == "constexpr" {
                out[index] = "const"
            } else if let type = glslType(word) {
                out[index] = type
            } else if let function = functionNames[word], text(k + 1) == "(" {
                out[index] = function
            } else {
                out[index] = renamed(word)
            }
            k += 1
        }
    }

    /// `constexpr sampler s(filter::linear, address::clamp_to_zero);` as `const int s = 3;`: a sampler is its settings
    /// in one number (bit 0 linear, bits 1 to 3 the address mode, bit 4 coordinates in pixels).
    func rewriteSamplers() throws {
        var k = 0
        while k + 2 < sig.count {
            guard text(k) == "constexpr", text(k + 1) == "sampler", isWord(k + 2) else {
                k += 1
                continue
            }
            let name = renamed(text(k + 2))
            var linear = false
            var address = 0
            var pixels = false
            var end = k + 3
            if text(end) == "(", let close = match[end] {
                var j = end + 1
                while j < close {
                    if text(j + 1) == "::" {
                        let key = text(j)
                        let value = text(j + 2)
                        switch key {
                        case "filter", "mag_filter": linear = value == "linear"
                        case "address", "s_address", "t_address":
                            switch value {
                            case "clamp_to_edge": address = 0
                            case "clamp_to_zero", "clamp_to_border": address = 1
                            case "repeat": address = 2
                            case "mirrored_repeat": address = 3
                            default: throw fail(j + 2, "no sampler address mode '\(value)' here")
                            }
                        case "coord": pixels = value == "pixel"
                        case "min_filter", "mip_filter", "border_color", "compare_func", "max_anisotropy": break
                        default: throw fail(j, "no sampler setting '\(key)' here")
                        }
                        j += 3
                    } else {
                        j += 1
                    }
                }
                end = close + 1
            }
            guard text(end) == ";" else { throw fail(end, "a sampler's settings are followed by ';'") }
            let code = (linear ? 1 : 0) | address << 1 | (pixels ? 16 : 0)
            blankRange(k, end - 1)
            out[sig[k]] = "const int \(name) = \(code)"
            k = end + 1
        }
    }

    /// Where the expression ending at significant `end` starts: a name with its members, indices and calls.
    func operandStart(_ end: Int) -> Int {
        var k = end
        while k >= 0 {
            let t = text(k)
            if t == ")" || t == "]", let open = match[k] {
                k = open
                if t == "]" || isWord(k - 1) {
                    k -= 1
                    continue
                }
            } else if !isWord(k) {
                return k + 1
            }
            if text(k - 1) == "." {
                k -= 2
                continue
            }
            return k
        }
        return 0
    }

    /// Where the expression starting at significant `start` ends: a number, a name with its calls, members and indices,
    /// or one in parentheses.
    func operandEnd(_ start: Int) -> Int? {
        var k = start
        guard k < sig.count else { return nil }
        if text(k) == "(" {
            guard let close = match[k] else { return nil }
            k = close
        } else if !isWord(k) && tokens[sig[k]].kind != .number {
            return nil
        }
        while true {
            if text(k + 1) == "(" || text(k + 1) == "[", let close = match[k + 1] {
                k = close
            } else if text(k + 1) == ".", isWord(k + 2) {
                k += 2
            } else {
                return k
            }
        }
    }

    /// `t.sample(s, uv)` as `mtl_sample(t, s, uv)`; `read`, `get_width` and `get_height` alike.
    func rewriteTextureCalls() throws {
        let methods = [
            "sample": "mtl_sample", "read": "mtl_read", "get_width": "mtl_width", "get_height": "mtl_height",
        ]
        for k in sig.indices where text(k) == "." {
            guard let helper = methods[text(k + 1)], text(k + 2) == "(", let close = match[k + 2] else { continue }
            let start = operandStart(k - 1)
            // (a texel is not a texture: and each of a chain would be read back over the whole of it)
            if out[sig[start]].hasPrefix("mtl_") { throw fail(k, "texture calls are not chained") }
            out[sig[start]] = helper + "(" + out[sig[start]]
            blankSig(k)
            blankSig(k + 1)
            if close == k + 3 {
                blankSig(k + 2)
            } else {
                out[sig[k + 2]] = ", "
            }
        }
        for k in sig.indices where text(k) == "write" && text(k - 1) == "." {
            throw fail(k, "writing to a texture is not taken here")
        }
    }

    /// `(float)x` as `float(x)`.
    func rewriteCasts() throws {
        for k in sig.indices where text(k) == "(" && text(k + 2) == ")" {
            let type = text(k + 1)
            guard glslType(type) != nil, !isWord(k - 1) else { continue }
            if text(k + 3) == "(", glslType(text(k + 4)) != nil, text(k + 5) == ")" {
                throw fail(k, "one cast at a time: write float(int(x))")
            }
            guard text(k - 1) != ")", let end = operandEnd(k + 3) else { continue }
            blankSig(k)
            out[sig[k + 1]] = (glslType(type) ?? type) + "("
            blankSig(k + 2)
            out[sig[end]] += ")"
        }
    }

    func rewriteStructs() {
        var pads = 0
        for (_, info) in structs.sorted(by: { $0.key < $1.key }) {
            for (index, member) in info.members.enumerated() where member.count == nil && member.type.hasSuffix("vec3")
            {
                // (Metal's float3 takes 16 bytes: the next member starts after the 4 that follow it)
                pads += 1
                let more = index + 1 < info.members.count && info.members[index + 1].semicolon == member.semicolon
                if more {
                    out[sig[member.comma]] = "; float mtl_pad\(pads); \(member.type) "
                } else {
                    out[sig[member.semicolon]] += " float mtl_pad\(pads);"
                }
            }
        }
    }

    /// A function's references as GLSL's `inout` (or as values, when they are constant).
    func rewriteParameters(_ function: Function) throws {
        for parameter in function.parameters {
            if parameter.pointer { throw fail(parameter.first, "pointers are taken only as an entry point's buffers") }
            guard let ampersand = parameter.ampersand else { continue }
            blankSig(ampersand)
            if !parameter.constant { out[sig[parameter.first]] = "inout " + out[sig[parameter.first]] }
        }
    }

    // MARK: Layout

    func layout(of type: String, count: Int?) -> (size: Int, alignment: Int) {
        func round(_ value: Int, _ to: Int) -> Int { (value + to - 1) / to * to }
        var one: (size: Int, alignment: Int)
        switch type {
        case "float", "int", "uint", "bool": one = (4, 4)
        default:
            if let n = Int(String(type.last ?? "0")), type.hasPrefix("vec") || type.dropFirst().hasPrefix("vec") {
                one = n == 2 ? (8, 8) : n == 3 ? (16, 16) : (16, 16)
            } else if type.hasPrefix("mat") {
                let digits = type.dropFirst(3).split(separator: "x").compactMap { Int($0) }
                let columns = digits.first ?? 4
                let rows = digits.count > 1 ? digits[1] : columns
                let stride = rows == 2 ? 8 : 16
                one = (stride * columns, stride)
            } else if let known = structSizes[type] {
                one = known
            } else {
                one = (4, 4)
            }
        }
        guard let count else { return one }
        return (round(one.size, one.alignment) * count, one.alignment)
    }

    func reflection(of parameter: Parameter, index: Int) -> MetalBufferReflection {
        let whole = layout(of: parameter.type, count: nil)
        var members: [(name: String, offset: Int)] = []
        if let info = structs[parameter.type] {
            var offset = 0
            for member in info.members {
                let part = layout(of: member.type, count: member.count)
                offset = (offset + part.alignment - 1) / part.alignment * part.alignment
                members.append((member.name, offset))
                offset += part.size
            }
        }
        return MetalBufferReflection(
            name: parameter.name, index: index, size: whole.size, alignment: whole.alignment, members: members)
    }

    // MARK: An entry point

    func entry(_ function: Function) throws -> MetalEntryPoint {
        guard let stage = function.stage, let bodyOpen = function.bodyOpen else {
            throw fail(function.headStart, "an entry point has a body")
        }
        var text = out
        func clear(_ from: Int, _ to: Int) {
            for index in sig[from]...sig[to] where tokens[index].kind != .space {
                text[index] = String(repeating: "\n", count: tokens[index].text.filter { $0 == "\n" }.count)
            }
        }
        for other in functions where other.stage != nil && other.headStart != function.headStart {
            clear(other.headStart, other.end)
        }
        let base = stage == .vertex ? MetalTranslation.vertexBase : 0
        var globals = ""
        var locals = ""
        var tailExtra = ""
        var buffers: [MetalBufferReflection] = []
        // (a buffer's block instance is named for its stage: the two stages' hooks are different bindings, and a
        //  variable of one name cannot belong to two blocks when they are linked)
        var bufferNames: [(from: String, to: String)] = []
        var units: [(index: Int, unit: Int)] = []
        var stageIn: (type: String, name: String)?
        for parameter in function.parameters {
            guard let attribute = parameter.attributes.first else {
                throw fail(parameter.first, "an entry point's parameter says what it is with an attribute")
            }
            let number = Int(attribute.drop(while: { $0 != "(" }).dropFirst().prefix(while: { $0 != ")" })) ?? 0
            switch attribute.prefix(while: { $0 != "(" }) {
            case "buffer":
                guard (0..<16).contains(number) else {
                    throw fail(parameter.first, "buffers are numbered 0 to 15 here")
                }
                let binding = base + number
                let readonly = parameter.constant ? "readonly " : ""
                let instance = parameter.name + (stage == .vertex ? "_v" : "_f")
                bufferNames.append((parameter.name, instance))
                let member =
                    parameter.pointer
                    ? "\(parameter.type) \(instance)[];" : "\(parameter.type) \(instance);"
                globals += "layout(std430, binding = \(binding)) \(readonly)buffer mtl_buffer\(binding) { \(member) }; "
                buffers.append(reflection(of: parameter, index: number))
            case "texture":
                guard (0..<16).contains(number) else {
                    throw fail(parameter.first, "textures are numbered 0 to 15 here")
                }
                units.append((number, base + number))
                locals += " const int \(parameter.name) = \(number);"
            case "sampler":
                locals += " const int \(parameter.name) = 1;"
            case "stage_in":
                if stage == .vertex {
                    // (a vertex stage's struct of [[attribute(n)]] members: GLSL inputs at the descriptor's locations)
                    guard let info = structs[parameter.type] else {
                        throw fail(parameter.first, "[[stage_in]] is a struct")
                    }
                    var inputs = ""
                    var assign = ""
                    for member in info.members {
                        guard let attribute = member.attributes.first(where: { $0.hasPrefix("attribute(") }),
                            let location = Int(attribute.dropFirst("attribute(".count).prefix(while: { $0 != ")" })),
                            (0..<16).contains(location)
                        else {
                            throw fail(parameter.first, "a vertex [[stage_in]] member says [[attribute(n)]], n 0 to 15")
                        }
                        let count = member.count.map { "[\($0)]" } ?? ""
                        inputs += "layout(location = \(location)) in \(member.type)\(count) mtl_a_\(member.glslName);\n"
                        assign += " s.\(member.glslName) = mtl_a_\(member.glslName);"
                    }
                    globals += "\n\(inputs)\(parameter.type) mtl_stage_in(); "
                    tailExtra += "\(parameter.type) mtl_stage_in() { \(parameter.type) s;\(assign) return s; }\n"
                } else {
                    globals += "\(parameter.type) mtl_stage_in(); "
                }
                stageIn = (parameter.type, parameter.name)
                locals += " \(parameter.type) \(parameter.name) = mtl_stage_in();"
            case "vertex_id": locals += " \(parameter.type) \(parameter.name) = \(parameter.type)(gl_VertexID);"
            case "instance_id": locals += " \(parameter.type) \(parameter.name) = \(parameter.type)(gl_InstanceID);"
            case "position": locals += " vec4 \(parameter.name) = gl_FragCoord;"
            case "front_facing": locals += " bool \(parameter.name) = gl_FrontFacing;"
            case "point_coord": locals += " vec2 \(parameter.name) = gl_PointCoord;"
            default: throw fail(parameter.first, "no [[\(attribute)]] parameter here")
            }
        }
        clear(function.headStart, bodyOpen)
        for (from, to) in bufferNames {
            for k in (bodyOpen + 1)..<function.end
            where isWord(k) && out[sig[k]] == from && tokens[sig[k - 1]].text != "." {
                text[sig[k]] = to
            }
        }
        text[sig[function.headStart]] = globals + "\(function.returnType) \(function.name)() {" + locals

        var tail = "\n" + tailExtra
        for (_, unit) in units { tail += "layout(binding = \(unit)) uniform sampler2D mtl_texture\(unit);\n" }
        func cases(_ body: (Int) -> String) -> String {
            units.map { "case \($0.index): \(body($0.unit))" }.joined(separator: " ")
        }
        tail += """
            vec4 mtl_texel(int t, ivec2 p, int lod) { switch (t) { \(cases { "return texelFetch(mtl_texture\($0), p, lod);" }) } return vec4(0); }
            ivec2 mtl_size(int t, int lod) { switch (t) { \(cases { "return textureSize(mtl_texture\($0), lod);" }) } return ivec2(0); }
            vec4 mtl_filtered(int t, vec2 uv, float lod) { switch (t) { \(cases { "return lod < 0.0 ? texture(mtl_texture\($0), uv) : textureLod(mtl_texture\($0), uv, lod);" }) } return vec4(0); }
            vec4 mtl_sampled(int t, int s, vec2 uv, float lod) {
                ivec2 size = mtl_size(t, 0);
                if ((s & 16) != 0) uv /= max(vec2(size), vec2(1.0));
                int address = (s >> 1) & 7;
                if (address == 1 && (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0)) return vec4(0);
                if (address == 2) uv = fract(uv); else if (address == 3) uv = 1.0 - abs(mod(uv, 2.0) - 1.0);
                if ((s & 1) != 0) return mtl_filtered(t, uv, lod);
                return mtl_texel(t, clamp(ivec2(floor(uv * vec2(size))), ivec2(0), max(size - 1, ivec2(0))), 0);
            }
            vec4 mtl_sample(int t, int s, vec2 uv) { return mtl_sampled(t, s, uv, -1.0); }
            vec4 mtl_sample(int t, int s, vec2 uv, mtl_level l) { return mtl_sampled(t, s, uv, l.lod); }
            vec4 mtl_read(int t, uvec2 p) { return mtl_texel(t, ivec2(p), 0); }
            vec4 mtl_read(int t, ivec2 p) { return mtl_texel(t, p, 0); }
            vec4 mtl_read(int t, uvec2 p, uint lod) { return mtl_texel(t, ivec2(p), int(lod)); }
            uint mtl_width(int t) { return uint(mtl_size(t, 0).x); }
            uint mtl_height(int t) { return uint(mtl_size(t, 0).y); }
            uint mtl_width(int t, uint lod) { return uint(mtl_size(t, int(lod)).x); }
            uint mtl_height(int t, uint lod) { return uint(mtl_size(t, int(lod)).y); }

            """
        switch stage {
        case .fragment:
            if let (type, _) = stageIn {
                guard let info = structs[type] else { throw fail(function.headStart, "[[stage_in]] is a struct") }
                var assign = ""
                for member in info.members {
                    if member.attributes.contains("position") {
                        assign += " s.\(member.glslName) = gl_FragCoord;"
                    } else {
                        tail += "\(varying(member, "in")) mtl_v_\(member.glslName);\n"
                        assign += " s.\(member.glslName) = mtl_v_\(member.glslName);"
                    }
                }
                tail += "\(type) mtl_stage_in() { \(type) s;\(assign) return s; }\n"
            }
            tail += "layout(location = 0) out vec4 mtl_color;\n"
            if function.returnType.hasSuffix("vec4") {
                tail += "void main() { mtl_color = vec4(\(function.name)()); }\n"
            } else if let info = structs[function.returnType],
                let color = info.members.first(where: { $0.attributes.contains("color(0)") })
            {
                tail += "void main() { mtl_color = vec4(\(function.name)().\(color.glslName)); }\n"
            } else {
                throw fail(function.headStart, "a fragment function gives a float4, or a struct with a [[color(0)]]")
            }
        case .vertex:
            guard let info = structs[function.returnType],
                let position = info.members.first(where: { $0.attributes.contains("position") })
            else {
                throw fail(function.headStart, "a vertex function gives a struct with a [[position]]")
            }
            var assign = ""
            for member in info.members where member.name != position.name {
                if member.attributes.contains("point_size") {
                    assign += " gl_PointSize = mtl_out.\(member.glslName);"
                    continue
                }
                tail += "\(varying(member, "out")) mtl_v_\(member.glslName);\n"
                assign += " mtl_v_\(member.glslName) = mtl_out.\(member.glslName);"
            }
            // (Metal's first row is at the top; GL's at the bottom: turned over, rows stay where Metal puts them)
            tail += """
                void main() { \(function.returnType) mtl_out = \(function.name)(); gl_Position = mtl_out.\(position.glslName); \
                gl_Position.y = -gl_Position.y;\(assign) }

                """
        }
        let body = text.joined()
        let glsl = MetalTranslation.prelude + "#line 1\n" + body + tail
        return MetalEntryPoint(name: function.name, stage: stage, glsl: glsl, buffers: buffers)
    }

    func varying(_ member: Member, _ direction: String) -> String {
        let whole =
            member.type.hasPrefix("int") || member.type.hasPrefix("uint") || member.type.hasPrefix("ivec")
            || member.type.hasPrefix("uvec")
        let flat = whole || member.attributes.contains("flat")
        let count = member.count.map { "[\($0)]" } ?? ""
        return (flat ? "flat " : member.attributes.contains("center_no_perspective") ? "noperspective " : "")
            + "\(direction) \(member.type)\(count)"
    }
}

extension MetalTranslation {
    /// What every stage starts with: Metal's constants and the maths GLSL names otherwise or lacks.
    static let prelude: String = {
        var text = """
            #version 450 core
            #define M_PI_F 3.14159265358979323846
            #define M_PI_2_F 1.57079632679489661923
            #define M_PI_4_F 0.78539816339744830962
            #define M_1_PI_F 0.31830988618379067154
            #define M_2_PI_F 0.63661977236758134308
            #define M_2_SQRTPI_F 1.12837916709551257390
            #define M_E_F 2.71828182845904523536
            #define M_SQRT2_F 1.41421356237309504880
            #define M_SQRT1_2_F 0.70710678118654752440
            #define M_LN2_F 0.69314718055994530942
            #define M_LN10_F 2.30258509299404568402
            #define M_LOG2E_F 1.44269504088896340736
            #define M_LOG10E_F 0.43429448190325182765
            #define M_PI_H M_PI_F
            #define M_PI_2_H M_PI_2_F
            #define M_E_H M_E_F
            #define MAXFLOAT 3.402823466e+38
            #define FLT_MAX 3.402823466e+38
            #define FLT_MIN 1.175494351e-38
            #define FLT_EPSILON 1.1920928955078125e-7
            #define HALF_MAX 65504.0
            #define INFINITY uintBitsToFloat(0x7F800000u)
            #define HUGE_VALF INFINITY
            #define NAN uintBitsToFloat(0x7FC00000u)
            #define select(a, b, c) mix(a, b, c)
            int mtl_turns = 0;
            bool mtl_turn() { return ++mtl_turns <= \(loopLimit); }
            struct mtl_level { float lod; };
            mtl_level level(float lod) { mtl_level l; l.lod = lod; return l; }
            vec4 mtl_sample(int t, int s, vec2 uv);
            vec4 mtl_sample(int t, int s, vec2 uv, mtl_level l);
            vec4 mtl_read(int t, uvec2 p);
            vec4 mtl_read(int t, ivec2 p);
            vec4 mtl_read(int t, uvec2 p, uint lod);
            uint mtl_width(int t);
            uint mtl_height(int t);
            uint mtl_width(int t, uint lod);
            uint mtl_height(int t, uint lod);

            """
        for type in ["float", "vec2", "vec3", "vec4"] {
            text += """
                \(type) saturate(\(type) x) { return clamp(x, 0.0, 1.0); }
                \(type) fmod(\(type) a, \(type) b) { return a - b * trunc(a / b); }
                \(type) exp10(\(type) x) { return pow(\(type)(10.0), x); }
                \(type) log10(\(type) x) { return log(x) * 0.43429448190325182765; }
                float length_squared(\(type) x) { return dot(x, x); }
                float distance_squared(\(type) a, \(type) b) { return dot(a - b, a - b); }
                \(type) fmin3(\(type) a, \(type) b, \(type) c) { return min(a, min(b, c)); }
                \(type) fmax3(\(type) a, \(type) b, \(type) c) { return max(a, max(b, c)); }
                \(type) min3(\(type) a, \(type) b, \(type) c) { return min(a, min(b, c)); }
                \(type) max3(\(type) a, \(type) b, \(type) c) { return max(a, max(b, c)); }
                \(type) median3(\(type) a, \(type) b, \(type) c) { return max(min(a, b), min(max(a, b), c)); }

                """
            if type == "float" {
                text += "float copysign(float x, float y) { return y < 0.0 ? -abs(x) : abs(x); }\n"
            } else {
                text += "\(type) fmod(\(type) a, float b) { return a - b * trunc(a / b); }\n"
                text +=
                    "\(type) copysign(\(type) x, \(type) y) { return mix(abs(x), -abs(x), lessThan(y, \(type)(0.0))); }\n"
            }
        }
        return text
    }()
}
