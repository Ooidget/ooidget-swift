// swift-format-ignore-file: AlwaysUseLowerCamelCase

// A Metal device over OpenGL 4.5 on a context of its own (COoidgetGL): a render pass of vertex and fragment shaders,
// into 8-bit textures that may be over an IOSurface, with indexed draws, vertex attributes, depth and 4x multisample
// resolve as 3D Chrome draws with. Libraries are Metal source translated to GLSL (MetalTranslation.swift); a command
// buffer runs when it is committed, so waiting on it returns at once. Not here: compute, blits, stencil, mipmapped or
// 3D textures, and textures other than 2D ones of 8-bit RGBA or BGRA (or a depth renderbuffer).
import COoidgetGL
import Foundation
public import IOSurface

final class GLDevice: MTLDevice, @unchecked Sendable {
    /// The GPU, when OpenGL 4.5 can be had on it without a window (and `OOIDGET_METAL` is not 0).
    static let shared: GLDevice? = {
        var why = [CChar](repeating: 0, count: 256)
        guard oogl_open(&why, why.count) == 1 else { return nil }
        return GLDevice(name: String(cString: oogl_renderer()))
    }()

    let name: String
    private init(name: String) { self.name = name }

    var supportsRaytracing: Bool { false }
    var hasUnifiedMemory: Bool { false }
    var maxBufferLength: Int { 1 << 28 }
    func supportsFamily(_ gpuFamily: MTLGPUFamily) -> Bool { false }
    func makeCommandQueue() -> (any MTLCommandQueue)? { GLCommandQueue(device: self) }
    func makeTexture(descriptor: MTLTextureDescriptor) -> (any MTLTexture)? {
        GLTexture(device: self, descriptor: descriptor, surface: nil)
    }
    func makeBuffer(length: Int, options: MTLResourceOptions) -> (any MTLBuffer)? {
        length >= 0 && length <= maxBufferLength ? GLBuffer(device: self, length: length) : nil
    }
    func makeBuffer(bytes pointer: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)? {
        guard let buffer = makeBuffer(length: length, options: options) else { return nil }
        buffer.contents().copyMemory(from: pointer, byteCount: length)
        return buffer
    }
    func makeDefaultLibrary() -> (any MTLLibrary)? { nil }
    func makeLibrary(source: String, options: MTLCompileOptions?) throws -> any MTLLibrary {
        try GLLibrary(device: self, source: source)
    }
    func makeLibrary(data: Data) throws -> any MTLLibrary { throw CocoaError(.featureUnsupported) }
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) throws -> any MTLRenderPipelineState {
        try GLPipeline(device: self, descriptor: descriptor)
    }
    func makeRenderPipelineState(
        descriptor: MTLRenderPipelineDescriptor, options: MTLPipelineOption,
        reflection: AutoreleasingUnsafeMutablePointer<MTLRenderPipelineReflection?>?
    ) throws -> any MTLRenderPipelineState {
        let pipeline = try GLPipeline(device: self, descriptor: descriptor)
        reflection?.pointee = GLReflection(
            vertex: pipeline.vertex.buffers.map(GLBufferBinding.init),
            fragment: pipeline.fragment.buffers.map(GLBufferBinding.init))
        return pipeline
    }
    func makeComputePipelineState(function computeFunction: any MTLFunction) throws -> any MTLComputePipelineState {
        throw CocoaError(.featureUnsupported)
    }
    func makeSamplerState(descriptor: MTLSamplerDescriptor) -> (any MTLSamplerState)? {
        GLSamplerState(device: self, label: descriptor.label)
    }
    func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> (any MTLDepthStencilState)? {
        GLDepthStencilState(device: self, descriptor: descriptor)
    }
    func makeAccelerationStructure(size: Int) -> (any MTLAccelerationStructure)? { nil }
    func makeAccelerationStructure(descriptor: MTLAccelerationStructureDescriptor) -> (any MTLAccelerationStructure)? {
        nil
    }
    func accelerationStructureSizes(descriptor: MTLAccelerationStructureDescriptor) -> MTLAccelerationStructureSizes {
        MTLAccelerationStructureSizes()
    }
}

