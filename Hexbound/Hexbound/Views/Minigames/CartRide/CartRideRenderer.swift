import Metal
import MetalKit
import QuartzCore
import UIKit
import simd

// MARK: - What a frame is made of

/// Mirrors `CartFrame` in CartRide.metal.
struct CartFrameUniforms {
    var viewProjection: simd_float4x4
    var tint: SIMD4<Float>
    var fog: SIMD4<Float>
    var bend: SIMD2<Float>
    var scroll: Float
    var lamp: Float
    var vein: Float
    var pad0: Float = 0
    var pad1: Float = 0
    var pad2: Float = 0
}

/// A picture standing in the tunnel. Mirrors `CartBoard`.
struct CartBoard {
    var origin: SIMD4<Float>
    var axisX: SIMD4<Float>
    var axisY: SIMD4<Float>
    var color: SIMD4<Float>
    var source: SIMD4<Float>

    /// - Parameters:
    ///   - turn: radians, counter-clockwise.
    ///   - hot: how much of its own light it has, 0…1.
    ///   - cut: nothing is drawn above this share of its height.
    init(_ sprite: CartSprite, at place: SIMD3<Float>, width: Float, height: Float, turn: Float = 0,
         hot: Float = 0, alpha: Float = 1, cut: Float = 2, color: SIMD3<Float> = SIMD3(1, 1, 1)) {
        let s = sin(turn), c = cos(turn)
        origin = SIMD4(place, cut)
        axisX = SIMD4(c * width, s * width, 0, hot)
        axisY = SIMD4(-s * height, c * height, 0, alpha)
        self.color = SIMD4(color, 1)
        source = sprite.source
    }
}

/// A particle on the screen. Mirrors `CartSpark`.
struct CartSpark {
    var center: SIMD2<Float>
    var reach: SIMD2<Float>
    var color: SIMD4<Float>
    var source: SIMD4<Float>
    var angle: Float
    var kind: Float
    var view: SIMD2<Float>

    static let dot: Float = 0, picture: Float = 1, solid: Float = 2
}

struct CartFrameState {
    var uniforms: CartFrameUniforms
    var boards: [CartBoard]
    var sparks: [CartSpark]
}

// MARK: - Canvas

/// The ride's layer and its clock. Touches go down here, not through a SwiftUI
/// gesture: a tap counts the moment the finger lands, and two thumbs may work
/// at once.
final class CartCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    var onFrame: ((_ step: Double, _ view: CGSize) -> CartFrameState?)?
    var onTouch: ((CGPoint) -> Void)?
    var renderer: CartRideRenderer? {
        didSet { metalLayer.device = renderer?.device }
    }
    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = UIColor(DarkFantasyTheme.bgAbyss)
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = true
        metalLayer.contentsScale = CartRideRenderer.pixelsPerPoint
        isAccessibilityElement = true
        accessibilityLabel = "Mine cart ride"
        accessibilityHint = "Tap gold on the left and right to load the cart evenly"
        accessibilityTraits = .allowsDirectInteraction
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        lastTick = nil
        guard window != nil else { return }
        // The run loop holds the link and the link holds its target: leaving
        // the window is what breaks the ring.
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        let step = min(0.05, max(0, link.timestamp - (lastTick ?? link.timestamp)))
        lastTick = link.timestamp
        guard bounds.width > 0, let state = onFrame?(step, bounds.size), let renderer else { return }
        let scale = CartRideRenderer.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        renderer.draw(state, in: metalLayer)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { onTouch?(touch.location(in: self)) }
    }
}

// MARK: - Renderer

/// Rock, rails, the pictures in the tunnel, the sparks. See CartRide.metal.
final class CartRideRenderer: @unchecked Sendable {
    static let pixelsPerPoint: CGFloat = 2
    /// Rings of rock and segments in a ring; the shader knows them too.
    private static let rings = 66
    private static let segments = 30

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let wall: MTLRenderPipelineState
    private let track: MTLRenderPipelineState
    private let boards: MTLRenderPipelineState
    private let sparks: MTLRenderPipelineState
    private let writesDepth: MTLDepthStencilState
    private let readsDepth: MTLDepthStencilState
    private let ignoresDepth: MTLDepthStencilState
    private let rock: MTLTexture
    private let rails: MTLTexture
    private let atlas: MTLTexture
    private let mask: MTLTexture
    private let wallIndices: MTLBuffer
    private let wallIndexCount: Int
    private var depth: MTLTexture?

