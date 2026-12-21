// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Metal's value types and enumerations, as Apple's names them. There is no GPU API behind them here: no device is found
// (`MTLCreateSystemDefaultDevice` is nil), so what an app makes with them is never run, and an app that asks for a
// device and says "not available" when it gets none is what these are for.
@_exported public import Foundation
public import OoidgetSIMD

public typealias NSUInteger = UInt
/// (no autorelease pools here: an out parameter is an ordinary pointer)
public typealias AutoreleasingUnsafeMutablePointer<Pointee> = UnsafeMutablePointer<Pointee>

public enum MTLPixelFormat: UInt, Sendable {
    case invalid = 0
    case a8Unorm = 1
    case r8Unorm = 10
    case r8Unorm_srgb, r8Snorm, r8Uint, r8Sint
    case r16Unorm = 20
    case r16Snorm, r16Uint, r16Sint, r16Float
    case rg8Unorm = 30
    case rg8Unorm_srgb, rg8Snorm, rg8Uint, rg8Sint
    case r32Uint = 53
    case r32Sint, r32Float
    case rg16Unorm = 60
    case rg16Snorm, rg16Uint, rg16Sint, rg16Float
    case rgba8Unorm = 70
    case rgba8Unorm_srgb, rgba8Snorm, rgba8Uint, rgba8Sint
    case bgra8Unorm = 80
    case bgra8Unorm_srgb
    case rgb10a2Unorm = 90
    case rgb10a2Uint, rg11b10Float, rgb9e5Float
    case rg32Uint = 103
    case rg32Sint, rg32Float
    case rgba16Unorm = 110
    case rgba16Snorm, rgba16Uint, rgba16Sint, rgba16Float
    case rgba32Uint = 123
    case rgba32Sint, rgba32Float
    case depth16Unorm = 250
    case depth32Float, stencil8, depth24Unorm_stencil8, depth32Float_stencil8
}

public enum MTLStorageMode: UInt, Sendable {
    case shared = 0
    case managed, `private`, memoryless
}
public enum MTLCPUCacheMode: UInt, Sendable {
    case defaultCache = 0
    case writeCombined
}
public enum MTLHazardTrackingMode: UInt, Sendable {
    case `default` = 0
    case untracked, tracked
}
public enum MTLTextureType: UInt, Sendable {
    case type1D = 0
    case type1DArray, type2D, type2DArray, type2DMultisample, typeCube, typeCubeArray, type3D
    case type2DMultisampleArray, typeTextureBuffer
}
public struct MTLTextureUsage: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let unknown = MTLTextureUsage([])
    public static let shaderRead = MTLTextureUsage(rawValue: 1)
    public static let shaderWrite = MTLTextureUsage(rawValue: 2)
    public static let renderTarget = MTLTextureUsage(rawValue: 4)
    public static let pixelFormatView = MTLTextureUsage(rawValue: 16)
}
public struct MTLResourceOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let storageModeShared = MTLResourceOptions([])
    public static let storageModeManaged = MTLResourceOptions(rawValue: 1 << 4)
    public static let storageModePrivate = MTLResourceOptions(rawValue: 2 << 4)
    public static let storageModeMemoryless = MTLResourceOptions(rawValue: 3 << 4)
    public static let cpuCacheModeWriteCombined = MTLResourceOptions(rawValue: 1)
    public static let hazardTrackingModeUntracked = MTLResourceOptions(rawValue: 1 << 8)
}
public struct MTLResourceUsage: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let read = MTLResourceUsage(rawValue: 1)
    public static let write = MTLResourceUsage(rawValue: 2)
}