/// The error a library or pipeline is refused with, its words where Metal's are (`localizedDescription`).
func metalError(_ words: String, code: Int = 3) -> NSError {
    NSError(domain: "MTLLibraryErrorDomain", code: code, userInfo: [NSLocalizedDescriptionKey: words])
}

final class GLBuffer: MTLBuffer, @unchecked Sendable {
    var label: String?
    let device: any MTLDevice
    let length: Int
    private let memory: UnsafeMutableRawPointer
    init(device: any MTLDevice, length: Int) {
        self.device = device
        self.length = length
        memory = .allocate(byteCount: max(length, 1), alignment: 16)
        memory.initializeMemory(as: UInt8.self, repeating: 0, count: max(length, 1))
    }
    deinit { memory.deallocate() }
    var storageMode: MTLStorageMode { .shared }
    var allocatedSize: Int { length }
    func contents() -> UnsafeMutableRawPointer { memory }
    func didModifyRange(_ range: Range<Int>) {}
}

final class GLTexture: MTLTexture, @unchecked Sendable {
    var label: String?
    let device: any MTLDevice
    /// The GL texture (0 when this is a renderbuffer, as multisampled or depth attachments are).
    let id: UInt32
    /// The GL renderbuffer (0 when this is a texture).
    let renderbuffer: UInt32
    let width: Int
    let height: Int
    let pixelFormat: MTLPixelFormat
    let usage: MTLTextureUsage
    /// The memory the texture's pictures are read back into after each pass that draws into it.
    let surface: IOSurface?
    let samples: Int
    let isDepth: Bool
    private var rgba: Int32 { pixelFormat == .rgba8Unorm ? 1 : 0 }

    init?(device: GLDevice, descriptor: MTLTextureDescriptor, surface: IOSurface?) {
        // (not the sRGB ones: no conversion is made)
        let multisample = descriptor.textureType == .type2DMultisample
        let depth = descriptor.pixelFormat == .depth32Float
        let formats: [MTLPixelFormat] = depth ? [.depth32Float] : [.bgra8Unorm, .rgba8Unorm]
        guard descriptor.textureType == .type2D || multisample, formats.contains(descriptor.pixelFormat),
            multisample ? descriptor.sampleCount > 1 : descriptor.sampleCount == 1,
            !depth && !multisample ? true : surface == nil
        else { return nil }
        if let surface {
            guard surface.width == descriptor.width, surface.height == descriptor.height, surface.bytesPerElement == 4
            else { return nil }
        }
        self.device = device
        self.width = descriptor.width
        self.height = descriptor.height
        self.pixelFormat = descriptor.pixelFormat
        self.usage = descriptor.usage
        self.surface = surface
        self.samples = descriptor.sampleCount
        self.isDepth = depth
        if multisample || depth {
            let made = oogl_renderbuffer_make(
                Int32(clamping: descriptor.width), Int32(clamping: descriptor.height),
                Int32(clamping: descriptor.sampleCount), depth ? 1 : 0)
            guard made != 0 else { return nil }
            id = 0
            renderbuffer = made
        } else {
            let made = oogl_texture_make(Int32(clamping: descriptor.width), Int32(clamping: descriptor.height))
            guard made != 0 else { return nil }
            id = made
            renderbuffer = 0
            if let surface {
                oogl_texture_write(
                    made, 0, 0, Int32(width), Int32(height), surface.baseAddress, Int32(surface.bytesPerRow), rgba)
            }
        }
    }
    deinit {
        if id != 0 { oogl_texture_free(id) }
        if renderbuffer != 0 { oogl_renderbuffer_free(renderbuffer) }
    }

    var storageMode: MTLStorageMode { .private }
    var allocatedSize: Int { width * height * 4 }
    var textureType: MTLTextureType { samples > 1 ? .type2DMultisample : .type2D }
    var depth: Int { 1 }
    var mipmapLevelCount: Int { 1 }
    var sampleCount: Int { samples }
    var arrayLength: Int { 1 }
    var isFramebufferOnly: Bool { false }

    private func inside(_ region: MTLRegion) -> Bool {
        region.origin.x >= 0 && region.origin.y >= 0 && region.size.width > 0 && region.size.height > 0
            && region.origin.x + region.size.width <= width && region.origin.y + region.size.height <= height
    }