    /// Unpacks the paintings: call it off the main thread.
    static func load() async -> CartRideRenderer? {
        await Task.detached(priority: .userInitiated) {
            MTLCreateSystemDefaultDevice().flatMap(CartRideRenderer.init(device:))
        }.value
    }

    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let wall = Self.pipeline(device, library, "cartWallVertex", "cartWallFragment", blends: false),
              let track = Self.pipeline(device, library, "cartTrackVertex", "cartTrackFragment", blends: false),
              let boards = Self.pipeline(device, library, "cartBoardVertex", "cartBoardFragment", blends: true),
              let sparks = Self.pipeline(device, library, "cartSparkVertex", "cartSparkFragment", blends: true),
              let writesDepth = Self.depthState(device, .less, writes: true),
              let readsDepth = Self.depthState(device, .lessEqual, writes: false),
              let ignoresDepth = Self.depthState(device, .always, writes: false),
              let rock = WorldRenderer.texture(device, "cart-wall", mipmapped: true),
              let rails = WorldRenderer.texture(device, "cart-track", mipmapped: true),
              let atlas = WorldRenderer.texture(device, "cart-atlas", mipmapped: true),
              let mask = WorldRenderer.texture(device, "cart-atlas-mask", mipmapped: true)
        else { return nil }

        var indices: [UInt16] = []
        indices.reserveCapacity(Self.rings * Self.segments * 6)
        let row = Self.segments + 1
        for ring in 0..<Self.rings {
            for segment in 0..<Self.segments {
                let near = ring * row + segment
                let far = near + row
                for index in [near, far, near + 1, far, far + 1, near + 1] {
                    indices.append(UInt16(index))
                }
            }
        }
        guard let wallIndices = device.makeBuffer(
            bytes: indices, length: MemoryLayout<UInt16>.stride * indices.count, options: .storageModeShared
        ) else { return nil }

        self.device = device
        self.queue = queue
        self.wall = wall
        self.track = track
        self.boards = boards
        self.sparks = sparks
        self.writesDepth = writesDepth
        self.readsDepth = readsDepth
        self.ignoresDepth = ignoresDepth
        self.rock = rock
        self.rails = rails
        self.atlas = atlas
        self.mask = mask
        self.wallIndices = wallIndices
        wallIndexCount = indices.count
    }

    private static func pipeline(_ device: MTLDevice, _ library: MTLLibrary, _ vertex: String, _ fragment: String,
                                 blends: Bool) -> MTLRenderPipelineState? {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: vertex)
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        descriptor.depthAttachmentPixelFormat = .depth32Float
        guard let attachment = descriptor.colorAttachments[0] else { return nil }
        attachment.pixelFormat = .bgra8Unorm
        if blends {
            attachment.isBlendingEnabled = true
            attachment.sourceRGBBlendFactor = .one
            attachment.sourceAlphaBlendFactor = .one
            attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
            attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        }
        return try? device.makeRenderPipelineState(descriptor: descriptor)
    }

    private static func depthState(_ device: MTLDevice, _ compare: MTLCompareFunction, writes: Bool) -> MTLDepthStencilState? {
        let descriptor = MTLDepthStencilDescriptor()
        descriptor.depthCompareFunction = compare
        descriptor.isDepthWriteEnabled = writes
        return device.makeDepthStencilState(descriptor: descriptor)
    }

    private func depthTexture(like target: MTLTexture) -> MTLTexture? {
        if let depth, depth.width == target.width, depth.height == target.height { return depth }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .depth32Float, width: target.width, height: target.height, mipmapped: false
        )
        descriptor.usage = .renderTarget
        descriptor.storageMode = .private
        depth = device.makeTexture(descriptor: descriptor)
        return depth
    }

    /// Main thread only.
    func draw(_ state: CartFrameState, in layer: CAMetalLayer) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = depthTexture(like: drawable.texture)
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        var uniforms = state.uniforms
        let uniformLength = MemoryLayout<CartFrameUniforms>.stride
        encoder.setVertexBytes(&uniforms, length: uniformLength, index: 0)
        encoder.setFragmentBytes(&uniforms, length: uniformLength, index: 0)
        encoder.setCullMode(.none)

        encoder.setDepthStencilState(writesDepth)
        encoder.setRenderPipelineState(wall)
        encoder.setFragmentTexture(rock, index: 0)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: wallIndexCount, indexType: .uint16,
                                      indexBuffer: wallIndices, indexBufferOffset: 0)
        encoder.setRenderPipelineState(track)
        encoder.setFragmentTexture(rails, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: (Self.rings + 1) * 2)

        encoder.setFragmentTexture(atlas, index: 0)
        encoder.setFragmentTexture(mask, index: 1)
        drawQuads(state.boards, pipeline: boards, depth: readsDepth, encoder: encoder)
        drawQuads(state.sparks, pipeline: sparks, depth: ignoresDepth, encoder: encoder)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }

    private func drawQuads<Quad>(_ quads: [Quad], pipeline: MTLRenderPipelineState, depth: MTLDepthStencilState,
                                 encoder: MTLRenderCommandEncoder) {
        guard !quads.isEmpty,
              let buffer = device.makeBuffer(bytes: quads, length: MemoryLayout<Quad>.stride * quads.count,
                                             options: .storageModeShared) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setVertexBuffer(buffer, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: quads.count)
    }
}