public enum MTLLoadAction: UInt, Sendable {
    case dontCare = 0
    case load, clear
}
public enum MTLStoreAction: UInt, Sendable {
    case dontCare = 0
    case store, multisampleResolve, storeAndMultisampleResolve, unknown, customSampleDepthStore
}
public enum MTLPrimitiveType: UInt, Sendable {
    case point = 0
    case line, lineStrip, triangle, triangleStrip
}
public enum MTLIndexType: UInt, Sendable {
    case uint16 = 0
    case uint32
}
public enum MTLCullMode: UInt, Sendable {
    case none = 0
    case front, back
}
public enum MTLWinding: UInt, Sendable {
    case clockwise = 0
    case counterClockwise
}
public enum MTLTriangleFillMode: UInt, Sendable {
    case fill = 0
    case lines
}
public enum MTLDepthClipMode: UInt, Sendable {
    case clip = 0
    case clamp
}
public enum MTLCompareFunction: UInt, Sendable {
    case never = 0
    case less, equal, lessEqual, greater, notEqual, greaterEqual, always
}
public enum MTLStencilOperation: UInt, Sendable {
    case keep = 0
    case zero, replace, incrementClamp, decrementClamp, invert, incrementWrap, decrementWrap
}
public enum MTLSamplerMinMagFilter: UInt, Sendable {
    case nearest = 0
    case linear
}
public enum MTLSamplerMipFilter: UInt, Sendable {
    case notMipmapped = 0
    case nearest, linear
}
public enum MTLSamplerAddressMode: UInt, Sendable {
    case clampToEdge = 0
    case mirrorClampToEdge, `repeat`, mirrorRepeat, clampToZero, clampToBorderColor
}
public enum MTLBlendFactor: UInt, Sendable {
    case zero = 0
    case one, sourceColor, oneMinusSourceColor, sourceAlpha, oneMinusSourceAlpha, destinationColor
    case oneMinusDestinationColor, destinationAlpha, oneMinusDestinationAlpha, sourceAlphaSaturated, blendColor
    case oneMinusBlendColor, blendAlpha, oneMinusBlendAlpha
}
public enum MTLBlendOperation: UInt, Sendable {
    case add = 0
    case subtract, reverseSubtract, min, max
}
public struct MTLColorWriteMask: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let none = MTLColorWriteMask([])
    public static let red = MTLColorWriteMask(rawValue: 8)
    public static let green = MTLColorWriteMask(rawValue: 4)
    public static let blue = MTLColorWriteMask(rawValue: 2)
    public static let alpha = MTLColorWriteMask(rawValue: 1)
    public static let all = MTLColorWriteMask(rawValue: 15)
}
public enum MTLVertexFormat: UInt, Sendable {
    case invalid = 0
    case uchar2 = 1
    case uchar3, uchar4, char2, char3, char4, uchar2Normalized, uchar3Normalized
    case uchar4Normalized, char2Normalized, char3Normalized, char4Normalized
    case ushort2, ushort3, ushort4, short2, short3, short4, ushort2Normalized, ushort3Normalized, ushort4Normalized
    case short2Normalized, short3Normalized, short4Normalized, half2, half3, half4
    case float = 28
    case float2, float3, float4, int, int2, int3, int4, uint, uint2, uint3, uint4
}
public enum MTLVertexStepFunction: UInt, Sendable {
    case constant = 0
    case perVertex, perInstance, perPatch, perPatchControlPoint
}
public enum MTLLanguageVersion: UInt, Sendable {
    case version1_0 = 65536
    case version1_1 = 65537
    case version1_2 = 65538
    case version2_0 = 131072
    case version2_1 = 131073
    case version2_2 = 131074
    case version2_3 = 131075
    case version2_4 = 131076
    case version3_0 = 196608
    case version3_1 = 196609
    case version3_2 = 196610
}
public enum MTLCommandBufferStatus: UInt, Sendable {
    case notEnqueued = 0
    case enqueued, committed, scheduled, completed, error
}
public enum MTLAttributeFormat: UInt, Sendable {
    case invalid = 0
    case float = 28
    case float2, float3, float4
}
public struct MTLRenderStages: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let vertex = MTLRenderStages(rawValue: 1)
    public static let fragment = MTLRenderStages(rawValue: 2)
}
public enum MTLMultisampleDepthResolveFilter: UInt, Sendable {
    case sample0 = 0
    case min, max
}

public struct MTLCounterSamplingPoint: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let atStageBoundary = MTLCounterSamplingPoint(rawValue: 1)
    public static let atDrawBoundary = MTLCounterSamplingPoint(rawValue: 2)
    public static let atTileDispatchBoundary = MTLCounterSamplingPoint(rawValue: 4)
    public static let atBlitBoundary = MTLCounterSamplingPoint(rawValue: 8)
}

public struct MTLCommonCounterSet: RawRepresentable, Equatable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let timestamp = MTLCommonCounterSet(rawValue: "timestamp")
    public static let stageUtilization = MTLCommonCounterSet(rawValue: "stageUtilization")
    public static let statistic = MTLCommonCounterSet(rawValue: "statistic")
}

public typealias MTLTimestamp = (cpu: UInt64, gpu: UInt64)
public typealias MTLResourceID = UInt64

public struct MTLCounterResultTimestamp: Equatable, Sendable {
    public var timestamp: UInt64
    public init() { timestamp = 0 }
    public init(timestamp: UInt64) { self.timestamp = timestamp }
}

public let MTLCounterErrorValue: UInt64 = UInt64.max

