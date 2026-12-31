import Metal
import MetalKit
import QuartzCore
import UIKit
import simd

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
        accessibilityHint = tr("Tap gold on the left and right to load the cart evenly", "Жми на золото слева и справа, чтобы грузить вагонетку ровно")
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
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: GraphicsLoad.frameRate, preferred: GraphicsLoad.frameRate)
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
    static var pixelsPerPoint: CGFloat { GraphicsLoad.pixelsPerPoint }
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
              let buffer = quads.withUnsafeBytes({ bytes in
                  bytes.baseAddress.flatMap {
                      device.makeBuffer(bytes: $0, length: bytes.count, options: .storageModeShared)
                  }
              }) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setVertexBuffer(buffer, offset: 0, index: 1)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: quads.count)
    }
}
