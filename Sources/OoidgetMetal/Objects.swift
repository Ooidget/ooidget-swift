// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Metal's objects: the descriptors an app fills in (real classes, which keep what they are given) and the protocols
// of what a device makes, which the OpenGL device (GLDevice.swift) conforms to where there is a GPU.
public import Foundation
public import IOSurface
public import OoidgetSIMD

// MARK: Descriptors

public class MTLTextureDescriptor: NSObject, @unchecked Sendable {
    public var textureType = MTLTextureType.type2D
    public var pixelFormat = MTLPixelFormat.rgba8Unorm
    public var width = 1
    public var height = 1
    public var depth = 1
    public var mipmapLevelCount = 1
    public var sampleCount = 1
    public var arrayLength = 1
    public var usage = MTLTextureUsage.shaderRead
    public var storageMode = MTLStorageMode.shared
    public var cpuCacheMode = MTLCPUCacheMode.defaultCache
    public var hazardTrackingMode = MTLHazardTrackingMode.default
    public var resourceOptions = MTLResourceOptions()
    public var allowGPUOptimizedContents = true

    public class func texture2DDescriptor(pixelFormat: MTLPixelFormat, width: Int, height: Int, mipmapped: Bool)
        -> MTLTextureDescriptor
    {
        let made = MTLTextureDescriptor()
        made.pixelFormat = pixelFormat
        made.width = width
        made.height = height
        if mipmapped { made.mipmapLevelCount = max(1, Int(log2(Double(max(width, height)))) + 1) }
        return made
    }
    public class func textureCubeDescriptor(pixelFormat: MTLPixelFormat, size: Int, mipmapped: Bool)
        -> MTLTextureDescriptor
    {
        let made = texture2DDescriptor(pixelFormat: pixelFormat, width: size, height: size, mipmapped: mipmapped)
        made.textureType = .typeCube
        return made
    }
}

