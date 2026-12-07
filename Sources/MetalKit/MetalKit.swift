// swift-format-ignore-file: AlwaysUseLowerCamelCase

// MetalKit's texture loader: with no device there is no texture to load, so it always fails.
public import Foundation
@_exported public import Metal
public import ModelIO

public struct MTKTextureLoaderError: Error, Sendable { public let reason: String }

public final class MTKTextureLoader: NSObject, @unchecked Sendable {
    public struct Option: Hashable, RawRepresentable, Sendable, ExpressibleByStringLiteral {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(stringLiteral value: String) { rawValue = value }
        public static let SRGB = Option(rawValue: "MTKTextureLoaderOptionSRGB")
        public static let generateMipmaps = Option(rawValue: "MTKTextureLoaderOptionGenerateMipmaps")
        public static let textureUsage = Option(rawValue: "MTKTextureLoaderOptionTextureUsage")
        public static let textureStorageMode = Option(rawValue: "MTKTextureLoaderOptionTextureStorageMode")
        public static let allocateMipmaps = Option(rawValue: "MTKTextureLoaderOptionAllocateMipmaps")
        public static let origin = Option(rawValue: "MTKTextureLoaderOptionOrigin")
    }
    public let device: any MTLDevice
    public init(device: any MTLDevice) {
        self.device = device
        super.init()
    }
    public func newTexture(URL: URL, options: [Option: Any]? = nil) throws -> any MTLTexture {
        throw MTKTextureLoaderError(reason: "no device")
    }
    public func newTexture(data: Data, options: [Option: Any]? = nil) throws -> any MTLTexture {
        throw MTKTextureLoaderError(reason: "no device")
    }
    public func newTexture(texture: MDLTexture, options: [Option: Any]? = nil) throws -> any MTLTexture {
        throw MTKTextureLoaderError(reason: "no device")
    }
}
