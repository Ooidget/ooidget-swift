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

/// A layer tree drawn into a Metal texture: with no device there is no texture, so nothing is drawn.
open class CARenderer: NSObject, @unchecked Sendable {
    open var layer: CALayer?
    open var bounds = CGRect.zero
    public init(mtlTexture: any MTLTexture, options: [String: Any]? = nil) { super.init() }
    open func beginFrame(atTime timeInterval: CFTimeInterval, timeStamp: UnsafeMutablePointer<CVTimeStampPlaceholder>?)
    {}
    open func addUpdate(_ updateRect: CGRect) {}
    open func render() {}
    open func endFrame() {}
    open func nextFrameTime() -> CFTimeInterval { .infinity }
}
public struct CVTimeStampPlaceholder: Sendable {}
