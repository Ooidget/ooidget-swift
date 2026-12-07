public import Foundation
public import OoidgetCoreGraphics
public import OoidgetMetal

public protocol CAMetalDrawable: MTLDrawable {
    var texture: any MTLTexture { get }
    var layer: CAMetalLayer { get }
}

/// A layer a GPU draws into. With no device on this system it has no drawables, so nothing is drawn into it.
open class CAMetalLayer: CALayer {
    open var device: (any MTLDevice)?
    open var preferredDevice: (any MTLDevice)? { device }
    open var pixelFormat = MTLPixelFormat.bgra8Unorm
    open var framebufferOnly = true
    open var drawableSize = CGSize.zero
    open var maximumDrawableCount = 3
    open var presentsWithTransaction = false
    open var colorspace: CGColorSpace?
    open var wantsExtendedDynamicRangeContent = false
    open var displaySyncEnabled = true
    open var allowsNextDrawableTimeout = true

    /// The next picture to draw into: none without a device.
    open func nextDrawable() -> (any CAMetalDrawable)? { nil }
}