public class MTLRenderPassAttachmentDescriptor: NSObject, @unchecked Sendable {
    public var texture: (any MTLTexture)?
    public var level = 0
    public var slice = 0
    public var depthPlane = 0
    public var resolveTexture: (any MTLTexture)?
    public var resolveLevel = 0
    public var resolveSlice = 0
    public var loadAction = MTLLoadAction.dontCare
    public var storeAction = MTLStoreAction.dontCare
}
public final class MTLRenderPassColorAttachmentDescriptor: MTLRenderPassAttachmentDescriptor, @unchecked Sendable {
    public var clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
}
public final class MTLRenderPassDepthAttachmentDescriptor: MTLRenderPassAttachmentDescriptor, @unchecked Sendable {
    public var clearDepth = 1.0
    public var depthResolveFilter = MTLMultisampleDepthResolveFilter.sample0
}
public final class MTLRenderPassStencilAttachmentDescriptor: MTLRenderPassAttachmentDescriptor, @unchecked Sendable {
    public var clearStencil: UInt32 = 0
}
public final class MTLRenderPassColorAttachmentDescriptorArray: NSObject, @unchecked Sendable {
    private var items: [Int: MTLRenderPassColorAttachmentDescriptor] = [:]
    public subscript(index: Int) -> MTLRenderPassColorAttachmentDescriptor! {
        get {
            if let kept = items[index] { return kept }
            let made = MTLRenderPassColorAttachmentDescriptor()
            items[index] = made
            return made
        }
        set { items[index] = newValue }
    }
}
public final class MTLRenderPassSampleBufferAttachmentDescriptor: NSObject, @unchecked Sendable {
    public var sampleBuffer: (any MTLCounterSampleBuffer)?
    public var startOfVertexSampleIndex = 0
    public var endOfVertexSampleIndex = 0
    public var startOfFragmentSampleIndex = 0
    public var endOfFragmentSampleIndex = 0
}
public final class MTLRenderPassSampleBufferAttachmentDescriptorArray: NSObject, @unchecked Sendable {
    private var items: [Int: MTLRenderPassSampleBufferAttachmentDescriptor] = [:]
    public subscript(index: Int) -> MTLRenderPassSampleBufferAttachmentDescriptor? {
        get {
            if let kept = items[index] { return kept }
            let made = MTLRenderPassSampleBufferAttachmentDescriptor()
            items[index] = made
            return made
        }
        set { items[index] = newValue }
    }
}
public class MTLRenderPassDescriptor: NSObject, @unchecked Sendable {
    public let colorAttachments = MTLRenderPassColorAttachmentDescriptorArray()
    public var depthAttachment: MTLRenderPassDepthAttachmentDescriptor! = MTLRenderPassDepthAttachmentDescriptor()
    public var stencilAttachment: MTLRenderPassStencilAttachmentDescriptor! = MTLRenderPassStencilAttachmentDescriptor()
    public let sampleBufferAttachments = MTLRenderPassSampleBufferAttachmentDescriptorArray()
    public var renderTargetWidth = 0
    public var renderTargetHeight = 0
    public var defaultRasterSampleCount = 0
    public class func renderPassDescriptor() -> MTLRenderPassDescriptor { MTLRenderPassDescriptor() }
}
public final class MTLComputePassSampleBufferAttachmentDescriptor: NSObject, @unchecked Sendable {
    public var sampleBuffer: (any MTLCounterSampleBuffer)?
    public var startOfEncoderSampleIndex = 0
    public var endOfEncoderSampleIndex = 0
}
public final class MTLComputePassSampleBufferAttachmentDescriptorArray: NSObject, @unchecked Sendable {
    private var items: [Int: MTLComputePassSampleBufferAttachmentDescriptor] = [:]
    public subscript(index: Int) -> MTLComputePassSampleBufferAttachmentDescriptor? {
        get {
            if let kept = items[index] { return kept }
            let made = MTLComputePassSampleBufferAttachmentDescriptor()
            items[index] = made
            return made
        }
        set { items[index] = newValue }
    }
}
public final class MTLComputePassDescriptor: NSObject, @unchecked Sendable {
    public let sampleBufferAttachments = MTLComputePassSampleBufferAttachmentDescriptorArray()
    public var dispatchType = 0
    public class func computePassDescriptor() -> MTLComputePassDescriptor { MTLComputePassDescriptor() }
}
public final class MTLCounterSampleBufferDescriptor: NSObject, @unchecked Sendable {
    public var counterSet: (any MTLCounterSet)?
    public var storageMode = MTLStorageMode.shared
    public var sampleCount = 0
}
public protocol MTLCounterSet: AnyObject {
    var name: String { get }
}
public protocol MTLCounterSampleBuffer: AnyObject {
    var device: any MTLDevice { get }
    var sampleCount: Int { get }
    func resolveCounterRange(_ range: Range<Int>) throws -> Data?
}