public struct MTLClearColor: Equatable, Sendable {
    public var red, green, blue, alpha: Double
    public init() { (red, green, blue, alpha) = (0, 0, 0, 0) }
    public init(red: Double, green: Double, blue: Double, alpha: Double) {
        (self.red, self.green, self.blue, self.alpha) = (red, green, blue, alpha)
    }
}
public struct MTLSize: Equatable, Sendable {
    public var width, height, depth: Int
    public init() { (width, height, depth) = (0, 0, 0) }
    public init(width: Int, height: Int, depth: Int) { (self.width, self.height, self.depth) = (width, height, depth) }
}
public struct MTLOrigin: Equatable, Sendable {
    public var x, y, z: Int
    public init() { (x, y, z) = (0, 0, 0) }
    public init(x: Int, y: Int, z: Int) { (self.x, self.y, self.z) = (x, y, z) }
}
public struct MTLRegion: Equatable, Sendable {
    public var origin: MTLOrigin
    public var size: MTLSize
    public init() { (origin, size) = (MTLOrigin(), MTLSize()) }
    public init(origin: MTLOrigin, size: MTLSize) { (self.origin, self.size) = (origin, size) }
}
public func MTLSizeMake(_ width: Int, _ height: Int, _ depth: Int) -> MTLSize {
    MTLSize(width: width, height: height, depth: depth)
}
public func MTLOriginMake(_ x: Int, _ y: Int, _ z: Int) -> MTLOrigin { MTLOrigin(x: x, y: y, z: z) }
public func MTLRegionMake2D(_ x: Int, _ y: Int, _ width: Int, _ height: Int) -> MTLRegion {
    MTLRegion(origin: MTLOrigin(x: x, y: y, z: 0), size: MTLSize(width: width, height: height, depth: 1))
}
public func MTLRegionMake3D(_ x: Int, _ y: Int, _ z: Int, _ width: Int, _ height: Int, _ depth: Int) -> MTLRegion {
    MTLRegion(origin: MTLOrigin(x: x, y: y, z: z), size: MTLSize(width: width, height: height, depth: depth))
}
public struct MTLViewport: Equatable, Sendable {
    public var originX, originY, width, height, znear, zfar: Double
    public init(originX: Double, originY: Double, width: Double, height: Double, znear: Double, zfar: Double) {
        (self.originX, self.originY, self.width, self.height, self.znear, self.zfar) =
            (originX, originY, width, height, znear, zfar)
    }
}
public struct MTLScissorRect: Equatable, Sendable {
    public var x, y, width, height: Int
    public init(x: Int, y: Int, width: Int, height: Int) {
        (self.x, self.y, self.width, self.height) = (x, y, width, height)
    }
}

/// Three floats with no padding, as shaders take them.
public struct MTLPackedFloat3: Equatable, Sendable {
    public var x, y, z: Float
    public init() { (x, y, z) = (0, 0, 0) }
    public init(x: Float, y: Float, z: Float) { (self.x, self.y, self.z) = (x, y, z) }
    public init(_ v: SIMD3<Float>) { (x, y, z) = (v.x, v.y, v.z) }
}
public func MTLPackedFloat3Make(_ x: Float, _ y: Float, _ z: Float) -> MTLPackedFloat3 {
    MTLPackedFloat3(x: x, y: y, z: z)
}
/// A 4 x 3 matrix as four columns of packed three floats.
public struct MTLPackedFloat4x3: Equatable, Sendable {
    public var columns: (MTLPackedFloat3, MTLPackedFloat3, MTLPackedFloat3, MTLPackedFloat3)
    public init() { columns = (MTLPackedFloat3(), MTLPackedFloat3(), MTLPackedFloat3(), MTLPackedFloat3()) }
    public init(columns: (MTLPackedFloat3, MTLPackedFloat3, MTLPackedFloat3, MTLPackedFloat3)) {
        self.columns = columns
    }
    public static func == (a: MTLPackedFloat4x3, b: MTLPackedFloat4x3) -> Bool { a.columns == b.columns }
}

public struct MTLAccelerationStructureInstanceOptions: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let disableTriangleCulling = MTLAccelerationStructureInstanceOptions(rawValue: 1)
    public static let triangleFrontFacingWindingCounterClockwise = MTLAccelerationStructureInstanceOptions(rawValue: 2)
    public static let opaque = MTLAccelerationStructureInstanceOptions(rawValue: 4)
    public static let nonOpaque = MTLAccelerationStructureInstanceOptions(rawValue: 8)
}
public struct MTLAccelerationStructureInstanceDescriptor: Sendable {
    public var transformationMatrix = MTLPackedFloat4x3()
    public var options = MTLAccelerationStructureInstanceOptions()
    public var mask: UInt32 = 0
    public var intersectionFunctionTableOffset: UInt32 = 0
    public var accelerationStructureIndex: UInt32 = 0
    public init() {}
}
public struct MTLAccelerationStructureSizes: Sendable {
    public var accelerationStructureSize = 0
    public var buildScratchBufferSize = 0
    public var refitScratchBufferSize = 0
}
