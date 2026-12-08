// swift-format-ignore-file: AlwaysUseLowerCamelCase

public import Foundation
public import OoidgetCoreGraphics
public import OoidgetMetal

/// What an animation says, kept by the layer it is added to and not run yet (a layer shows its model).
open class CAAnimation: CAAction, @unchecked Sendable {
    open var duration: CFTimeInterval = 0
    open var beginTime: CFTimeInterval = 0
    open var speed: Float = 1
    open var repeatCount: Float = 0
    open var repeatDuration: CFTimeInterval = 0
    open var autoreverses = false
    open var isRemovedOnCompletion = true
    open var timingFunction: CAMediaTimingFunction?
    public init() {}
}

open class CAPropertyAnimation: CAAnimation, @unchecked Sendable {
    open var keyPath: String?
    public init(keyPath: String?) {
        self.keyPath = keyPath
        super.init()
    }
}

open class CABasicAnimation: CAPropertyAnimation, @unchecked Sendable {
    open var fromValue: Any?
    open var toValue: Any?
    open var byValue: Any?
}

public struct CAAnimationCalculationMode: RawRepresentable, Hashable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let linear = CAAnimationCalculationMode(rawValue: "linear")
    public static let discrete = CAAnimationCalculationMode(rawValue: "discrete")
    public static let paced = CAAnimationCalculationMode(rawValue: "paced")
    public static let cubic = CAAnimationCalculationMode(rawValue: "cubic")
}

open class CAKeyframeAnimation: CAPropertyAnimation, @unchecked Sendable {
    open var values: [Any]?
    open var keyTimes: [NSNumber]?
    open var calculationMode = CAAnimationCalculationMode.linear
    open var timingFunctions: [CAMediaTimingFunction]?
}

public let kCARendererColorSpace = "kCARendererColorSpace"
public let kCARendererMetalCommandQueue = "kCARendererMetalCommandQueue"

/// A layer tree drawn into a Metal texture: on the CPU, as a window's layers are, then given to the texture. As Core
/// Animation's y goes up, the texture's first row is the bottom of `bounds`. The texture is left as it was when the
/// tree draws nothing (no colours, contents, borders or drawing layers in it), as an app clears it first.
open class CARenderer: NSObject, @unchecked Sendable {
    open var layer: CALayer?
    open var bounds = CGRect.zero
    private let texture: any MTLTexture
    private var pixels: [UInt8] = []
    private var rows: [UInt8] = []
    /// The draw list `rows` holds the picture of, and the renderer's state it was drawn in: a tree that draws the same
    /// is not rasterized again.
    private var drawnList: [UInt8]?
    private var drawnWith = 0

    public init(mtlTexture: any MTLTexture, options: [String: Any]? = nil) {
        texture = mtlTexture
        super.init()
    }
    open func beginFrame(atTime timeInterval: CFTimeInterval, timeStamp: UnsafeMutablePointer<CVTimeStampPlaceholder>?)
    {}
    open func addUpdate(_ updateRect: CGRect) {}

    open func render() {
        guard let layer, !Self.drawsNothing(layer) else { return }
        let width = texture.width
        let height = texture.height
        let row = width * 4
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return }
        // (`_render`: a renderer applies the root's own `isGeometryFlipped`, which `render(in:)` does not)
        // (what the tree draws, said first: it costs little beside rasterizing it, shadows and all)
        let recording = CGContext()
        recording.translateBy(x: -bounds.minX, y: -bounds.minY)
        layer._render(in: recording, own: nil)
        recording.finish()
        let list = recording.painter.bytes
        let state = _CGRasterizer.generation
        if list == drawnList, state == drawnWith, rows.count == row * height { return give(width, height) }
        drawnList = nil
        if pixels.count != row * height {
            pixels = [UInt8](repeating: 0, count: row * height)
            rows = pixels
        } else {
            pixels.withUnsafeMutableBytes { $0.initializeMemory(as: UInt8.self, repeating: 0) }
        }
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let drawn = pixels.withUnsafeMutableBytes { memory -> Bool in
            guard
                let context = CGContext(
                    data: memory.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: row,
                    space: space, bitmapInfo: info)
            else { return false }
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            layer._render(in: context, own: nil)
            return context.data != nil && !context._drawFailed
        }
        guard drawn else { return }
        // (a bitmap's first row is its top; the texture's, the bottom)
        pixels.withUnsafeBytes { from in
            rows.withUnsafeMutableBytes { to in
                for y in 0..<height {
                    to.baseAddress!.advanced(by: (height - 1 - y) * row).copyMemory(
                        from: from.baseAddress!.advanced(by: y * row), byteCount: row)
                }
            }
        }
        (drawnList, drawnWith) = (list, state)
        give(width, height)
    }

    private func give(_ width: Int, _ height: Int) {
        rows.withUnsafeBytes {
            texture.replace(
                region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: $0.baseAddress!,
                bytesPerRow: width * 4)
        }
    }
    open func endFrame() {}
    open func nextFrameTime() -> CFTimeInterval { .infinity }

    /// Whether a tree has nothing to draw: plain layers with no colour, contents or border, all the way down.
    static func drawsNothing(_ layer: CALayer) -> Bool {
        if layer.isHidden || layer.opacity <= 0 { return true }
        guard type(of: layer) == CALayer.self, layer.backgroundColor == nil, layer.contents == nil,
            layer.borderWidth <= 0 || layer.borderColor == nil, layer.shadowOpacity <= 0 || layer.shadowColor == nil,
            layer.delegate == nil
        else { return false }
        return (layer.sublayers ?? []).allSatisfy(drawsNothing)
    }
}
public struct CVTimeStampPlaceholder: Sendable {}