    func replace(region: MTLRegion, mipmapLevel level: Int, withBytes pixelBytes: UnsafeRawPointer, bytesPerRow: Int) {
        guard id != 0, level == 0, inside(region) else { return }
        var bytes = pixelBytes
        var row = bytesPerRow
        var copy: [UInt8] = []
        if row % 4 != 0 {
            // (GL takes rows a whole number of pixels apart)
            copy = [UInt8](repeating: 0, count: region.size.width * 4 * region.size.height)
            for y in 0..<region.size.height {
                copy.withUnsafeMutableBytes {
                    $0.baseAddress!.advanced(by: y * region.size.width * 4).copyMemory(
                        from: pixelBytes.advanced(by: y * bytesPerRow), byteCount: region.size.width * 4)
                }
            }
            row = region.size.width * 4
        }
        copy.withUnsafeBytes { kept in
            if !copy.isEmpty { bytes = kept.baseAddress! }
            oogl_texture_write(
                id, Int32(region.origin.x), Int32(region.origin.y), Int32(region.size.width),
                Int32(region.size.height), bytes, Int32(row), rgba)
        }
        if let surface {
            for y in 0..<region.size.height {
                surface.baseAddress.advanced(by: (region.origin.y + y) * surface.bytesPerRow + region.origin.x * 4)
                    .copyMemory(from: pixelBytes.advanced(by: y * bytesPerRow), byteCount: region.size.width * 4)
            }
            surface._contentsChanged()
        }
    }

    func replace(
        region: MTLRegion, mipmapLevel level: Int, slice: Int, withBytes pixelBytes: UnsafeRawPointer,
        bytesPerRow: Int, bytesPerImage: Int
    ) {
        guard slice == 0 else { return }
        replace(region: region, mipmapLevel: level, withBytes: pixelBytes, bytesPerRow: bytesPerRow)
    }

    func getBytes(
        _ pixelBytes: UnsafeMutableRawPointer, bytesPerRow: Int, from region: MTLRegion, mipmapLevel level: Int
    ) {
        guard id != 0, level == 0, inside(region), bytesPerRow % 4 == 0 else { return }
        oogl_texture_read(
            id, Int32(region.origin.x), Int32(region.origin.y), Int32(region.size.width), Int32(region.size.height),
            pixelBytes, Int32(bytesPerRow), rgba)
    }

    func makeTextureView(pixelFormat: MTLPixelFormat) -> (any MTLTexture)? { nil }
    func makeTextureView(
        pixelFormat: MTLPixelFormat, textureType: MTLTextureType, levels levelRange: Range<Int>,
        slices sliceRange: Range<Int>
    ) -> (any MTLTexture)? { nil }

    /// What the GPU drew, into the surface's memory.
    func readBack() {
        guard id != 0, let surface else { return }
        oogl_texture_read(
            id, 0, 0, Int32(width), Int32(height), surface.baseAddress, Int32(surface.bytesPerRow), rgba)
        surface._contentsChanged()
    }
}

final class GLFunction: MTLFunction, @unchecked Sendable {
    let name: String
    var label: String?
    let stage: MetalStage
    let shader: UInt32
    let buffers: [MetalBufferReflection]
    init(_ entry: MetalEntryPoint, shader: UInt32) {
        name = entry.name
        stage = entry.stage
        self.shader = shader
        buffers = entry.buffers
    }
    deinit { oogl_shader_free(shader) }
}

final class GLLibrary: MTLLibrary, @unchecked Sendable {
    var label: String?
    private let functions: [String: GLFunction]
    var functionNames: [String] { functions.keys.sorted() }

    /// Compiles every entry point, as Metal does when it makes a library: what does not compile is said in Metal's
    /// words ("program_source:LINE:COLUMN: error: …").
    init(device: GLDevice, source: String) throws {
        let entries: [MetalEntryPoint]
        do {
            entries = try MetalTranslation.translate(source)
        } catch let error as MetalTranslationError {
            throw metalError(error.description)
        }
        var made: [String: GLFunction] = [:]
        for entry in entries {
            var log = [CChar](repeating: 0, count: 8192)
            let shader = oogl_shader_make(entry.stage == .fragment ? 1 : 0, entry.glsl, &log, log.count)
            guard shader != 0 else { throw metalError(MetalTranslation.metalLog(String(cString: log))) }
            made[entry.name] = GLFunction(entry, shader: shader)
        }
        functions = made
    }

