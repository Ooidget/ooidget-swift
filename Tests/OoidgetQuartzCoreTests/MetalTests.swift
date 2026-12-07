import Foundation
import OoidgetMetal
import Testing

@testable import OoidgetQuartzCore

@Suite struct MetalTests {
    /// A device is the GPU's where there is one (OoidgetMetalTests); a Metal layer has no drawable either way.
    @Test func aMetalLayerHasNoDrawable() {
        #expect((MTLCreateSystemDefaultDevice() == nil) == MTLCopyAllDevices().isEmpty)
        let layer = CAMetalLayer()
        layer.drawableSize = CGSize(width: 64, height: 32)
        #expect(layer.nextDrawable() == nil && layer.device == nil && layer.pixelFormat == .bgra8Unorm)
    }

    @Test func descriptorsKeepWhatTheyAreGiven() {
        let texture = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: 256, height: 128, mipmapped: true)
        texture.usage = [.shaderRead, .renderTarget]
        #expect(texture.mipmapLevelCount == 9 && texture.usage.contains(.renderTarget) && texture.height == 128)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 1, green: 0, blue: 0, alpha: 1)
        #expect(pass.colorAttachments[0].loadAction == .clear && pass.colorAttachments[0].clearColor.red == 1)
        let pipeline = MTLRenderPipelineDescriptor()
        pipeline.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline.colorAttachments[0].isBlendingEnabled = true
        let vertex = MTLVertexDescriptor()
        vertex.attributes[1].offset = 12
        vertex.layouts[0].stride = 32
        #expect(pipeline.colorAttachments[0].isBlendingEnabled && vertex.attributes[1].offset == 12)
        #expect(vertex.layouts[0].stride == 32 && MTLRegionMake2D(1, 2, 3, 4).size.depth == 1)
    }
}
