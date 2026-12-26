import ImageIO
import Metal
import QuartzCore
import UIKit
import simd

/// Draws the pit: the painting, the first row, the rail over their waists, the
/// air; and in a second, clear layer what is in front of the cards.
final class ArenaPitRenderer: @unchecked Sendable {
    static var pixelsPerPoint: CGFloat { GraphicsLoad.pixelsPerPoint }

    // Mirrors the struct in ArenaPit.metal.
    private struct Frame {
        var view: SIMD2<Float>
        var origin: SIMD2<Float>
        var size: SIMD2<Float>
        var shake: SIMD2<Float>
        var pan: SIMD2<Float>
        var zoom: Float
        var time: Float
        var fever: Float
        var fury: Float
        var light: Float
        var pad: Float = 0
        var eyes: SIMD4<Float>
        var pivot: SIMD2<Float>
        var pad2: SIMD2<Float> = .zero
    }

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let ground: MTLRenderPipelineState
    private let rail: MTLRenderPipelineState
    private let sprites: MTLRenderPipelineState
    /// bowl, mask, rail
    private let paint: [MTLTexture]
    private let atlas: MTLTexture

    /// Decodes four pictures: off the main thread.
    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let ground = WorldRenderer.pipeline(device, library, "pitScreenVertex", "pitBowlFragment", blends: false),
              let rail = WorldRenderer.pipeline(device, library, "pitScreenVertex", "pitRailFragment", blends: true),
              let sprites = WorldRenderer.pipeline(device, library, "pitSpriteVertex", "pitSpriteFragment", blends: true),
              let bowl = Self.texture(device, "pit-bowl"),
              let mask = Self.texture(device, "pit-mask"),
              let edge = Self.texture(device, "pit-rail", isGray: true),
              let atlas = Self.texture(device, "pit-atlas")
        else { return nil }
        self.device = device
        self.queue = queue
        self.ground = ground
        self.rail = rail
        self.sprites = sprites
        paint = [bowl, mask, edge]
        self.atlas = atlas
    }

    static func load() async -> ArenaPitRenderer? {
        await Task.detached(priority: .userInitiated) {
            MTLCreateSystemDefaultDevice().flatMap(ArenaPitRenderer.init(device:))
        }.value
    }

    /// The processor writes the pixels: `MTKTextureLoader` fills private
    /// textures by a GPU command iOS may drop without a word, and the picture
    /// stays empty (the city did, 2026-12-24).
    private static func texture(_ device: MTLDevice, _ name: String, isGray: Bool = false) -> MTLTexture? {
        guard let data = NSDataAsset(name: name)?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let width = image.width, height = image.height
        let row = width * (isGray ? 1 : 4)
        let space = isGray ? CGColorSpaceCreateDeviceGray() : (image.colorSpace ?? CGColorSpaceCreateDeviceRGB())
        let layout = isGray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: row,
                                      space: space, bitmapInfo: layout)
        else { return nil }
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let pixels = context.data else { return nil }

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: isGray ? .r8Unorm : .rgba8Unorm, width: width, height: height, mipmapped: false)
        descriptor.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: pixels, bytesPerRow: row)
        return texture
    }

    // MARK: Draw

    func drawBack(_ scene: ArenaPitScene, in layer: CAMetalLayer) {
        pass(scene, in: layer, isClear: false) { encoder, frame in
            encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            for (index, texture) in paint.enumerated() { encoder.setFragmentTexture(texture, index: index) }
            encoder.setRenderPipelineState(ground)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            draw(scene.row(), with: encoder)
            for (index, texture) in paint.enumerated() { encoder.setFragmentTexture(texture, index: index) }
            encoder.setRenderPipelineState(rail)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            draw(scene.air(), with: encoder)
        }
    }

    func drawFront(_ scene: ArenaPitScene, in layer: CAMetalLayer) {
        pass(scene, in: layer, isClear: true) { encoder, frame in
            encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            draw(scene.front(), with: encoder)
        }
    }

    private func pass(_ scene: ArenaPitScene, in layer: CAMetalLayer, isClear: Bool,
                      _ body: (MTLRenderCommandEncoder, inout Frame) -> Void) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = drawable.texture
        descriptor.colorAttachments[0].loadAction = isClear ? .clear : .dontCare
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        descriptor.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: descriptor) else { return }
        var bytes = frame(of: scene)
        body(encoder, &bytes)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    private func frame(of scene: ArenaPitScene) -> Frame {
        let place = scene.painting
        let dim = scene.beat.map { $0 < ArenaFightClock.covered ? 0.2 * ArenaDuelPose.ease($0 / 0.5) : 0 } ?? 0
        return Frame(
            view: SIMD2(Float(scene.view.width), Float(scene.view.height)),
            origin: SIMD2(Float(place.minX), Float(place.minY)),
            size: SIMD2(Float(place.width), Float(place.height)),
            shake: SIMD2<Float>(scene.shakeNow * 0.6),
            pan: SIMD2<Float>(scene.pan),
            zoom: Float(scene.zoom),
            // The hour is plenty: a day of it would run a Float out of digits.
            time: Float(scene.time.truncatingRemainder(dividingBy: 3600)),
            fever: Float(min(1.3, scene.fever)),
            fury: Float(min(1, scene.fury)),
            light: Float(1 - dim),
            eyes: SIMD4(SIMD3<Float>(scene.eyes), 1),
            pivot: SIMD2<Float>(scene.pivot)
        )
    }

    private func draw(_ list: [PitSprite], with encoder: MTLRenderCommandEncoder) {
        guard !list.isEmpty,
              let buffer = device.makeBuffer(bytes: list, length: MemoryLayout<PitSprite>.stride * list.count,
                                             options: .storageModeShared)
        else { return }
        encoder.setRenderPipelineState(sprites)
        encoder.setVertexBuffer(buffer, offset: 0, index: 1)
        encoder.setFragmentTexture(atlas, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: list.count)
    }
}
