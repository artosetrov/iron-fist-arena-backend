import Metal
import QuartzCore
import UIKit
import simd

/// Draws the mine: the painting, then what stands and flies in it. See LivingMine.metal.
final class MineRenderer: @unchecked Sendable {
    static var pixelsPerPoint: CGFloat { GraphicsLoad.pixelsPerPoint }

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let world: MTLRenderPipelineState
    private let quads: MTLRenderPipelineState
    /// painting, maps
    private let paint: [MTLTexture]
    /// atlas, its cover
    private let pictures: [MTLTexture]

    /// Unpacks the paintings: off the main thread.
    static func load() async -> MineRenderer? {
        await Task.detached(priority: .userInitiated) {
            MTLCreateSystemDefaultDevice().flatMap(MineRenderer.init(device:))
        }.value
    }

    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let world = WorldRenderer.pipeline(device, library, "mineWorldVertex", "mineWorldFragment", blends: false),
              let quads = WorldRenderer.pipeline(device, library, "mineQuadVertex", "mineQuadFragment", blends: true),
              let painting = WorldRenderer.texture(device, "mine-world", mipmapped: true),
              let maps = WorldRenderer.texture(device, "mine-mask", mipmapped: false),
              let atlas = WorldRenderer.texture(device, "mine-atlas", mipmapped: true),
              let covers = WorldRenderer.texture(device, "mine-atlas-mask", mipmapped: true)
        else { return nil }
        self.device = device
        self.queue = queue
        self.world = world
        self.quads = quads
        paint = [painting, maps]
        pictures = [atlas, covers]
    }

    /// Main thread only.
    func draw(_ frame: MineFrameUniforms, lamps: [MineLamp], quads list: [MineQuad], in layer: CAMetalLayer) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        var frame = frame
        encoder.setVertexBytes(&frame, length: MemoryLayout<MineFrameUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<MineFrameUniforms>.stride, index: 0)
        encoder.setFragmentBytes(lamps, length: MemoryLayout<MineLamp>.stride * lamps.count, index: 1)

        encoder.setRenderPipelineState(world)
        for (index, texture) in paint.enumerated() { encoder.setFragmentTexture(texture, index: index) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if !list.isEmpty, let buffer = device.makeBuffer(bytes: list, length: MemoryLayout<MineQuad>.stride * list.count,
                                                         options: .storageModeShared) {
            encoder.setRenderPipelineState(quads)
            encoder.setVertexBuffer(buffer, offset: 0, index: 1)
            for (index, texture) in pictures.enumerated() { encoder.setFragmentTexture(texture, index: index) }
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: list.count)
        }
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }
}
