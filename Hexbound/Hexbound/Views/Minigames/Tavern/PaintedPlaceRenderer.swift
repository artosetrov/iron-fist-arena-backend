import Metal
import UIKit
import simd

// MARK: - The canvas

/// What one frame needs. `PaintedStageController` answers.
struct PlaceFrameState {
    var camera: WorldCamera
    var time: Double
    var lights: [PlaceLight]
    var sprites: [PlaceSprite]
}

/// Draws the place into its own layer inside `layoutSubviews`: in the same transaction that
/// moves the scroll view, so the names stay over their heads.
final class PaintedCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    var frameState: (() -> PlaceFrameState)?
    var renderer: PaintedPlaceRenderer? {
        didSet {
            // Without a renderer the layer keeps its device and its last frame.
            if let renderer { metalLayer.device = renderer.device }
            setNeedsLayout()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = UIColor(DarkFantasyTheme.bgAbyss)
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.presentsWithTransaction = true
        metalLayer.isOpaque = true
        metalLayer.contentsScale = WorldRenderer.pixelsPerPoint
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let renderer, bounds.width > 0, window != nil, let state = frameState?() else { return }
        let scale = WorldRenderer.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        renderer.draw(state, in: metalLayer, view: bounds.size)
    }
}

// MARK: - The renderer

/// Two passes over one picture: the painting in its light, then what moves in it.
/// See PaintedPlace.metal.
final class PaintedPlaceRenderer: @unchecked Sendable {
    // Mirrors the struct in PaintedPlace.metal.
    private struct Frame {
        var camera: SIMD4<Float>
        var scale: SIMD4<Float>
        var size: SIMD4<Float>
        var dark: SIMD4<Float>
        var counts: SIMD4<Float>
    }

    let device: MTLDevice
    private let place: PaintedPlace
    private let queue: MTLCommandQueue
    private let ground: MTLRenderPipelineState
    private let moving: MTLRenderPipelineState
    /// painting, pieces, grain
    private let pictures: [MTLTexture]

    /// Unpacks the painting: a tenth of a second. Not on the main thread.
    static func make(_ place: PaintedPlace) async -> PaintedPlaceRenderer? {
        await Task.detached(priority: .userInitiated) {
            MTLCreateSystemDefaultDevice().flatMap { PaintedPlaceRenderer(device: $0, place: place) }
        }.value
    }

    private init?(device: MTLDevice, place: PaintedPlace) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let ground = WorldRenderer.pipeline(device, library, "placeScreenVertex", "placeGroundFragment", blends: false),
              let moving = WorldRenderer.pipeline(device, library, "placeSpriteVertex", "placeSpriteFragment", blends: true),
              let painting = WorldRenderer.texture(device, place.painting, mipmapped: true),
              let grain = WorldRenderer.grainTexture(device)
        else { return nil }
        var pieces = grain
        if let sheet = place.sheet {
            guard let texture = WorldRenderer.texture(device, sheet.asset, mipmapped: false) else { return nil }
            pieces = texture
        }
        self.device = device
        self.place = place
        self.queue = queue
        self.ground = ground
        self.moving = moving
        pictures = [painting, pieces, grain]
    }

    func draw(_ state: PlaceFrameState, in layer: CAMetalLayer, view: CGSize) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        // The hour is plenty; a day of uptime would run a Float out of digits.
        let clock = state.time.truncatingRemainder(dividingBy: 3600)
        let sheet = place.sheet?.size ?? SIMD2(1, 1)
        var frame = Frame(
            camera: SIMD4(Float(state.camera.center.x), Float(state.camera.center.y), Float(view.width), Float(view.height)),
            scale: SIMD4(Float(state.camera.zoom), Float(WorldRenderer.pixelsPerPoint), Float(clock), 0),
            size: SIMD4(Float(place.size.width), Float(place.size.height), sheet.x, sheet.y),
            dark: SIMD4(place.dark, 0),
            counts: SIMD4(Float(place.lights.count), Float(state.lights.count - place.lights.count), Float(place.flames.count), 0)
        )
        let flames = place.flames.isEmpty ? [SIMD4<Float>.zero] : place.flames
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        encoder.setFragmentBytes(state.lights, length: MemoryLayout<PlaceLight>.stride * state.lights.count, index: 1)
        encoder.setFragmentBytes(flames, length: MemoryLayout<SIMD4<Float>>.stride * flames.count, index: 2)
        for (index, picture) in pictures.enumerated() { encoder.setFragmentTexture(picture, index: index) }
        encoder.setRenderPipelineState(ground)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if !state.sprites.isEmpty,
           let buffer = device.makeBuffer(bytes: state.sprites, length: MemoryLayout<PlaceSprite>.stride * state.sprites.count,
                                          options: .storageModeShared) {
            encoder.setRenderPipelineState(moving)
            encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            encoder.setVertexBuffer(buffer, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: state.sprites.count)
        }
        encoder.endEncoding()

        // With the layer's transaction, together with the scroll view.
        commands.commit()
        commands.waitUntilScheduled()
        drawable.present()
    }
}
