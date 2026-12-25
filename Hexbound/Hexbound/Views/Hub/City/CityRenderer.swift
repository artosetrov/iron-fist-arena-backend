import Metal
import MetalKit
import UIKit
import simd

// MARK: - The city's canvas

/// What one frame of the city needs. `CityStageController` answers.
struct CityFrameState {
    var camera: WorldCamera
    var time: Double
    var step: Double
    var sky: CitySky
    var veils: [SIMD4<Float>]
}

/// Draws the city into its own layer inside `layoutSubviews`: in the same
/// transaction that moves the scroll view, so the signs stay on their hooks.
final class CityCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    var frameState: (() -> CityFrameState)?
    /// Arrives a moment after the screen, unless `CityArt.prewarm` was called.
    var renderer: CityRenderer? {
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
        backgroundColor = UIColor(DarkFantasyTheme.bgPrimary)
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

// MARK: - Loading

/// The city's painting is the first thing the hub shows, and unpacking it takes
/// a while: done once, off the main thread, while a ceremony or the splash plays.
@MainActor
enum CityArt {
    private static var loading: Task<CityRenderer?, Never>?

    /// Call it on every way into the hub.
    static func prewarm() { _ = task() }

    /// Forgets the painting (76 MB once the canvas lets go of it too); the next
    /// `prewarm` or `renderer` unpacks it again. See `ArtMemory`.
    static func rest() { loading = nil }

    /// A load that failed is not kept, or the city would stay dark until the
    /// next launch: tried once more now, and again on the next way in.
    static func renderer() async -> CityRenderer? {
        for _ in 0..<2 {
            let current = task()
            if let renderer = await current.value { return renderer }
            if loading == current { loading = nil }
        }
        return nil
    }

    private static func task() -> Task<CityRenderer?, Never> {
        if let loading { return loading }
        let task = Task.detached(priority: .userInitiated) { () -> CityRenderer? in
            MTLCreateSystemDefaultDevice().flatMap(CityRenderer.init(device:))
        }
        loading = task
        return task
    }
}

// MARK: - Renderer

/// Four passes over one picture: the sky, what floats in it, the painted city,
/// what lives in it. See City.metal.
final class CityRenderer: @unchecked Sendable {
    // Mirrors the struct in City.metal.
    private struct Frame {
        var camera: SIMD2<Float>
        var view: SIMD2<Float>
        var zoom: Float
        var time: Float
        var pixels: Float
        var veilCount: Float
        var skyTop: SIMD4<Float>
        var skyLow: SIMD4<Float>
        var tint: SIMD4<Float>
        var fog: SIMD4<Float>
        var glow: SIMD4<Float>
        var air: SIMD4<Float>
        var moon: SIMD4<Float>
    }

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let sky: MTLRenderPipelineState
    private let ground: MTLRenderPipelineState
    private let sprites: MTLRenderPipelineState
    /// map, mask, relief, grain
    private let paint: [MTLTexture]
    /// atlas, horizon
    private let pictures: [MTLTexture]
    /// Main thread only, like `draw`.
    var life = CityLife()

    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let sky = WorldRenderer.pipeline(device, library, "cityScreenVertex", "citySkyFragment", blends: false),
              let ground = WorldRenderer.pipeline(device, library, "cityScreenVertex", "cityGroundFragment", blends: true),
              let sprites = WorldRenderer.pipeline(device, library, "citySpriteVertex", "citySpriteFragment", blends: true),
              let map = WorldRenderer.texture(device, "city-map", mipmapped: true),
              let mask = WorldRenderer.texture(device, "city-mask", mipmapped: false),
              let relief = WorldRenderer.texture(device, "city-relief", mipmapped: false),
              let grain = WorldRenderer.grainTexture(device),
              let atlas = WorldRenderer.texture(device, "city-atlas", mipmapped: true),
              let horizon = WorldRenderer.texture(device, "city-horizon", mipmapped: false)
        else { return nil }
        self.device = device
        self.queue = queue
        self.sky = sky
        self.ground = ground
        self.sprites = sprites
        paint = [map, mask, relief, grain]
        pictures = [atlas, horizon]
    }

    func draw(_ state: CityFrameState, in layer: CAMetalLayer, view: CGSize) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        // The hour is plenty; a day of uptime would run a Float out of digits.
        let clock = state.time.truncatingRemainder(dividingBy: 3600)
        let lens = CityLens(view: view, camera: state.camera)
        let sky = state.sky
        let behind = life.back(lens, time: clock, sky: sky)
        let over = life.front(lens, time: clock, step: state.step, sky: sky)

        var frame = Frame(
            camera: SIMD2(Float(lens.center.x), Float(lens.center.y)),
            view: SIMD2(Float(view.width), Float(view.height)),
            zoom: Float(lens.zoom), time: Float(clock),
            pixels: Float(WorldRenderer.pixelsPerPoint), veilCount: Float(state.veils.count),
            skyTop: SIMD4(sky.top, Float(life.flash * 0.8)),
            skyLow: SIMD4(sky.low, max(0, (1 - sky.rain) * (1 - sky.ash))),
            tint: SIMD4(sky.tint, sky.wind),
            fog: SIMD4(sky.fogColor, sky.fog),
            glow: SIMD4(sky.glow, 1),
            air: SIMD4(sky.rain, sky.ash, sky.hex, 0),
            moon: SIMD4(Float(lens.moon.x), Float(lens.moon.y), Float(lens.scale), Float(lens.pan * 30))
        )

        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        encoder.setFragmentTexture(paint[3], index: 3)
        encoder.setRenderPipelineState(self.sky)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        draw(behind, with: encoder, frame: &frame)

        encoder.setRenderPipelineState(ground)
        let veils = state.veils.isEmpty ? [SIMD4<Float>.zero] : state.veils
        encoder.setFragmentBytes(veils, length: MemoryLayout<SIMD4<Float>>.stride * veils.count, index: 1)
        for (index, texture) in paint.enumerated() { encoder.setFragmentTexture(texture, index: index) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        draw(over, with: encoder, frame: &frame)
        encoder.endEncoding()

        // With the layer's transaction, together with the scroll view.
        commands.commit()
        commands.waitUntilScheduled()
        drawable.present()
    }

    private func draw(_ list: [CitySprite], with encoder: MTLRenderCommandEncoder, frame: inout Frame) {
        guard !list.isEmpty,
              let buffer = device.makeBuffer(bytes: list, length: MemoryLayout<CitySprite>.stride * list.count,
                                             options: .storageModeShared)
        else { return }
        encoder.setRenderPipelineState(sprites)
        encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        encoder.setVertexBuffer(buffer, offset: 0, index: 1)
        for (index, texture) in pictures.enumerated() { encoder.setFragmentTexture(texture, index: index) }
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: list.count)
    }
}