    func makeFunction(name: String) -> (any MTLFunction)? { functions[name] }
}

final class GLPipeline: MTLRenderPipelineState, @unchecked Sendable {
    /// One of the vertex stage's inputs: where its bytes are in a vertex buffer, as the descriptor says.
    struct VertexAttribute {
        var location: Int
        var bufferIndex: Int
        var components: Int
        var integer: Bool
        var offset: Int
        var stride: Int
    }

    let label: String?
    let device: any MTLDevice
    let program: UInt32
    let vertex: GLFunction
    let fragment: GLFunction
    let blend: [UInt32]?
    let attributes: [VertexAttribute]
    let hasDepth: Bool

    init(device: GLDevice, descriptor: MTLRenderPipelineDescriptor) throws {
        guard let vertex = descriptor.vertexFunction as? GLFunction, vertex.stage == .vertex,
            let fragment = descriptor.fragmentFunction as? GLFunction, fragment.stage == .fragment
        else { throw metalError("a pipeline needs a vertex function and a fragment function", code: 1) }
        if descriptor.stencilAttachmentPixelFormat != .invalid {
            throw metalError("stencils are not drawn here", code: 1)
        }
        var log = [CChar](repeating: 0, count: 4096)
        let program = oogl_program_make(vertex.shader, fragment.shader, &log, log.count)
        guard program != 0 else { throw metalError(String(cString: log), code: 1) }
        self.device = device
        self.program = program
        self.vertex = vertex
        self.fragment = fragment
        self.hasDepth = descriptor.depthAttachmentPixelFormat != .invalid
        label = descriptor.label
        var made: [VertexAttribute] = []
        if let layout = descriptor.vertexDescriptor {
            for index in 0..<16 {
                let attribute = layout.attributes[index]!
                guard attribute.format != .invalid else { break }
                let (components, integer): (Int, Bool) =
                    switch attribute.format {
                    case .float: (1, false)
                    case .float2: (2, false)
                    case .float3: (3, false)
                    case .float4: (4, false)
                    case .uint: (1, true)
                    case .uint2: (2, true)
                    case .uint3: (3, true)
                    case .uint4: (4, true)
                    default: throw metalError("vertex format \(attribute.format) is not drawn here", code: 1)
                    }
                guard (0..<16).contains(attribute.bufferIndex) else {
                    throw metalError("a vertex attribute reads a buffer numbered 0 to 15 here", code: 1)
                }
                let stride = layout.layouts[attribute.bufferIndex]!.stride
                made.append(
                    VertexAttribute(
                        location: index, bufferIndex: attribute.bufferIndex, components: components, integer: integer,
                        offset: attribute.offset, stride: stride))
            }
        }
        attributes = made
        let color = descriptor.colorAttachments[0]!
        blend =
            color.isBlendingEnabled
            ? [
                color.sourceRGBBlendFactor, color.destinationRGBBlendFactor, color.sourceAlphaBlendFactor,
                color.destinationAlphaBlendFactor,
            ].map(GLPipeline.factor) : nil
    }
    deinit { oogl_program_free(program) }

    static func factor(_ factor: MTLBlendFactor) -> UInt32 {
        switch factor {
        case .zero: 0
        case .one: 1
        case .sourceColor: 0x0300
        case .oneMinusSourceColor: 0x0301
        case .sourceAlpha: 0x0302
        case .oneMinusSourceAlpha: 0x0303
        case .destinationAlpha: 0x0304
        case .oneMinusDestinationAlpha: 0x0305
        case .destinationColor: 0x0306
        case .oneMinusDestinationColor: 0x0307
        case .sourceAlphaSaturated: 0x0308
        case .blendColor: 0x8001
        case .oneMinusBlendColor: 0x8002
        case .blendAlpha: 0x8003
        case .oneMinusBlendAlpha: 0x8004
        }
    }
}

final class GLDepthStencilState: MTLDepthStencilState, @unchecked Sendable {
    let label: String?
    let device: any MTLDevice
    let compare: MTLCompareFunction
    let write: Bool