public final class MTLRenderPipelineColorAttachmentDescriptor: NSObject, @unchecked Sendable {
    public var pixelFormat = MTLPixelFormat.invalid
    public var isBlendingEnabled = false
    public var sourceRGBBlendFactor = MTLBlendFactor.one
    public var destinationRGBBlendFactor = MTLBlendFactor.zero
    public var rgbBlendOperation = MTLBlendOperation.add
    public var sourceAlphaBlendFactor = MTLBlendFactor.one
    public var destinationAlphaBlendFactor = MTLBlendFactor.zero
    public var alphaBlendOperation = MTLBlendOperation.add
    public var writeMask = MTLColorWriteMask.all
}
public final class MTLRenderPipelineColorAttachmentDescriptorArray: NSObject, @unchecked Sendable {
    private var items: [Int: MTLRenderPipelineColorAttachmentDescriptor] = [:]
    public subscript(index: Int) -> MTLRenderPipelineColorAttachmentDescriptor! {
        get {
            if let kept = items[index] { return kept }
            let made = MTLRenderPipelineColorAttachmentDescriptor()
            items[index] = made
            return made
        }
        set { items[index] = newValue }
    }
}
public final class MTLVertexAttributeDescriptor: NSObject, @unchecked Sendable {
    public var format = MTLVertexFormat.invalid
    public var offset = 0
    public var bufferIndex = 0
}
public final class MTLVertexBufferLayoutDescriptor: NSObject, @unchecked Sendable {
    public var stride = 0
    public var stepFunction = MTLVertexStepFunction.perVertex
    public var stepRate = 1
}
public final class MTLVertexAttributeDescriptorArray: NSObject, @unchecked Sendable {
    private var items: [Int: MTLVertexAttributeDescriptor] = [:]
    public subscript(index: Int) -> MTLVertexAttributeDescriptor! {
        get {
            if let kept = items[index] { return kept }
            let made = MTLVertexAttributeDescriptor()
            items[index] = made
            return made
        }
        set { items[index] = newValue }
    }
}
public final class MTLVertexBufferLayoutDescriptorArray: NSObject, @unchecked Sendable {
    private var items: [Int: MTLVertexBufferLayoutDescriptor] = [:]
    public subscript(index: Int) -> MTLVertexBufferLayoutDescriptor! {
        get {
            if let kept = items[index] { return kept }
            let made = MTLVertexBufferLayoutDescriptor()
            items[index] = made
            return made
        }
        set { items[index] = newValue }
    }
}
public final class MTLVertexDescriptor: NSObject, @unchecked Sendable {
    public let attributes = MTLVertexAttributeDescriptorArray()
    public let layouts = MTLVertexBufferLayoutDescriptorArray()
    public class func vertexDescriptor() -> MTLVertexDescriptor { MTLVertexDescriptor() }
    public func reset() {}
}
public final class MTLRenderPipelineDescriptor: NSObject, @unchecked Sendable {
    public var label: String?
    public var vertexFunction: (any MTLFunction)?
    public var fragmentFunction: (any MTLFunction)?
    public var vertexDescriptor: MTLVertexDescriptor?
    public let colorAttachments = MTLRenderPipelineColorAttachmentDescriptorArray()
    public var depthAttachmentPixelFormat = MTLPixelFormat.invalid
    public var stencilAttachmentPixelFormat = MTLPixelFormat.invalid
    public var rasterSampleCount = 1
    public var sampleCount = 1
    public var isAlphaToCoverageEnabled = false
    public var isRasterizationEnabled = true
}
public struct MTLPipelineOption: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let argumentInfo = MTLPipelineOption(rawValue: 1)
    public static let bufferTypeInfo = MTLPipelineOption(rawValue: 2)
    public static let bindingInfo = MTLPipelineOption(rawValue: 1)
}
public class MTLRenderPipelineReflection: NSObject, @unchecked Sendable {
    public var vertexBindings: [any MTLBinding] { [] }
    public var fragmentBindings: [any MTLBinding] { [] }
}
public protocol MTLBinding: AnyObject {
    var name: String { get }
    var index: Int { get }
}
public protocol MTLBufferBinding: MTLBinding {
    var bufferDataSize: Int { get }
    var bufferAlignment: Int { get }
    var bufferStructType: MTLStructType? { get }
}
public final class MTLStructMember: NSObject, @unchecked Sendable {
    public let name: String
    public let offset: Int
    public init(name: String, offset: Int) { (self.name, self.offset) = (name, offset) }
}
public final class MTLStructType: NSObject, @unchecked Sendable {
    public let members: [MTLStructMember]
    public init(members: [MTLStructMember]) { self.members = members }
}
extension MTLBufferBinding {
    public var bufferStructType: MTLStructType? { nil }
}