// MARK: - Camera

/// Where the player looks from, and where a point of the tunnel lands on the
/// screen (the taps need it).
struct CartCamera {
    let viewProjection: simd_float4x4
    let bend: SIMD2<Float>
    let view: SIMD2<Float>
    private let pointsPerUnit: Float

    init(eye: SIMD3<Float>, target: SIMD3<Float>, roll: Float, bend: SIMD2<Float>, view: CGSize) {
        self.bend = bend
        self.view = SIMD2(Float(view.width), Float(view.height))
        let aspect = self.view.x / self.view.y
        let halfAngle: Float = (aspect < 0.62 ? 70 : 58) * .pi / 360
        let zoom = 1 / tan(halfAngle)
        pointsPerUnit = self.view.y / 2 * zoom

        let back = simd_normalize(eye - target)
        let right = simd_normalize(simd_cross(SIMD3(0, 1, 0), back))
        let up = simd_cross(back, right)
        let c = cos(roll), s = sin(roll)
        let x = right * c + up * s
        let y = up * c - right * s
        let looking = simd_float4x4(columns: (
            SIMD4(x.x, y.x, back.x, 0),
            SIMD4(x.y, y.y, back.y, 0),
            SIMD4(x.z, y.z, back.z, 0),
            SIMD4(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(back, eye), 1)
        ))
        let near: Float = 0.1, far: Float = 90
        let depth = far / (near - far)
        let projection = simd_float4x4(columns: (
            SIMD4(zoom / aspect, 0, 0, 0),
            SIMD4(0, zoom, 0, 0),
            SIMD4(0, 0, depth, -1),
            SIMD4(0, 0, near * depth, 0)
        ))
        viewProjection = projection * looking
    }

    struct Spot {
        let point: SIMD2<Float>
        let distance: Float
        /// Screen points in one unit at that distance.
        let scale: Float
    }

    func spot(of place: SIMD3<Float>) -> Spot {
        let d = max(0, -place.z)
        let bent = SIMD4(place.x + bend.x * d * d, place.y + bend.y * d * d, place.z, 1)
        let clip = viewProjection * bent
        let w = max(0.05, clip.w)
        let point = SIMD2((clip.x / w + 1) / 2 * view.x, (1 - clip.y / w) / 2 * view.y)
        return Spot(point: point, distance: w, scale: pointsPerUnit / w)
    }
}