    init(device: any MTLDevice, descriptor: MTLDepthStencilDescriptor) {
        self.device = device
        label = descriptor.label
        compare = descriptor.depthCompareFunction
        write = descriptor.isDepthWriteEnabled
    }

    /// GL's compare function for Metal's.
    var function: UInt32 {
        switch compare {
        case .never: 0x0200
        case .less: 0x0201
        case .equal: 0x0202
        case .lessEqual: 0x0203
        case .greater: 0x0204
        case .notEqual: 0x0205
        case .greaterEqual: 0x0206
        case .always: 0x0207
        }
    }

    /// GL's cull face for Metal's cull mode: 0 none, 1 front, 2 back.
    static func cull(_ mode: MTLCullMode) -> Int32 {
        switch mode {
        case .none: 0
        case .front: 1
        case .back: 2
        }
    }
}

final class GLReflection: MTLRenderPipelineReflection, @unchecked Sendable {
    private let vertex: [any MTLBinding]
    private let fragment: [any MTLBinding]
    init(vertex: [any MTLBinding], fragment: [any MTLBinding]) {
        self.vertex = vertex
        self.fragment = fragment
    }
    override var vertexBindings: [any MTLBinding] { vertex }
    override var fragmentBindings: [any MTLBinding] { fragment }
}

final class GLBufferBinding: MTLBufferBinding, @unchecked Sendable {
    let name: String
    let index: Int
    let bufferDataSize: Int
    let bufferAlignment: Int
    let bufferStructType: MTLStructType?
    init(_ reflected: MetalBufferReflection) {
        name = reflected.name
        index = reflected.index
        bufferDataSize = reflected.size
        bufferAlignment = reflected.alignment
        bufferStructType =
            reflected.members.isEmpty
            ? nil : MTLStructType(members: reflected.members.map { MTLStructMember(name: $0.name, offset: $0.offset) })
    }
}

final class GLSamplerState: MTLSamplerState, @unchecked Sendable {
    let label: String?
    let device: any MTLDevice
    init(device: any MTLDevice, label: String?) {
        self.device = device
        self.label = label
    }
}

final class GLCommandQueue: MTLCommandQueue, @unchecked Sendable {
    var label: String?
    let device: any MTLDevice
    init(device: any MTLDevice) { self.device = device }
    func makeCommandBuffer() -> (any MTLCommandBuffer)? { GLCommandBuffer(queue: self) }
}

final class GLCommandBuffer: MTLCommandBuffer, @unchecked Sendable {
    var label: String?
    let commandQueue: any MTLCommandQueue
    var device: any MTLDevice { commandQueue.device }
    private(set) var status = MTLCommandBufferStatus.notEnqueued
    private(set) var error: (any Error)?
    private var passes: [GLRenderEncoder] = []
    private var scheduled: [@Sendable (any MTLCommandBuffer) -> Void] = []
    private var completed: [@Sendable (any MTLCommandBuffer) -> Void] = []

    init(queue: any MTLCommandQueue) { commandQueue = queue }

    /// Runs the passes in turn, reads what they drew into a surface back into it, and says it is done.
    func commit() {
        guard status == .notEnqueued else { return }
        status = .committed
        for pass in passes where !pass.run() {
            error = metalError("the GPU refused a pass", code: 2)
        }
        passes = []
        status = error == nil ? .completed : .error
        for handler in scheduled { handler(self) }
        for handler in completed { handler(self) }
        scheduled = []
        completed = []
    }
    func waitUntilScheduled() {}
    func waitUntilCompleted() {}
    func addScheduledHandler(_ block: @escaping @Sendable (any MTLCommandBuffer) -> Void) { scheduled.append(block) }
    func addCompletedHandler(_ block: @escaping @Sendable (any MTLCommandBuffer) -> Void) { completed.append(block) }
    func present(_ drawable: any MTLDrawable) {}
    func makeRenderCommandEncoder(descriptor renderPassDescriptor: MTLRenderPassDescriptor)
        -> (any MTLRenderCommandEncoder)?
    {
        guard status == .notEnqueued, let color = renderPassDescriptor.colorAttachments[0],
            let target = color.texture as? GLTexture
        else { return nil }
        let depth = renderPassDescriptor.depthAttachment?.texture as? GLTexture
        let resolve = color.resolveTexture as? GLTexture
        let clearDepth =
            renderPassDescriptor.depthAttachment?.loadAction == .clear
            ? renderPassDescriptor.depthAttachment?.clearDepth : nil
        let pass = GLRenderEncoder(
            device: device, target: target, resolve: resolve,
            clear: color.loadAction == .clear ? color.clearColor : nil, depth: depth, clearDepth: clearDepth)
        passes.append(pass)
        return pass
    }
    func makeBlitCommandEncoder() -> (any MTLBlitCommandEncoder)? { nil }
    func makeComputeCommandEncoder() -> (any MTLComputeCommandEncoder)? { nil }
    func makeAccelerationStructureCommandEncoder() -> (any MTLAccelerationStructureCommandEncoder)? { nil }
}