public final class MTLSamplerDescriptor: NSObject, @unchecked Sendable {
    public var minFilter = MTLSamplerMinMagFilter.nearest
    public var magFilter = MTLSamplerMinMagFilter.nearest
    public var mipFilter = MTLSamplerMipFilter.notMipmapped
    public var sAddressMode = MTLSamplerAddressMode.clampToEdge
    public var tAddressMode = MTLSamplerAddressMode.clampToEdge
    public var rAddressMode = MTLSamplerAddressMode.clampToEdge
    public var maxAnisotropy = 1
    public var normalizedCoordinates = true
    public var label: String?
}
public final class MTLDepthStencilDescriptor: NSObject, @unchecked Sendable {
    public var depthCompareFunction = MTLCompareFunction.always
    public var isDepthWriteEnabled = false
    public var label: String?
}
public final class MTLCompileOptions: NSObject, @unchecked Sendable {
    public var fastMathEnabled = true
    public var languageVersion = MTLLanguageVersion.version3_0
    public var preprocessorMacros: [String: NSObject]?
}

public class MTLAccelerationStructureDescriptor: NSObject, @unchecked Sendable {}
public class MTLAccelerationStructureGeometryDescriptor: NSObject, @unchecked Sendable {
    public var intersectionFunctionTableOffset = 0
    public var allowDuplicateIntersectionFunctionInvocation = true
    public var opaque = false
    public var label: String?
}
public final class MTLAccelerationStructureTriangleGeometryDescriptor: MTLAccelerationStructureGeometryDescriptor,
    @unchecked Sendable
{
    public var vertexBuffer: (any MTLBuffer)?
    public var vertexBufferOffset = 0
    public var vertexStride = 0
    public var vertexFormat = MTLAttributeFormat.invalid
    public var indexBuffer: (any MTLBuffer)?
    public var indexBufferOffset = 0
    public var indexType = MTLIndexType.uint16
    public var triangleCount = 0
    public var primitiveDataBuffer: (any MTLBuffer)?
    public var primitiveDataBufferOffset = 0
    public var primitiveDataStride = 0
    public var primitiveDataElementSize = 0
}
public final class MTLPrimitiveAccelerationStructureDescriptor: MTLAccelerationStructureDescriptor,
    @unchecked Sendable
{
    public var geometryDescriptors: [MTLAccelerationStructureGeometryDescriptor]?
}
public enum MTLAccelerationStructureInstanceDescriptorType: UInt, Sendable { case `default` = 0 }
public final class MTLInstanceAccelerationStructureDescriptor: MTLAccelerationStructureDescriptor, @unchecked Sendable {
    public var instanceCount = 0
    public var instanceDescriptorBuffer: (any MTLBuffer)?
    public var instanceDescriptorBufferOffset = 0
    public var instanceDescriptorStride = 0
    public var instancedAccelerationStructures: [any MTLAccelerationStructure]?
    public var instanceDescriptorType = MTLAccelerationStructureInstanceDescriptorType.default
}

// MARK: Objects a device makes

public protocol MTLResource: AnyObject {
    var label: String? { get set }
    var device: any MTLDevice { get }
    var storageMode: MTLStorageMode { get }
    var allocatedSize: Int { get }
    var gpuResourceID: MTLResourceID { get }
}
extension MTLResource {
    public var gpuResourceID: MTLResourceID { 0 }
}

public protocol MTLTexture: MTLResource {
    var textureType: MTLTextureType { get }
    var pixelFormat: MTLPixelFormat { get }
    var width: Int { get }
    var height: Int { get }
    var depth: Int { get }
    var mipmapLevelCount: Int { get }
    var sampleCount: Int { get }
    var arrayLength: Int { get }
    var usage: MTLTextureUsage { get }
    var isFramebufferOnly: Bool { get }
    func replace(region: MTLRegion, mipmapLevel level: Int, withBytes pixelBytes: UnsafeRawPointer, bytesPerRow: Int)
    func replace(
        region: MTLRegion, mipmapLevel level: Int, slice: Int, withBytes pixelBytes: UnsafeRawPointer,
        bytesPerRow: Int, bytesPerImage: Int)
    func getBytes(
        _ pixelBytes: UnsafeMutableRawPointer, bytesPerRow: Int, from region: MTLRegion, mipmapLevel level: Int)
    func makeTextureView(pixelFormat: MTLPixelFormat) -> (any MTLTexture)?
    func makeTextureView(
        pixelFormat: MTLPixelFormat, textureType: MTLTextureType, levels levelRange: Range<Int>,
        slices sliceRange: Range<Int>
    ) -> (any MTLTexture)?
}

