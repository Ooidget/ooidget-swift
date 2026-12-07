import Foundation
import IOSurface
import Testing

@testable import OoidgetMetal

/// A shader effect as an app writes one: a struct of inputs with defaults, a frame that holds a texture, a sampler, an
/// effect function, and the vertex and fragment functions that run it over a whole picture.
private let effect = """
    #include <metal_stdlib>
    using namespace metal;

    struct Frame {
        float2 uv;
        float2 size;
        float time;
        texture2d<float> picture;
    };

    struct Inputs {
        float speed = 1;
        float4 tint = float4(1, 0.5, 0, 1);
        bool on;
        float3 glow;
        float last;
        int count;
    };

    static inline float4 under(Frame frame, float2 uv) {
        constexpr sampler nearestZero(filter::nearest, address::clamp_to_zero);
        return frame.picture.sample(nearestZero, uv);
    }

    float4 effect(Frame frame, Inputs in) {
        if (in.on) { return in.tint * saturate(fmod(frame.time * in.speed, 2.0f)); }
        if (in.count == 2) { return under(frame, frame.uv); }
        return frame.uv.y < 0.5 ? float4(1, 0, 0, 1) : float4(0, 0, 1, 1);
    }

    struct Corner { float4 position [[position]]; float2 uv; };

    vertex Corner corners(uint id [[vertex_id]]) {
        float2 c = float2((id << 1) & 2, id & 2);
        Corner out;
        out.position = float4(c.x * 2 - 1, 1 - c.y * 2, 0, 1);
        out.uv = c;
        return out;
    }

    fragment float4 paint(Corner corner [[stage_in]],
                          constant float2 &size [[buffer(0)]],
                          constant Inputs &inputs [[buffer(1)]],
                          texture2d<float> picture [[texture(0)]]) {
        Frame frame;
        frame.uv = corner.uv;
        frame.size = size;
        frame.time = 1;
        frame.picture = picture;
        return effect(frame, inputs);
    }
    """

@Suite struct TranslationTests {
    @Test func entryPointsAreFoundWithTheirBuffers() throws {
        let entries = try MetalTranslation.translate(effect)
        #expect(entries.map(\.name).sorted() == ["corners", "paint"])
        let paint = try #require(entries.first { $0.name == "paint" })
        #expect(paint.stage == .fragment)
        let inputs = try #require(paint.buffers.first { $0.index == 1 })
        // (Metal's layout, but for bool, which is four bytes here)
        #expect(inputs.members.map(\.name) == ["speed", "tint", "on", "glow", "last", "count"])
        #expect(inputs.members.map(\.offset) == [0, 16, 32, 48, 64, 68])
        #expect(inputs.size == 80 && inputs.alignment == 16)
        #expect(paint.buffers.first { $0.index == 0 }?.size == 8)
    }

    /// Each line of the source is the same line of the GLSL after its `#line 1`, so the compiler's lines are Metal's.
    @Test func everyLineStaysWhereItWas() throws {
        let paint = try #require(try MetalTranslation.translate(effect).first { $0.name == "paint" })
        let after = try #require(paint.glsl.range(of: "#line 1\n"))
        let lines = paint.glsl[after.upperBound...].split(separator: "\n", omittingEmptySubsequences: false)
        let source = effect.split(separator: "\n", omittingEmptySubsequences: false)
        for (number, line) in source.enumerated() where line.contains("float4 effect(") {
            #expect(lines[number].contains("vec4 effect(Frame frame, Inputs in_)"))
        }
        for (number, line) in source.enumerated() where line.contains("return effect(frame, inputs);") {
            #expect(lines[number].contains("return effect(frame, inputs);"))
        }
        #expect(!paint.glsl.contains("float4") && !paint.glsl.contains("[[") && !paint.glsl.contains("metal_stdlib"))
        #expect(paint.glsl.contains("mtl_sample(frame.picture, nearestZero, uv)"))
    }

    @Test func whatIsNotTakenIsSaidWhereItIs() {
        let kernel =
            "#include <metal_stdlib>\nusing namespace metal;\n\nkernel void k(uint i [[thread_position_in_grid]]) {}\n"
        #expect {
            try MetalTranslation.translate(kernel)
        } throws: { error in
            "\(error)".hasPrefix("program_source:4:1: error: kernel functions")
        }
    }

    @Test func compilerLogsAreSaidAsMetalSaysThem() {
        #expect(
            MetalTranslation.metalLog("0(12) : error C1503: undefined variable \"x\"\n0(13) : warning C7050: y")
                == "program_source:12:1: error: undefined variable \"x\"")
        #expect(
            MetalTranslation.metalLog("0:7(3): error: `x' undeclared")
                == "program_source:7:3: error: `x' undeclared")
        #expect(MetalTranslation.metalLog("something else") == "something else")
    }
}