final class GLRenderEncoder: MTLRenderCommandEncoder, @unchecked Sendable {
    struct Draw {
        var pipeline: GLPipeline
        var buffers: [Int32: [UInt8]]
        var vertexBuffers: [Int: [UInt8]]
        var textures: [Int: UInt32]
        var indices: [UInt8]
        var indexSize: Int
        var primitive: UInt32
        var first: Int
        var count: Int
        var instances: Int
        var depthState: GLDepthStencilState?
        var cull: Int32
        var frontCCW: Bool
        /// Kept until the pass has run: the textures it reads.
        var kept: [GLTexture]
    }

    var label: String?
    let device: any MTLDevice
    let target: GLTexture
    let resolve: GLTexture?
    let clear: MTLClearColor?
    let depth: GLTexture?
    let clearDepth: Double?
    private var pipeline: GLPipeline?
    private var depthState: GLDepthStencilState?
    private var cullMode = MTLCullMode.none
    private var winding = MTLWinding.clockwise
    private var buffers: [Int32: [UInt8]] = [:]
    private var vertexBuffers: [Int: [UInt8]] = [:]
    private var textures: [Int: GLTexture] = [:]
    private var draws: [Draw] = []

    init(
        device: any MTLDevice, target: GLTexture, resolve: GLTexture?, clear: MTLClearColor?, depth: GLTexture?,
        clearDepth: Double?
    ) {
        self.device = device
        self.target = target
        self.resolve = resolve
        self.clear = clear
        self.depth = depth
        self.clearDepth = clearDepth
    }

    func endEncoding() {}
    func pushDebugGroup(_ string: String) {}
    func popDebugGroup() {}
    func setRenderPipelineState(_ pipelineState: any MTLRenderPipelineState) { pipeline = pipelineState as? GLPipeline }
    func setDepthStencilState(_ depthStencilState: (any MTLDepthStencilState)?) {
        depthState = depthStencilState as? GLDepthStencilState
    }
    func setCullMode(_ cullMode: MTLCullMode) { self.cullMode = cullMode }
    func setFrontFacing(_ frontFacingWinding: MTLWinding) { winding = frontFacingWinding }
    func setTriangleFillMode(_ fillMode: MTLTriangleFillMode) {}
    func setDepthClipMode(_ depthClipMode: MTLDepthClipMode) {}
    func setViewport(_ viewport: MTLViewport) {}
    func setScissorRect(_ rect: MTLScissorRect) {}
    func setBlendColor(red: Float, green: Float, blue: Float, alpha: Float) {}