public protocol MTLBuffer: MTLResource {
    var length: Int { get }
    var gpuAddress: UInt64 { get }
    func contents() -> UnsafeMutableRawPointer
    func didModifyRange(_ range: Range<Int>)
}
extension MTLBuffer {
    public var gpuAddress: UInt64 { 0 }
}

public enum MTLDataType: UInt, Sendable {
    case invalid = 0
    case bool = 53
    case int = 29
    case int2, int3, int4
    case uint = 33
    case uint2, uint3, uint4
    case float = 3
    case float2, float3, float4
}
public final class MTLFunctionConstantValues: NSObject, @unchecked Sendable {
    public override init() { super.init() }
    public func setConstantValue(_ value: UnsafeRawPointer, type: MTLDataType, index: Int) {}
    public func setConstantValue(_ value: UnsafeRawPointer, type: MTLDataType, name: String) {}
    public func reset() {}
}

public protocol MTLFunction: AnyObject {
    var name: String { get }
    var label: String? { get set }
}
public protocol MTLLibrary: AnyObject {
    var label: String? { get set }
    var functionNames: [String] { get }
    func makeFunction(name: String) -> (any MTLFunction)?
}
extension MTLLibrary {
    public func makeFunction(name: String, constantValues: MTLFunctionConstantValues) throws -> any MTLFunction {
        guard let function = makeFunction(name: name) else { throw CocoaError(.featureUnsupported) }
        return function
    }
}
public protocol MTLSamplerState: AnyObject {
    var label: String? { get }
    var device: any MTLDevice { get }
}
public protocol MTLDepthStencilState: AnyObject {
    var label: String? { get }
    var device: any MTLDevice { get }
}
public protocol MTLRenderPipelineState: AnyObject {
    var label: String? { get }
    var device: any MTLDevice { get }
}
public protocol MTLComputePipelineState: AnyObject {
    var device: any MTLDevice { get }
    var maxTotalThreadsPerThreadgroup: Int { get }
    var threadExecutionWidth: Int { get }
}
public protocol MTLAccelerationStructure: MTLResource {
    var size: Int { get }
}
public protocol MTLDrawable: AnyObject {
    var drawableID: Int { get }
    func present()
}

public protocol MTLCommandEncoder: AnyObject {
    var label: String? { get set }
    var device: any MTLDevice { get }
    func endEncoding()
    func pushDebugGroup(_ string: String)
    func popDebugGroup()
}

public protocol MTLRenderCommandEncoder: MTLCommandEncoder {
    func setRenderPipelineState(_ pipelineState: any MTLRenderPipelineState)
    func setDepthStencilState(_ depthStencilState: (any MTLDepthStencilState)?)
    func setCullMode(_ cullMode: MTLCullMode)
    func setFrontFacing(_ frontFacingWinding: MTLWinding)
    func setTriangleFillMode(_ fillMode: MTLTriangleFillMode)
    func setDepthClipMode(_ depthClipMode: MTLDepthClipMode)
    func setViewport(_ viewport: MTLViewport)
    func setScissorRect(_ rect: MTLScissorRect)
    func setBlendColor(red: Float, green: Float, blue: Float, alpha: Float)
    func setVertexBuffer(_ buffer: (any MTLBuffer)?, offset: Int, index: Int)
    func setVertexBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int)
    func setVertexTexture(_ texture: (any MTLTexture)?, index: Int)
    func setVertexSamplerState(_ sampler: (any MTLSamplerState)?, index: Int)
    func setFragmentBuffer(_ buffer: (any MTLBuffer)?, offset: Int, index: Int)
    func setFragmentBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int)
    func setFragmentTexture(_ texture: (any MTLTexture)?, index: Int)
    func setFragmentSamplerState(_ sampler: (any MTLSamplerState)?, index: Int)
    func useResource(_ resource: any MTLResource, usage: MTLResourceUsage)
    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int)
    func drawPrimitives(
        type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int)
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer,
        indexBufferOffset: Int)
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer,
        indexBufferOffset: Int, instanceCount: Int)
}

