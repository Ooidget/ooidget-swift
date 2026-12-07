import Foundation
import Testing

@testable import OoidgetMetal

private let corpus = ProcessInfo.processInfo.environment["OOIDGET_METAL_CORPUS"]

/// An app's own shaders, compiled on the GPU: every `.metal` file (a whole library) in the folder
/// `OOIDGET_METAL_CORPUS` names. For a port to check its shaders without keeping them here.
@Suite(.enabled(if: corpus != nil && MTLCreateSystemDefaultDevice() != nil)) struct CorpusTests {
    @Test func everyShaderOfTheCorpusCompiles() throws {
        let folder = try #require(corpus)
        let device = try #require(MTLCreateSystemDefaultDevice())
        let names = try FileManager.default.contentsOfDirectory(atPath: folder).filter { $0.hasSuffix(".metal") }
        #expect(!names.isEmpty)
        var failed: [String] = []
        for name in names.sorted() {
            let source = try String(contentsOfFile: folder + "/" + name, encoding: .utf8)
            do {
                let library = try device.makeLibrary(source: source, options: nil)
                let functions = library.functionNames.compactMap { library.makeFunction(name: $0) as? GLFunction }
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.vertexFunction = functions.first { $0.stage == .vertex }
                descriptor.fragmentFunction = functions.first { $0.stage == .fragment }
                descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
                _ = try device.makeRenderPipelineState(descriptor: descriptor)
            } catch {
                failed.append("\(name): \((error as NSError).localizedDescription.prefix(600))")
            }
        }
        let report = "\(names.count - failed.count) of \(names.count) compiled\n" + failed.joined(separator: "\n")
        print(report)
        #expect(failed.isEmpty, "\(report)")
    }
}
