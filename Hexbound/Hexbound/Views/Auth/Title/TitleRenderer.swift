import ImageIO
import Metal
import QuartzCore
import UIKit
import simd

// Both mirror the structs in TitleScene.metal.
struct TitleFrame {
    var titan: SIMD4<Float> = .zero
    var beast: SIMD4<Float> = .zero
    var view: SIMD2<Float> = SIMD2(1, 1)
    var origin: SIMD2<Float> = .zero
    var pivot: SIMD2<Float> = .zero
    var scale: Float = 1
    var zoom: Float = 1
    var time: Float = 0
    var lids: Float = 0
    var flash: Float = 0
    var pad: Float = 0
}

struct TitleDraw {
    enum Body: Int32 { case titan, dragon, layer }
    enum Paint: Int32 { case cutout, titan, iris, world, mist, light, drop, dark, roundDark, crow, lightning }

    var rect: SIMD4<Float>
    var source: SIMD4<Float> = SIMD4(0, 0, 1, 1)
    var color: SIMD4<Float> = SIMD4(1, 1, 1, 1)
    var shade: SIMD4<Float> = .zero
    var shift: SIMD2<Float> = .zero
    var centre: SIMD2<Float> = .zero
    var reach: SIMD2<Float> = .zero
    var phase: Float = 0
    var sway: Float = 0
    var ripple: Float = 0
    var body: Int32 = Body.layer.rawValue
    var paint: Int32 = Paint.cutout.rawValue
    var pad: Int32 = 0
}

/// One layer of the scene, in the order it is laid.
struct TitleLayer {
    var art: TitleArt?
    /// Bent on a grid, or a plain square.
    var bends = false
    var draw: TitleDraw
}

/// The scene's pictures: `Assets.xcassets/Title`, prompts in
/// `docs/08_prompts/TITLE_SCENE_PROMPTS.md`.
enum TitleArt: String, CaseIterable {
    case world, remembering, irises, dragon, crows, fog, gate, five
    case lids, lidMap = "lid-map"
    case wyvern = "frost-wyvern", colossus = "bone-colossus", kraken = "kraken-spawn"
    case guardian = "obsidian-guardian", lich = "lich-king", wolf = "eclipse-wolf"
    case troll = "glacier-troll", whisper = "the-whispering-dark", plague = "plague-bearer"

    var asset: String { "title-" + rawValue }
}

/// Lays the title scene's layers one over another into one Metal layer.
final class TitleRenderer: @unchecked Sendable {
    private static let columns = 44, rows = 56

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let mesh: MTLBuffer
    private let meshOrder: MTLBuffer
    private let square: MTLBuffer
    private let art: [TitleArt: MTLTexture]

    /// Decodes nineteen pictures: off the main thread.
    private init?(device: MTLDevice, art: [TitleArt: MTLTexture]) {
        guard art.count == TitleArt.allCases.count,
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let pipeline = WorldRenderer.pipeline(device, library, "titleVertex", "titleFragment", blends: true)
        else { return nil }

        var points: [SIMD2<Float>] = []
        for row in 0...Self.rows {
            for column in 0...Self.columns {
                points.append(SIMD2(Float(column) / Float(Self.columns), Float(row) / Float(Self.rows)))
            }
        }
        var order: [UInt16] = []
        for row in 0..<Self.rows {
            for column in 0..<Self.columns {
                let a = UInt16(row * (Self.columns + 1) + column), below = a + UInt16(Self.columns + 1)
                order += [a, a + 1, below, a + 1, below + 1, below]
            }
        }
        let corners: [SIMD2<Float>] = [SIMD2(0, 0), SIMD2(1, 0), SIMD2(0, 1), SIMD2(1, 1)]
        guard let mesh = device.makeBuffer(bytes: points, length: MemoryLayout<SIMD2<Float>>.stride * points.count),
              let meshOrder = device.makeBuffer(bytes: order, length: MemoryLayout<UInt16>.stride * order.count),
              let square = device.makeBuffer(bytes: corners, length: MemoryLayout<SIMD2<Float>>.stride * corners.count)
        else { return nil }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        self.mesh = mesh
        self.meshOrder = meshOrder
        self.square = square
        self.art = art
    }

    static func load() async -> TitleRenderer? {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        // The pictures at once, not in turn: this stands between the launch and the first sight.
        let art = await withTaskGroup(of: (TitleArt, MTLTexture?).self) { group in
            for piece in TitleArt.allCases {
                group.addTask(priority: .userInitiated) { (piece, TitleRenderer.texture(device, piece)) }
            }
            var art: [TitleArt: MTLTexture] = [:]
            for await (piece, texture) in group { art[piece] = texture }
            return art
        }
        return await Task.detached(priority: .userInitiated) { TitleRenderer(device: device, art: art) }.value
    }

    /// The processor writes the pixels, as for the pit (`ArenaPitRenderer`).
    private static func texture(_ device: MTLDevice, _ piece: TitleArt) -> MTLTexture? {
        guard let data = NSDataAsset(name: piece.asset)?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let isGray = piece == .fog
        let width = image.width, height = image.height, row = width * (isGray ? 1 : 4)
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

    func draw(_ layers: [TitleLayer], _ frame: TitleFrame, in layer: CAMetalLayer) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = drawable.texture
        descriptor.colorAttachments[0].loadAction = .clear
        // The ink of the launch screen.
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0.031, green: 0.031, blue: 0.047, alpha: 1)
        descriptor.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: descriptor) else { return }

        var frame = frame
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&frame, length: MemoryLayout<TitleFrame>.stride, index: 1)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<TitleFrame>.stride, index: 1)
        encoder.setFragmentTexture(art[.world], index: 0)
        encoder.setFragmentTexture(art[.lids], index: 1)
        encoder.setFragmentTexture(art[.lidMap], index: 2)
        var onMesh: Bool?
        var shown: TitleArt = .world
        for piece in layers {
            if onMesh != piece.bends {
                onMesh = piece.bends
                encoder.setVertexBuffer(piece.bends ? mesh : square, offset: 0, index: 0)
            }
            if let next = piece.art, next != shown {
                shown = next
                encoder.setFragmentTexture(art[next], index: 0)
            }
            var draw = piece.draw
            encoder.setVertexBytes(&draw, length: MemoryLayout<TitleDraw>.stride, index: 2)
            encoder.setFragmentBytes(&draw, length: MemoryLayout<TitleDraw>.stride, index: 2)
            if piece.bends {
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: Self.columns * Self.rows * 6,
                                              indexType: .uint16, indexBuffer: meshOrder, indexBufferOffset: 0)
            } else {
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            }
        }
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    /// Height of a picture in its widths.
    func aspect(_ piece: TitleArt) -> Double {
        guard let texture = art[piece] else { return 1 }
        return Double(texture.height) / Double(texture.width)
    }
}