public protocol MTLBlitCommandEncoder: MTLCommandEncoder {
    func generateMipmaps(for texture: any MTLTexture)
    func copy(from sourceTexture: any MTLTexture, to destinationTexture: any MTLTexture)
}
extension MTLBlitCommandEncoder {
    public func copy(
        from sourceTexture: any MTLTexture, sourceSlice: Int, sourceLevel: Int, to destinationTexture: any MTLTexture,
        destinationSlice: Int, destinationLevel: Int, sliceCount: Int, levelCount: Int
    ) {}
}
public protocol MTLComputeCommandEncoder: MTLCommandEncoder {
    func setComputePipelineState(_ state: any MTLComputePipelineState)
    func setTexture(_ texture: (any MTLTexture)?, index: Int)
    func setBuffer(_ buffer: (any MTLBuffer)?, offset: Int, index: Int)
    func setBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int)
    func useResource(_ resource: any MTLResource, usage: MTLResourceUsage)
    func dispatchThreads(_ threadsPerGrid: MTLSize, threadsPerThreadgroup: MTLSize)
    func dispatchThreadgroups(_ threadgroupsPerGrid: MTLSize, threadsPerThreadgroup: MTLSize)
}
public protocol MTLAccelerationStructureCommandEncoder: MTLCommandEncoder {
    func build(
        accelerationStructure: any MTLAccelerationStructure, descriptor: MTLAccelerationStructureDescriptor,
        scratchBuffer: any MTLBuffer, scratchBufferOffset: Int)
    func useResource(_ resource: any MTLResource, usage: MTLResourceUsage)
}

public protocol MTLCommandBuffer: AnyObject {
    var label: String? { get set }
    var device: any MTLDevice { get }
    var commandQueue: any MTLCommandQueue { get }
    var status: MTLCommandBufferStatus { get }
    var error: (any Error)? { get }
    var gpuStartTime: Double { get }
    var gpuEndTime: Double { get }
    func commit()
    func waitUntilScheduled()
    func waitUntilCompleted()
    func addScheduledHandler(_ block: @escaping @Sendable (any MTLCommandBuffer) -> Void)
    func addCompletedHandler(_ block: @escaping @Sendable (any MTLCommandBuffer) -> Void)
    func present(_ drawable: any MTLDrawable)
    func makeRenderCommandEncoder(descriptor renderPassDescriptor: MTLRenderPassDescriptor)
        -> (any MTLRenderCommandEncoder)?
    func makeBlitCommandEncoder() -> (any MTLBlitCommandEncoder)?
    func makeComputeCommandEncoder() -> (any MTLComputeCommandEncoder)?
    func makeComputeCommandEncoder(descriptor computePassDescriptor: MTLComputePassDescriptor)
        -> (any MTLComputeCommandEncoder)?
    func makeAccelerationStructureCommandEncoder() -> (any MTLAccelerationStructureCommandEncoder)?
}
extension MTLCommandBuffer {
    public var gpuStartTime: Double { 0 }
    public var gpuEndTime: Double { 0 }
    public func makeComputeCommandEncoder(descriptor computePassDescriptor: MTLComputePassDescriptor)
        -> (any MTLComputeCommandEncoder)?
    {
        makeComputeCommandEncoder()
    }
}
public protocol MTLCommandQueue: AnyObject {
    var label: String? { get set }
    var device: any MTLDevice { get }
    func makeCommandBuffer() -> (any MTLCommandBuffer)?
}