    private func bytes(_ binding: Int, _ pointer: UnsafeRawPointer?, _ length: Int) {
        guard (0..<32).contains(binding) else { return }
        buffers[Int32(binding)] = pointer.map { [UInt8](UnsafeRawBufferPointer(start: $0, count: max(length, 0))) }
    }
    func setVertexBuffer(_ buffer: (any MTLBuffer)?, offset: Int, index: Int) {
        bytes(
            MetalTranslation.vertexBase + index, buffer.map { UnsafeRawPointer($0.contents() + offset) },
            (buffer?.length ?? 0) - offset)
        // (the bytes the vertex descriptor's attributes read, by their buffer index)
        if let buffer, (0..<16).contains(index), offset <= buffer.length {
            let count = buffer.length - offset
            vertexBuffers[index] = [UInt8](
                UnsafeRawBufferPointer(start: UnsafeRawPointer(buffer.contents() + offset), count: count))
        }
    }
    func setVertexBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int) {
        self.bytes(MetalTranslation.vertexBase + index, bytes, length)
    }
    func setVertexTexture(_ texture: (any MTLTexture)?, index: Int) {
        textures[MetalTranslation.vertexBase + index] = texture as? GLTexture
    }
    func setVertexSamplerState(_ sampler: (any MTLSamplerState)?, index: Int) {}
    func setFragmentBuffer(_ buffer: (any MTLBuffer)?, offset: Int, index: Int) {
        bytes(index, buffer.map { UnsafeRawPointer($0.contents() + offset) }, (buffer?.length ?? 0) - offset)
    }
    func setFragmentBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int) { self.bytes(index, bytes, length) }
    func setFragmentTexture(_ texture: (any MTLTexture)?, index: Int) { textures[index] = texture as? GLTexture }
    func setFragmentSamplerState(_ sampler: (any MTLSamplerState)?, index: Int) {}
    func useResource(_ resource: any MTLResource, usage: MTLResourceUsage) {}

    private func append(
        _ pipeline: GLPipeline, primitive: UInt32, first: Int, count: Int, instances: Int, indices: [UInt8],
        indexSize: Int
    ) {
        draws.append(
            Draw(
                pipeline: pipeline, buffers: buffers, vertexBuffers: vertexBuffers, textures: textures.mapValues(\.id),
                indices: indices, indexSize: indexSize, primitive: primitive, first: first, count: count,
                instances: instances, depthState: depthState, cull: GLDepthStencilState.cull(cullMode),
                frontCCW: winding == .counterClockwise, kept: Array(textures.values)))
    }

    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int) {
        drawPrimitives(type: primitiveType, vertexStart: vertexStart, vertexCount: vertexCount, instanceCount: 1)
    }
    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int) {
        guard let pipeline, vertexCount > 0, instanceCount > 0 else { return }
        append(
            pipeline, primitive: Self.primitive(primitiveType), first: vertexStart, count: vertexCount,
            instances: instanceCount, indices: [], indexSize: 0)
    }
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer,
        indexBufferOffset: Int
    ) {
        drawIndexedPrimitives(
            type: primitiveType, indexCount: indexCount, indexType: indexType, indexBuffer: indexBuffer,
            indexBufferOffset: indexBufferOffset, instanceCount: 1)
    }
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer,
        indexBufferOffset: Int, instanceCount: Int
    ) {
        guard let pipeline, indexCount > 0, instanceCount > 0, indexBufferOffset <= indexBuffer.length else { return }
        let size = indexType == .uint16 ? 2 : 4
        let count = indexBuffer.length - indexBufferOffset
        let data = [UInt8](
            UnsafeRawBufferPointer(start: UnsafeRawPointer(indexBuffer.contents() + indexBufferOffset), count: count))
        append(
            pipeline, primitive: Self.primitive(primitiveType), first: 0, count: indexCount, instances: instanceCount,
            indices: data, indexSize: size)
    }

    private static func primitive(_ type: MTLPrimitiveType) -> UInt32 {
        switch type {
        case .point: 0
        case .line: 1
        case .lineStrip: 3
        case .triangle: 4
        case .triangleStrip: 5
        }
    }

    /// The pass on the GPU: begun and cleared, each draw in turn, ended (resolved when multisampled), and what it drew
    /// read back into the surface the output texture has.
    func run() -> Bool {
        var ok = true
        let multisampled = target.renderbuffer != 0
        let output = multisampled ? resolve : target
        var pass = OoglPass()
        pass.color = multisampled ? target.renderbuffer : target.id
        pass.colorRenderbuffer = multisampled ? 1 : 0
        pass.resolve = resolve?.id ?? 0
        pass.depth = depth?.renderbuffer ?? 0
        pass.width = Int32(target.width)
        pass.height = Int32(target.height)
        pass.samples = Int32(max(target.samples, 1))
        if let clear {
            pass.clearColor = 1
            pass.colorValue = (Float(clear.red), Float(clear.green), Float(clear.blue), Float(clear.alpha))
        }
        if let clearDepth, depth != nil {
            pass.clearDepth = 1
            pass.depthValue = Float(clearDepth)
        }
        if oogl_pass_begin(&pass) == 1 {
            for one in draws where !draw(one) { ok = false }
            if oogl_pass_end() != 1 { ok = false }
        } else {
            ok = false
        }
        draws = []
        if let output, output.surface != nil { output.readBack() }
        return ok
    }

    private func draw(_ one: Draw) -> Bool {
        let units = (one.textures.keys.max() ?? -1) + 1
        let ids = (0..<units).map { one.textures[$0] ?? 0 }
        let order = one.buffers.sorted { $0.key < $1.key }
        let vorder = one.vertexBuffers.filter { !$0.value.isEmpty }.sorted { $0.key < $1.key }
        let attrs: [OoglAttr] = one.pipeline.attributes.map {
            OoglAttr(
                location: Int32($0.location), bufferIndex: Int32($0.bufferIndex), components: Int32($0.components),
                integer: $0.integer ? 1 : 0, offset: Int32($0.offset), stride: Int32($0.stride))
        }
        return withExtendedLifetime(one.kept) {
            ids.withUnsafeBufferPointer { ids in
                func withBuffers(_ index: Int, _ made: [OoglBytes], _ done: ([OoglBytes]) -> Int32) -> Int32 {
                    guard index < order.count else { return done(made) }
                    return order[index].value.withUnsafeBytes { bytes in
                        withBuffers(
                            index + 1,
                            made + [
                                OoglBytes(
                                    binding: order[index].key, bytes: bytes.baseAddress, length: bytes.count)
                            ], done)
                    }
                }
                func withVertexBuffers(
                    _ index: Int, _ made: [OoglVertexBuffer], _ done: ([OoglVertexBuffer]) -> Int32
                ) -> Int32 {
                    guard index < vorder.count else { return done(made) }
                    return vorder[index].value.withUnsafeBytes { bytes in
                        withVertexBuffers(
                            index + 1,
                            made + [
                                OoglVertexBuffer(
                                    index: Int32(vorder[index].key), bytes: bytes.baseAddress, length: bytes.count)
                            ], done)
                    }
                }
                return withBuffers(0, []) { made in
                    made.withUnsafeBufferPointer { madePtr in
                        withVertexBuffers(0, []) { vbufs in
                            vbufs.withUnsafeBufferPointer { vbPtr in
                                attrs.withUnsafeBufferPointer { attrPtr in
                                    one.indices.withUnsafeBytes { indexBytes in
                                        var call = OoglDraw()
                                        call.program = one.pipeline.program
                                        if let factors = one.pipeline.blend {
                                            call.blend = 1
                                            call.blendFactors = (
                                                factors[0], factors[1], factors[2], factors[3]
                                            )
                                        }
                                        call.buffers = madePtr.baseAddress
                                        call.bufferCount = Int32(madePtr.count)
                                        call.attrs = attrPtr.baseAddress
                                        call.attrCount = Int32(attrPtr.count)
                                        call.vertexBuffers = vbPtr.baseAddress
                                        call.vertexBufferCount = Int32(vbPtr.count)
                                        if !one.indices.isEmpty, let base = indexBytes.baseAddress {
                                            call.indices = base
                                            call.indexBytes = indexBytes.count
                                            call.indexSize = Int32(one.indexSize)
                                        }
                                        call.textures = ids.baseAddress
                                        call.textureCount = Int32(units)
                                        call.primitive = one.primitive
                                        call.first = Int32(one.first)
                                        call.count = Int32(one.count)
                                        call.instances = Int32(one.instances)
                                        if let state = one.depthState {
                                            call.depthTest = 1
                                            call.depthWrite = state.write ? 1 : 0
                                            call.depthFunc = state.function
                                        }
                                        call.cull = one.cull
                                        call.frontCCW = one.frontCCW ? 1 : 0
                                        return oogl_draw(&call)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } == 1
    }
}

extension GLDevice {
    /// A texture over an IOSurface's memory.
    func texture(_ descriptor: MTLTextureDescriptor, over surface: IOSurface) -> (any MTLTexture)? {
        GLTexture(device: self, descriptor: descriptor, surface: surface)
    }
}
