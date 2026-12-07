// swift-format-ignore-file: AlwaysUseLowerCamelCase

// A Metal device over OpenGL 4.5 on a context of its own (COoidgetGL): what draws a render pass of full-screen
// fragment shaders, as an app's shader effects are, into 8-bit textures that may be over an IOSurface. Libraries are
// Metal source translated to GLSL (MetalTranslation.swift); a command buffer runs when it is committed, so waiting on it
// returns at once. Not here: compute, blits, depth and stencil, multisampling, vertex descriptors, and textures other
// than 2D ones of 8-bit RGBA or BGRA.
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
    func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> (any MTLDepthStencilState)? { nil }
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
    let id: UInt32
    let width: Int
    let height: Int
    let pixelFormat: MTLPixelFormat
    let usage: MTLTextureUsage
    /// The memory the texture's pictures are read back into after each pass that draws into it.
    let surface: IOSurface?
    private var rgba: Int32 { pixelFormat == .rgba8Unorm || pixelFormat == .rgba8Unorm_srgb ? 1 : 0 }

    init?(device: GLDevice, descriptor: MTLTextureDescriptor, surface: IOSurface?) {
        let formats: [MTLPixelFormat] = [.bgra8Unorm, .bgra8Unorm_srgb, .rgba8Unorm, .rgba8Unorm_srgb]
        guard descriptor.textureType == .type2D, descriptor.sampleCount == 1,
            formats.contains(descriptor.pixelFormat)
        else { return nil }
        if let surface {
            guard surface.width == descriptor.width, surface.height == descriptor.height, surface.bytesPerElement == 4
            else { return nil }
        }
        let id = oogl_texture_make(Int32(clamping: descriptor.width), Int32(clamping: descriptor.height))
        guard id != 0 else { return nil }
        self.device = device
        self.id = id
        width = descriptor.width
        height = descriptor.height
        pixelFormat = descriptor.pixelFormat
        usage = descriptor.usage
        self.surface = surface
        if let surface {
            oogl_texture_write(
                id, 0, 0, Int32(width), Int32(height), surface.baseAddress, Int32(surface.bytesPerRow), rgba)
        }
    }
    deinit { oogl_texture_free(id) }

    var storageMode: MTLStorageMode { .private }
    var allocatedSize: Int { width * height * 4 }
    var textureType: MTLTextureType { .type2D }
    var depth: Int { 1 }
    var mipmapLevelCount: Int { 1 }
    var sampleCount: Int { 1 }
    var arrayLength: Int { 1 }
    var isFramebufferOnly: Bool { false }

    private func inside(_ region: MTLRegion) -> Bool {
        region.origin.x >= 0 && region.origin.y >= 0 && region.size.width > 0 && region.size.height > 0
            && region.origin.x + region.size.width <= width && region.origin.y + region.size.height <= height
    }

    func replace(region: MTLRegion, mipmapLevel level: Int, withBytes pixelBytes: UnsafeRawPointer, bytesPerRow: Int) {
        guard level == 0, inside(region) else { return }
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
        guard level == 0, inside(region), bytesPerRow % 4 == 0 else { return }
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
        guard let surface else { return }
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
    let label: String?
    let device: any MTLDevice
    let program: UInt32
    let vertex: GLFunction
    let fragment: GLFunction
    let blend: [UInt32]?

    init(device: GLDevice, descriptor: MTLRenderPipelineDescriptor) throws {
        guard let vertex = descriptor.vertexFunction as? GLFunction, vertex.stage == .vertex,
            let fragment = descriptor.fragmentFunction as? GLFunction, fragment.stage == .fragment
        else { throw metalError("a pipeline needs a vertex function and a fragment function", code: 1) }
        if descriptor.vertexDescriptor != nil || descriptor.rasterSampleCount > 1
            || descriptor.depthAttachmentPixelFormat != .invalid
        {
            throw metalError("vertex descriptors, multisampling and depth are not drawn here", code: 1)
        }
        var log = [CChar](repeating: 0, count: 4096)
        let program = oogl_program_make(vertex.shader, fragment.shader, &log, log.count)
        guard program != 0 else { throw metalError(String(cString: log), code: 1) }
        self.device = device
        self.program = program
        self.vertex = vertex
        self.fragment = fragment
        label = descriptor.label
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
        guard status == .notEnqueued, let target = renderPassDescriptor.colorAttachments[0].texture as? GLTexture
        else { return nil }
        let color = renderPassDescriptor.colorAttachments[0]!
        let pass = GLRenderEncoder(
            device: device, target: target, clear: color.loadAction == .clear ? color.clearColor : nil)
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
        var textures: [Int: UInt32]
        var primitive: UInt32
        var first: Int
        var count: Int
        var instances: Int
        /// Kept until the pass has run: the textures it reads.
        var kept: [GLTexture]
    }

    var label: String?
    let device: any MTLDevice
    let target: GLTexture
    let clear: MTLClearColor?
    private var pipeline: GLPipeline?
    private var buffers: [Int32: [UInt8]] = [:]
    private var textures: [Int: GLTexture] = [:]
    private var draws: [Draw] = []

    init(device: any MTLDevice, target: GLTexture, clear: MTLClearColor?) {
        self.device = device
        self.target = target
        self.clear = clear
    }

    func endEncoding() {}
    func pushDebugGroup(_ string: String) {}
    func popDebugGroup() {}
    func setRenderPipelineState(_ pipelineState: any MTLRenderPipelineState) { pipeline = pipelineState as? GLPipeline }
    func setDepthStencilState(_ depthStencilState: (any MTLDepthStencilState)?) {}
    func setCullMode(_ cullMode: MTLCullMode) {}
    func setFrontFacing(_ frontFacingWinding: MTLWinding) {}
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

    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int) {
        drawPrimitives(type: primitiveType, vertexStart: vertexStart, vertexCount: vertexCount, instanceCount: 1)
    }
    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int) {
        guard let pipeline, vertexCount > 0, instanceCount > 0 else { return }
        let primitive: UInt32 =
            switch primitiveType {
            case .point: 0
            case .line: 1
            case .lineStrip: 3
            case .triangle: 4
            case .triangleStrip: 5
            }
        draws.append(
            Draw(
                pipeline: pipeline, buffers: buffers, textures: textures.mapValues(\.id), primitive: primitive,
                first: vertexStart, count: vertexCount, instances: instanceCount, kept: Array(textures.values)))
    }
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer,
        indexBufferOffset: Int
    ) {}
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer,
        indexBufferOffset: Int, instanceCount: Int
    ) {}

    /// The pass on the GPU: cleared if it says so, each draw in turn, and what it drew read back into a surface.
    func run() -> Bool {
        var ok = true
        var color: [Float] = [0, 0, 0, 0]
        if let clear { color = [Float(clear.red), Float(clear.green), Float(clear.blue), Float(clear.alpha)] }
        if draws.isEmpty {
            if clear != nil { ok = draw(nil, clearing: true, color: color) }
        } else {
            for (index, one) in draws.enumerated() where !draw(one, clearing: index == 0 && clear != nil, color: color)
            {
                ok = false
            }
        }
        draws = []
        target.readBack()
        return ok
    }

    private func draw(_ one: Draw?, clearing: Bool, color: [Float]) -> Bool {
        let units = (one?.textures.keys.max() ?? -1) + 1
        let ids = (0..<units).map { one?.textures[$0] ?? 0 }
        let order = (one?.buffers ?? [:]).sorted { $0.key < $1.key }
        return withExtendedLifetime(one?.kept) {
            ids.withUnsafeBufferPointer { ids in
                func given(_ index: Int, _ made: [OoglBytes]) -> Int32 {
                    guard index < order.count else {
                        var call = OoglDraw()
                        call.program = one?.pipeline.program ?? 0
                        call.target = target.id
                        call.targetWidth = Int32(target.width)
                        call.targetHeight = Int32(target.height)
                        call.clear = clearing ? 1 : 0
                        call.clearColor = (color[0], color[1], color[2], color[3])
                        if let factors = one?.pipeline.blend {
                            call.blend = 1
                            call.blendFactors = (factors[0], factors[1], factors[2], factors[3])
                        }
                        call.textures = ids.baseAddress
                        call.textureCount = Int32(units)
                        call.primitive = one?.primitive ?? 4
                        call.first = Int32(one?.first ?? 0)
                        call.count = Int32(one?.count ?? 0)
                        call.instances = Int32(one?.instances ?? 1)
                        return made.withUnsafeBufferPointer { list in
                            call.buffers = list.baseAddress
                            call.bufferCount = Int32(list.count)
                            return oogl_draw(&call)
                        }
                    }
                    // (each buffer's bytes held still while the call is made)
                    return order[index].value.withUnsafeBytes { bytes in
                        given(
                            index + 1,
                            made + [OoglBytes(binding: order[index].key, bytes: bytes.baseAddress, length: bytes.count)]
                        )
                    }
                }
                return given(0, []) == 1
            }
        }
    }
}

extension GLDevice {
    /// A texture over an IOSurface's memory.
    func texture(_ descriptor: MTLTextureDescriptor, over surface: IOSurface) -> (any MTLTexture)? {
        GLTexture(device: self, descriptor: descriptor, surface: surface)
    }
}