public protocol MTLDevice: AnyObject {
    var name: String { get }
    var supportsRaytracing: Bool { get }
    var hasUnifiedMemory: Bool { get }
    var maxBufferLength: Int { get }
    func supportsFamily(_ gpuFamily: MTLGPUFamily) -> Bool
    func makeCommandQueue() -> (any MTLCommandQueue)?
    func makeTexture(descriptor: MTLTextureDescriptor) -> (any MTLTexture)?
    func makeBuffer(length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeBuffer(bytes pointer: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeDefaultLibrary() -> (any MTLLibrary)?
    func makeLibrary(source: String, options: MTLCompileOptions?) throws -> any MTLLibrary
    func makeLibrary(data: Data) throws -> any MTLLibrary
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) throws -> any MTLRenderPipelineState
    func makeRenderPipelineState(
        descriptor: MTLRenderPipelineDescriptor, options: MTLPipelineOption,
        reflection: AutoreleasingUnsafeMutablePointer<MTLRenderPipelineReflection?>?
    ) throws -> any MTLRenderPipelineState
    func makeComputePipelineState(function computeFunction: any MTLFunction) throws -> any MTLComputePipelineState
    func makeSamplerState(descriptor: MTLSamplerDescriptor) -> (any MTLSamplerState)?
    func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> (any MTLDepthStencilState)?
    func makeAccelerationStructure(size: Int) -> (any MTLAccelerationStructure)?
    func makeAccelerationStructure(descriptor: MTLAccelerationStructureDescriptor)
        -> (any MTLAccelerationStructure)?
    func accelerationStructureSizes(descriptor: MTLAccelerationStructureDescriptor) -> MTLAccelerationStructureSizes
    func supportsCounterSampling(_ point: MTLCounterSamplingPoint) -> Bool
    var counterSets: [any MTLCounterSet]? { get }
    func makeCounterSampleBuffer(descriptor: MTLCounterSampleBufferDescriptor) throws -> any MTLCounterSampleBuffer
    func sampleTimestamps() -> MTLTimestamp
}
public enum MTLGPUFamily: Int, Sendable {
    case apple1 = 1001
    case apple7 = 1007
    case mac2 = 2002
    case common3 = 3003
    case metal3 = 5001
}

/// The device the app asks for: OpenGL on the GPU, as far as GLDevice draws (nil where there is none, or with
/// `OOIDGET_METAL=0`), so what draws with Metal and finds none says it cannot.
public func MTLCreateSystemDefaultDevice() -> (any MTLDevice)? { GLDevice.shared }
public func MTLCopyAllDevices() -> [any MTLDevice] { GLDevice.shared.map { [$0] } ?? [] }

extension MTLDevice {
    public func supportsCounterSampling(_ point: MTLCounterSamplingPoint) -> Bool { false }
    public var counterSets: [any MTLCounterSet]? { nil }
    public func makeCounterSampleBuffer(descriptor: MTLCounterSampleBufferDescriptor) throws
        -> any MTLCounterSampleBuffer
    {
        throw CocoaError(.featureUnsupported)
    }
    public func sampleTimestamps() -> MTLTimestamp { (cpu: 0, gpu: 0) }
    public func makeBuffer(bytes pointer: UnsafeRawPointer, length: Int) -> (any MTLBuffer)? {
        makeBuffer(bytes: pointer, length: length, options: [])
    }
    public func makeBuffer(length: Int) -> (any MTLBuffer)? { makeBuffer(length: length, options: []) }
    /// The library built with the app: none is here.
    public func makeDefaultLibrary(bundle: Bundle) throws -> any MTLLibrary {
        throw CocoaError(.featureUnsupported)
    }
    /// A texture over an IOSurface's memory, which what is drawn into it is read back into.
    public func makeTexture(descriptor: MTLTextureDescriptor, iosurface: IOSurfaceRef, plane: Int) -> (any MTLTexture)?
    {
        guard plane == 0, let device = self as? GLDevice else { return nil }
        return device.texture(descriptor, over: iosurface)
    }
}
extension MTLRenderCommandEncoder {
    public func setDepthBias(_ depthBias: Float, slopeScale: Float, clamp: Float) {}
    public func setFragmentAccelerationStructure(
        _ accelerationStructure: (any MTLAccelerationStructure)?, bufferIndex: Int
    ) {}
    public func useResources(_ resources: [any MTLResource], usage: MTLResourceUsage, stages: MTLRenderStages) {}
}