/// On the GPU, where there is one: a run with none checks the translation alone.
@Suite(.enabled(if: MTLCreateSystemDefaultDevice() != nil)) struct DeviceTests {
    func pipeline(_ device: any MTLDevice, _ source: String = effect) throws -> (
        any MTLRenderPipelineState, offsets: [String: Int], length: Int
    ) {
        let library = try device.makeLibrary(source: source, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "corners")
        descriptor.fragmentFunction = library.makeFunction(name: "paint")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        var reflection: MTLRenderPipelineReflection?
        let state = try device.makeRenderPipelineState(
            descriptor: descriptor, options: [.bindingInfo, .bufferTypeInfo], reflection: &reflection)
        var offsets: [String: Int] = [:]
        var length = 0
        for binding in reflection?.fragmentBindings ?? [] where binding.index == 1 {
            guard let buffer = binding as? any MTLBufferBinding else { continue }
            length = buffer.bufferDataSize
            for member in buffer.bufferStructType?.members ?? [] { offsets[member.name] = member.offset }
        }
        return (state, offsets, length)
    }

    /// Draws `inputs` over a picture into a 2 x 2 surface; its pixels, BGRA, first row first.
    func draw(_ inputs: [String: [Float]], picture: [UInt8]? = nil) throws -> [UInt8] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let (state, offsets, length) = try pipeline(device)
        let surface = try #require(IOSurface(properties: [.width: 2, .height: 2, .bytesPerElement: 4]))
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: 2, height: 2, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        let target = try #require(device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0))
        let source = try #require(device.makeTexture(descriptor: descriptor))
        if let picture {
            source.replace(region: MTLRegionMake2D(0, 0, 2, 2), mipmapLevel: 0, withBytes: picture, bytesPerRow: 8)
        }
        var bytes = [UInt8](repeating: 0, count: length)
        for (name, values) in inputs {
            let at = try #require(offsets[name])
            for (index, value) in values.enumerated() {
                withUnsafeBytes(of: value) { bytes.replaceSubrange(at + index * 4..<at + index * 4 + 4, with: $0) }
            }
        }
        var size: [Float] = [2, 2]
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let queue = try #require(device.makeCommandQueue())
        let buffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(buffer.makeRenderCommandEncoder(descriptor: pass))
        encoder.setRenderPipelineState(state)
        encoder.setFragmentBytes(&size, length: 8, index: 0)
        encoder.setFragmentBytes(&bytes, length: bytes.count, index: 1)
        encoder.setFragmentTexture(source, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        let seed = surface.seed
        buffer.commit()
        buffer.waitUntilCompleted()
        #expect(buffer.status == .completed && surface.seed != seed)
        return (0..<2).flatMap { row in
            [UInt8](UnsafeRawBufferPointer(start: surface.baseAddress + row * surface.bytesPerRow, count: 8))
        }
    }

    /// Metal's first row is the top: the vertex function's y up is the surface's first row.
    @Test func theFirstRowIsTheTop() throws {
        let pixels = try draw([:])
        #expect(Array(pixels[0..<8]) == [0, 0, 255, 255, 0, 0, 255, 255])
        #expect(Array(pixels[8..<16]) == [255, 0, 0, 255, 255, 0, 0, 255])
    }

    @Test func inputsArriveAtTheOffsetsReflectionGives() throws {
        // (on: 1 as a bool's first byte; a tint at half, its time and speed making the wave 1)
        var on: Float = 0
        withUnsafeMutableBytes(of: &on) { $0[0] = 1 }
        let pixels = try draw(["on": [on], "tint": [0.0, 1.0, 0.5, 1.0], "speed": [1]])
        #expect((127...128).contains(pixels[0]) && Array(pixels[1..<4]) == [255, 0, 255])
    }

    /// A texture's first row is read at the top, as Metal's is (uv y 0).
    @Test func aTexturesFirstRowIsReadAtTheTop() throws {
        let picture: [UInt8] = [0, 255, 0, 255, 0, 255, 0, 255, 255, 255, 255, 255, 255, 255, 255, 255]
        let pixels = try draw(["count": [Float(bitPattern: 2)]], picture: picture)
        #expect(Array(pixels[0..<4]) == [0, 255, 0, 255] && Array(pixels[8..<12]) == [255, 255, 255, 255])
    }

    @Test func aShaderThatDoesNotCompileSaysItsLine() throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let broken = effect.replacingOccurrences(
            of: "    if (in.count == 2)", with: "    float wrong = undefinedThing;\n    if (in.count == 2)")
        let line =
            broken.split(separator: "\n", omittingEmptySubsequences: false).firstIndex {
                $0.contains("undefinedThing")
            }! + 1
        #expect {
            try device.makeLibrary(source: broken, options: nil)
        } throws: { error in
            (error as NSError).localizedDescription.hasPrefix("program_source:\(line):")
        }
    }
}
