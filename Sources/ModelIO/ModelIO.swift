// swift-format-ignore-file: AlwaysUseLowerCamelCase

// Model I/O's readers of 3D files, with no reader: `MDLAsset.canImportFileExtension` says no for every kind, which an app
// that shows models answers by saying the file cannot be read here.
public import Foundation
public import OoidgetSIMD

public let MDLVertexAttributePosition = "position"
public let MDLVertexAttributeNormal = "normal"
public let MDLVertexAttributeTextureCoordinate = "textureCoordinate"

public enum MDLVertexFormat: UInt, Sendable {
    case invalid = 0
    case float = 0x10001
    case float2 = 0x10002
    case float3 = 0x10003
    case float4 = 0x10004
    case uInt = 0x40001
    case uInt2, uInt3, uInt4
}
public enum MDLGeometryType: Int, Sendable {
    case points = 0
    case lines, triangles, triangleStrips, quads, variableTopology
}
public enum MDLIndexBitDepth: UInt, Sendable {
    case invalid = 0
    case uInt8 = 8
    case uInt16 = 16
    case uInt32 = 32
    public static let uint8 = uInt8
    public static let uint16 = uInt16
    public static let uint32 = uInt32
}
public enum MDLMaterialSemantic: UInt, Sendable {
    case none = 0
    case baseColor, subsurface, metallic, specular, specularExponent, specularTint, roughness
    case anisotropic, anisotropicRotation, sheen, sheenTint, clearcoat, clearcoatGloss, emission, bump
    case opacity, interfaceIndexOfRefraction, materialIndexOfRefraction, objectSpaceNormal, tangentSpaceNormal
    case displacement, displacementScale, ambientOcclusion, ambientOcclusionScale
}
public enum MDLMaterialPropertyType: UInt, Sendable {
    case none = 0
    case string, URL, texture, color, float, float2, float3, float4, matrix44
}

public final class MDLVertexAttribute: NSObject, @unchecked Sendable {
    public var name: String
    public var format: MDLVertexFormat
    public var offset: Int
    public var bufferIndex: Int
    public init(name: String, format: MDLVertexFormat, offset: Int, bufferIndex: Int) {
        (self.name, self.format, self.offset, self.bufferIndex) = (name, format, offset, bufferIndex)
        super.init()
    }
}
public final class MDLVertexBufferLayout: NSObject, @unchecked Sendable {
    public var stride: Int
    public init(stride: Int) { self.stride = stride }
}
public final class MDLVertexDescriptor: NSObject, @unchecked Sendable {
    public var attributes = NSMutableArray()
    public var layouts = NSMutableArray()
    public override init() { super.init() }
}

public final class MDLMeshBufferMap: NSObject, @unchecked Sendable {
    public let bytes: UnsafeMutableRawPointer
    init(bytes: UnsafeMutableRawPointer) { self.bytes = bytes }
}
public protocol MDLMeshBuffer: AnyObject {
    var length: Int { get }
    func map() -> MDLMeshBufferMap
}

public class MDLTexture: NSObject, @unchecked Sendable {}
public final class MDLTextureSampler: NSObject, @unchecked Sendable {
    public var texture: MDLTexture?
}
public final class MDLMaterialProperty: NSObject, @unchecked Sendable {
    public var name = ""
    public var semantic = MDLMaterialSemantic.none
    public var type = MDLMaterialPropertyType.none
    public var floatValue: Float = 0
    public var float3Value = SIMD3<Float>(repeating: 0)
    public var float4Value = SIMD4<Float>(repeating: 0)
    public var textureSamplerValue: MDLTextureSampler?
}
public final class MDLMaterial: NSObject, @unchecked Sendable {
    public func property(with semantic: MDLMaterialSemantic) -> MDLMaterialProperty? { nil }
}

public class MDLObject: NSObject, @unchecked Sendable {
    public var name = ""
    public var children: [MDLObject] = []
}
public final class MDLSubmesh: MDLObject, @unchecked Sendable {
    public var geometryType = MDLGeometryType.triangles
    public var indexCount = 0
    public var material: MDLMaterial?
    public func indexBuffer(asIndexType indexType: MDLIndexBitDepth) -> any MDLMeshBuffer { EmptyBuffer() }
}
private final class EmptyBuffer: MDLMeshBuffer {
    var length: Int { 0 }
    func map() -> MDLMeshBufferMap { MDLMeshBufferMap(bytes: UnsafeMutableRawPointer(bitPattern: 8)!) }
}
public final class MDLMesh: MDLObject, @unchecked Sendable {
    public var vertexDescriptor = MDLVertexDescriptor()
    public var vertexBuffers: [any MDLMeshBuffer] = []
    public var vertexCount = 0
    public var submeshes: NSMutableArray?
    public func addNormals(withAttributeNamed attributeName: String?, creaseThreshold: Float) {}
}
public final class MDLTransform: NSObject, @unchecked Sendable {
    public class func globalTransform(with object: MDLObject, atTime time: TimeInterval) -> simd_float4x4 {
        matrix_identity_float4x4
    }
}

public final class MDLAsset: NSObject, @unchecked Sendable {
    public var startTime: TimeInterval = 0
    public var endTime: TimeInterval = 0
    public init(url: URL?, vertexDescriptor: MDLVertexDescriptor?, bufferAllocator: AnyObject?) { super.init() }
    public class func canImportFileExtension(_ extension: String) -> Bool { false }
    public func loadTextures() {}
    public func childObjects(of objectClass: AnyClass) -> [MDLObject] { [] }
}
