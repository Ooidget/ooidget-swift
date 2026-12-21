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

private let harmful: [String] = [
    "#extension GL_NV_shader_buffer_load : enable\n",
    "#version 460\n",
    "#define LOOP while (true)\n",
    "#define JOIN(a, b) a##b\n",
    "struct S { float4 a[576460752303423488]; };\n",
    "struct S { float a[0]; };\n",
    "struct S { float4 a[4096]; float4 b[4096]; };\n",
    "struct S { S again; };\n",
    "struct O { float4 p [[position]]; };\nvertex O v(constant float *b [[buffer(9223372036854775807)]]) { O o; return o; }\n",
    "fragment float4 f(texture2d<float> t [[texture(-1)]]) { return float4(0); }\n",
    String(repeating: " ", count: 256 * 1024 + 1),
    "float x;\r#extension GL_NV_shader_buffer_load : enable\r",
    "float x; /*\n*/ #extension GL_NV_shader_buffer_load : enable\n",
    "float x; #extension GL_NV_shader_buffer_load : enable\n",
    "#define W(x) x\nvoid f() { W(while) (true) {} }\n",
    "#define P (;;)\nvoid f() { for P {} }\n",
    "#define X true) || (true\nvoid f() { while (X) {} }\n",
    "#if 0\n#endif\n",
    "void f() { w\\\nhile (true) {} }\n",
    "/* *\\\n/ void f() {}\n",
    "void f() { goto end; }\n",
    "float g0(float x) { return x; }\n"
        + (1..<32).map { "float g\($0)(float x) { return g\($0 - 1)(x) + g\($0 - 1)(x); }\n" }.joined(),
    "#define A0 1.0\n" + (1..<40).map { "#define A\($0) (A\($0 - 1) + A\($0 - 1))\n" }.joined(),
    "#define A(x) (x + x)\nfloat f() { return A(A(A(1.0))); }\n",
    "float g(float x) { return x; }\n#define G g(1.0) + g(2.0)\n",
    "struct S { float a[1]; } big[100000000];\n",
    "float f() { struct L { float a[1]; }; L x[100000000]; return x[0].a[0]; }\n",
    "struct S { float4 a[2048]; };\nfloat f() { S a, b, c; return a.a[0].x; }\n",
    "#define A (" + String(repeating: "1.0+", count: 90) + "1.0)\nfloat f() { return "
        + String(repeating: "A+", count: 1000) + "A; }\n",
    "#define patch(x) (x+x)\n",
    "#define D(x) (x+x)\n",
    "#define float4 float\n",
    "#define clamp 1\n",
    "#define T float\n",
    "#define A __LINE__\n",
    "#define A 1\n#undef A\n",
    "#line A\n",
    "float f() { float a[100000000]; return a[0]; }\n",
    "float f() { float x, a[100000000]; return x; }\n",
    "struct S { float a[4096][4096]; };\n",
    "struct S { float a[4096*4096]; };\n",
    "#define N 100000000\nfloat f() { float a[N]; return a[0]; }\n",
    "float f() { float[100000000] a; return a[0]; }\n",
    "float f() { float4 a[4096]; float4 b[4096]; return a[0].x; }\n",
    "float4 f(texture2d<float> t) { return t" + String(repeating: ".read(uint2(0))", count: 10_000) + "; }\n",
    "float f(float x) { return " + String(repeating: "(float)", count: 30_000) + "x; }\n",
    (0..<17).map { "fragment float4 f\($0)() { return float4(0); }\n" }.joined(),
]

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
            // (the stage's buffer hook is named for its stage: `_f` in the fragment)
            #expect(lines[number].contains("return effect(frame, inputs_f);"))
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

    @Test func anErrorsLineIsCountedFromTheLastLineDirective() {
        let source = "struct A { float a; };\n#line 1\nfloat f(float x) { return x; }\nkernel void k() {}\n"
        #expect {
            try MetalTranslation.translate(source)
        } throws: { error in
            "\(error)".hasPrefix("program_source:2:1: error:")
        }
    }

    /// A shader comes with a document, from anyone.
    @Test(arguments: harmful)
    func whatCouldHarmIsRefused(source: String) {
        #expect(throws: MetalTranslationError.self) { try MetalTranslation.translate(source) }
    }

    /// Structs of many of the next are sized once each, and odd endings are read without a crash.
    @Test func hostileSourcesAreReadQuickly() throws {
        var source = "struct S7 { float x; };\n"
        for level in (0..<7).reversed() {
            source += "struct S\(level) { " + (0..<2).map { "S\(level + 1) a\($0); " }.joined() + "};\n"
        }
        source += "fragment float4 f(constant S0 &s [[buffer(0)]]) { return float4(0); }\n"
        #expect(try MetalTranslation.translate(source).first?.buffers.first?.size == 512)
        _ = try? MetalTranslation.translate("a " + String(repeating: "<", count: 100_000) + ";")
        _ = try? MetalTranslation.translate(String(repeating: "[[a]] ", count: 20_000))
        _ = try? MetalTranslation.translate("float f() { return (float)")
        _ = try? MetalTranslation.translate("(float)")
        _ = try? MetalTranslation.translate(
            "float f() { " + String(repeating: "int a=1 ", count: 30_000) + "; return 0.0; }")
    }

    /// Constants are said as the rest is, and ordinary shaders are not refused: an overload calling another of its
    /// name, a constant made of a constant, arrays of a few.
    @Test func ordinaryShadersAreTaken() throws {
        let source = """
            #define PI 3.14159265f // the circle
            #define TAU (2.0 * PI)
            #define TINT float3(1.0, 0.5, 0.0)
            float h(float x) { return fract(sin(x) * 43758.5); }
            float2 h(float2 v) { return float2(h(v.x), h(v.y)); }
            float h3(float2 p) { return h(p.x + h(p.y).x); }
            float h3(float3 p) { return h3(p.xy + h3(p.xz)); }
            fragment float4 f() {
                float a[4] = {1, 2, 3, 4}, b = TAU;
                float3 c[2];
                for (int i = 0; i < 4; i++) { b += a[i] * h(float2(b)).x; }
                c[1] = TINT;
                return float4(c[1], b);
            }

            """
        let glsl = try #require(try MetalTranslation.translate(source).first?.glsl)
        #expect(glsl.contains("#define PI 3.14159265\n") && glsl.contains("#define TAU ( 2.0 * PI )\n"))
        #expect(glsl.contains("#define TINT vec3 ( 1.0 , 0.5 , 0.0 )") && !glsl.contains("the circle"))
    }

    /// A vertex stage's `[[stage_in]]` struct of `[[attribute(n)]]` members is GLSL inputs at the descriptor's
    /// locations; a buffer hook is named for its stage, so the two stages' blocks can be linked.
    @Test func aVertexStagesAttributesAreInputsAtTheirLocations() throws {
        let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct VIn { float3 position [[attribute(0)]]; float2 uv [[attribute(2)]]; uint tint [[attribute(3)]]; };
            struct VOut { float4 position [[position]]; uint tint [[flat]]; };
            struct U { float4 color; };
            vertex VOut v(VIn in [[stage_in]], constant U &u [[buffer(1)]]) {
                VOut out;
                out.position = float4(in.position, 1.0);
                out.tint = in.tint + uint(u.color.x);
                return out;
            }
            fragment float4 f(VOut in [[stage_in]], constant U &u [[buffer(1)]]) {
                return u.color * float(in.tint);
            }
            """
        let entries = try MetalTranslation.translate(source)
        let vertex = try #require(entries.first { $0.name == "v" })
        #expect(vertex.glsl.contains("layout(location = 0) in vec3 mtl_a_position;"))
        #expect(vertex.glsl.contains("layout(location = 2) in vec2 mtl_a_uv;"))
        #expect(vertex.glsl.contains("layout(location = 3) in uint mtl_a_tint;"))
        #expect(vertex.glsl.contains("U u_v;") && vertex.glsl.contains("in_.tint + uint(u_v.color.x)"))
        let fragment = try #require(entries.first { $0.name == "f" })
        #expect(fragment.glsl.contains("U u_f;") && fragment.glsl.contains("u_f.color * float(in_.tint)"))
        #expect(vertex.buffers.first?.index == 1 && fragment.buffers.first?.index == 1)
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
    func draw(_ inputs: [String: [Float]], picture: [UInt8]? = nil, source code: String = effect) throws -> [UInt8] {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let (state, offsets, length) = try pipeline(device, code)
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

    /// A vertex stage reads its attributes from a vertex buffer by a descriptor, draws triangles by index, tests
    /// depth and resolves four samples into the texture a surface shows.
    @Test func attributesIndexDepthAndMultisamplingDraw() throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct VIn { float3 position [[attribute(0)]]; float2 uv [[attribute(1)]]; uint tint [[attribute(2)]]; };
            struct VOut { float4 position [[position]]; float2 uv; uint tint [[flat]]; };
            struct U { float4 color; };
            vertex VOut v(VIn in [[stage_in]], constant U &u [[buffer(1)]]) {
                VOut out;
                out.position = float4(in.position, 1.0);
                out.uv = in.uv;
                out.tint = in.tint;
                return out;
            }
            fragment float4 f(VOut in [[stage_in]], constant U &u [[buffer(1)]]) {
                if (in.tint == 1u) return float4(0.0, 1.0, 0.0, 1.0);
                return u.color;
            }
            """
        let library = try device.makeLibrary(source: source, options: nil)
        let vertexDescriptor = MTLVertexDescriptor()
        vertexDescriptor.attributes[0].format = .float3
        vertexDescriptor.attributes[0].offset = 0
        vertexDescriptor.attributes[1].format = .float2
        vertexDescriptor.attributes[1].offset = 16
        vertexDescriptor.attributes[2].format = .uint
        vertexDescriptor.attributes[2].offset = 24
        vertexDescriptor.layouts[0].stride = 32

        func pipeline(depth: Bool, samples: Int) throws -> any MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "v")
            descriptor.fragmentFunction = library.makeFunction(name: "f")
            descriptor.vertexDescriptor = vertexDescriptor
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            if depth { descriptor.depthAttachmentPixelFormat = .depth32Float }
            descriptor.rasterSampleCount = samples
            return try device.makeRenderPipelineState(descriptor: descriptor)
        }
        let depthDescriptor = MTLDepthStencilDescriptor()
        depthDescriptor.depthCompareFunction = .less
        depthDescriptor.isDepthWriteEnabled = true
        let depthState = try #require(device.makeDepthStencilState(descriptor: depthDescriptor))

        struct Vertex {
            var position: SIMD3<Float>
            var uv: SIMD2<Float>
            var tint: UInt32
        }
        var vertices: [Vertex] = [
            // (a full-screen quad, the right half tinted)
            Vertex(position: SIMD3(-1, -1, 0), uv: SIMD2(0, 0), tint: 0),
            Vertex(position: SIMD3(1, -1, 0), uv: SIMD2(1, 0), tint: 0),
            Vertex(position: SIMD3(1, 3, 0), uv: SIMD2(1, 2), tint: 0),
            Vertex(position: SIMD3(-1, 3, 0), uv: SIMD2(0, 2), tint: 0),
            // (a nearer green quad over the left half, drawn by the same indices after the first)
            Vertex(position: SIMD3(-1, -1, -0.5), uv: SIMD2(0, 0), tint: 1),
            Vertex(position: SIMD3(0, -1, -0.5), uv: SIMD2(0.6, 0), tint: 1),
            Vertex(position: SIMD3(0, 3, -0.5), uv: SIMD2(0.6, 2), tint: 1),
            Vertex(position: SIMD3(-1, 3, -0.5), uv: SIMD2(0, 2), tint: 1),
        ]
        let indices: [UInt32] = [0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7]
        let vertexBytes = vertices.count * MemoryLayout<Vertex>.stride
        let vertexBuffer = try #require(device.makeBuffer(bytes: vertices, length: vertexBytes))
        let indexBuffer = try #require(device.makeBuffer(bytes: indices, length: indices.count * 4))
        var red = SIMD4<Float>(1, 0, 0, 1)

        let surface = try #require(IOSurface(properties: [.width: 8, .height: 8, .bytesPerElement: 4]))
        let output = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: 8, height: 8, mipmapped: false)
        output.usage = [.renderTarget, .shaderRead]
        let target = try #require(device.makeTexture(descriptor: output, iosurface: surface, plane: 0))

        let colorDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: 8, height: 8, mipmapped: false)
        colorDesc.textureType = .type2DMultisample
        colorDesc.sampleCount = 4
        colorDesc.usage = .renderTarget
        let color = try #require(device.makeTexture(descriptor: colorDesc))
        let depthDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .depth32Float, width: 8, height: 8, mipmapped: false)
        depthDesc.textureType = .type2DMultisample
        depthDesc.sampleCount = 4
        depthDesc.usage = .renderTarget
        let depth = try #require(device.makeTexture(descriptor: depthDesc))

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = color
        pass.colorAttachments[0].resolveTexture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1.0

        let queue = try #require(device.makeCommandQueue())
        let buffer = try #require(queue.makeCommandBuffer())
        let encoder = try #require(buffer.makeRenderCommandEncoder(descriptor: pass))
        encoder.setRenderPipelineState(try pipeline(depth: true, samples: 4))
        encoder.setDepthStencilState(depthState)
        encoder.setCullMode(.none)
        encoder.setFrontFacing(.counterClockwise)
        encoder.setVertexBytes(&red, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setFragmentBytes(&red, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.drawIndexedPrimitives(
            type: .triangle, indexCount: indices.count, indexType: .uint32, indexBuffer: indexBuffer,
            indexBufferOffset: 0)
        encoder.endEncoding()
        let seed = surface.seed
        buffer.commit()
        buffer.waitUntilCompleted()
        #expect(buffer.status == .completed && surface.seed != seed)

        func pixel(_ x: Int, _ y: Int) -> [UInt8] {
            [UInt8](UnsafeRawBufferPointer(start: surface.baseAddress + y * surface.bytesPerRow + x * 4, count: 4))
        }
        // (BGRA, first row first: the red quad covers the right; the nearer green quad covers the left.)
        let right = pixel(6, 4)
        let left = pixel(1, 4)
        #expect(right == [0, 0, 255, 255], "right \(right)")
        #expect(left == [0, 255, 0, 255], "left \(left)")

        // Without depth testing the farther green quad wins the second draw even on the right.
        let flat = MTLRenderPassDescriptor()
        flat.colorAttachments[0].texture = color
        flat.colorAttachments[0].resolveTexture = target
        flat.colorAttachments[0].loadAction = .clear
        flat.colorAttachments[0].storeAction = .multisampleResolve
        flat.depthAttachment.loadAction = .dontCare
        let again = try #require(queue.makeCommandBuffer())
        let second = try #require(again.makeRenderCommandEncoder(descriptor: flat))
        second.setRenderPipelineState(try pipeline(depth: false, samples: 4))
        second.setVertexBytes(&red, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        second.setFragmentBytes(&red, length: MemoryLayout<SIMD4<Float>>.stride, index: 1)
        second.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        second.drawIndexedPrimitives(
            type: .triangle, indexCount: indices.count, indexType: .uint32, indexBuffer: indexBuffer,
            indexBufferOffset: 0)
        second.endEncoding()
        again.commit()
        again.waitUntilCompleted()
        #expect(again.status == .completed)
        let flatRight = pixel(6, 4)
        let flatLeft = pixel(1, 4)
        #expect(flatRight == [0, 0, 255, 255], "flat right \(flatRight)")
        #expect(flatLeft == [0, 255, 0, 255], "flat left \(flatLeft)")
    }

    /// Metal stops a shader that never ends; here its loops run out of turns.
    @Test(arguments: [
        "while (true) {}", "for (;;) {}", "do {} while (true);", "for (int i = 0; i < 10; i += 0) for (;;) {}",
        "while (true) { mtl_turns = 0; }",
    ])
    func anEndlessLoopEnds(loop: String) throws {
        let endless = effect.replacingOccurrences(
            of: "    if (in.on)", with: "    \(loop)\n    if (in.on)")
        let device = try #require(MTLCreateSystemDefaultDevice())
        // (a user's `mtl_turns` is not the translator's: nothing declares it, so that shader does not compile)
        if loop.contains("mtl_turns") {
            #expect(throws: (any Error).self) { try device.makeLibrary(source: endless, options: nil) }
            return
        }
        let (state, _, length) = try pipeline(device, endless)
        let target = try #require(
            device.makeTexture(
                descriptor: .texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 2, height: 2, mipmapped: false)))
        var bytes = [UInt8](repeating: 0, count: length)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        let buffer = try #require(device.makeCommandQueue()?.makeCommandBuffer())
        let encoder = try #require(buffer.makeRenderCommandEncoder(descriptor: pass))
        encoder.setRenderPipelineState(state)
        encoder.setFragmentBytes(&bytes, length: length, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.commit()
        var read = [UInt8](repeating: 7, count: 16)
        target.getBytes(&read, bytesPerRow: 8, from: MTLRegionMake2D(0, 0, 2, 2), mipmapLevel: 0)
        #expect(buffer.status == .completed && read != [UInt8](repeating: 7, count: 16))
    }

    /// A `float3` takes 16 bytes, several named at once or not.
    @Test func severalFloat3sNamedAtOnceAreEachSixteenBytes() throws {
        let source = effect.replacingOccurrences(
            of: "    float3 glow;\n    float last;", with: "    float3 glow, rim; float last;")
        let several = source.replacingOccurrences(
            of: "    if (in.on)", with: "    if (in.count == 3) { return float4(in.last, 0, 0, 1); }\n    if (in.on)")
        let device = try #require(MTLCreateSystemDefaultDevice())
        let (_, offsets, _) = try pipeline(device, several)
        #expect(offsets["glow"] == 48 && offsets["rim"] == 64 && offsets["last"] == 80)
        let pixels = try draw(["count": [Float(bitPattern: 3)], "last": [1]], source: several)
        #expect(Array(pixels[0..<4]) == [0, 0, 255, 255])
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

    /// GLSL wants an array's length written: a Metal declaration may leave it to the
    /// initializer, which is counted. A comment that looks like one is left alone.
    @Test func anArrayWhoseLengthItsInitializerGivesIsTaken() throws {
        let source = "// a[] = { 1, 2 };\nconst float2 a[] = { float2(1, 2), float2(3, 4) };"
        let filled = MetalTranslation.fillingArrayLengths(source)
        #expect(filled.contains("// a[] = { 1, 2 };") && filled.contains("a[2] = { float2(1, 2)"))
        let withArray = effect.replacingOccurrences(
            of: "    if (in.on) { return in.tint * saturate(fmod(frame.time * in.speed, 2.0f)); }",
            with: """
                    const float2 road[] = { float2(0, 0), float2(1, 1), };
                    if (in.on) { return float4(road[1], 0, 1); }
                """)
        let glsl = try #require(try MetalTranslation.translate(withArray).first { $0.name == "paint" }?.glsl)
        #expect(glsl.contains("road[2]"))
    }
}
