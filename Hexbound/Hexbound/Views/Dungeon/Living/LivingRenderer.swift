import Metal
import QuartzCore
import UIKit
import simd

// MARK: - Renderer

/// Draws a living dungeon with `LivingWorld.metal`. A frame arrives as two lists of
/// numbers from the world scripts (`host.js` writes them, the layout is there): the
/// commands in order, back to front, and the sprites they refer to. Two passes: the
/// scene into a texture, then the whole picture through one glass onto the screen.
///
/// Main thread only, like the scripts.
final class LivingRenderer {
    static var pixelsPerPoint: CGFloat { GraphicsLoad.pixelsPerPoint }

    /// Everything the shaders are told about one frame, straight from the scripts.
    struct Frame {
        let commands: UnsafeBufferPointer<Float>
        let sprites: UnsafeBufferPointer<Float>
    }

    /// What the last second cost, for the three-tap meter of debug builds.
    struct Cost {
        var gpu: Double = 0
        var sharpness: Double = 1
    }

    // The format of host.js, in floats.
    private enum Format {
        static let header = 8, command = 8
        static let relief = 268, boss = 164, glass = 44, part = 8, sprite = 16
        static let mostSprites = 8192
        /// Slices of depth in LivingWorld.metal: reliefs one frame can hold.
        static let slices = 64
        static let bossMesh = 28
    }

    private struct Mesh {
        let indices: MTLBuffer
        let count: Int
        let grid: SIMD2<Float>
    }

    let device: MTLDevice
    let art: LivingArt
    private let queue: MTLCommandQueue
    private let relief: MTLRenderPipelineState
    private let boss: MTLRenderPipelineState
    private let sprite: MTLRenderPipelineState
    private let glass: MTLRenderPipelineState
    /// A relief hides itself behind itself; everything else lies flat on top.
    private let solid: MTLDepthStencilState
    private let flat: MTLDepthStencilState
    private var meshes: [SIMD2<Int32>: Mesh] = [:]
    private var scene: MTLTexture?
    private var depth: MTLTexture?

    // Three frames may be on their way at once, each with its own sprites.
    private static let onTheWay = 3
    private let spriteBuffers: [MTLBuffer]
    private var turn = 0
    private let slots = DispatchSemaphore(value: LivingRenderer.onTheWay)

    /// Softer on a phone that cannot keep up; back to sharp when it can.
    private var sharpness: CGFloat = 1
    private let gpuTimes = LivingGPUTimes()
    private(set) var cost = Cost()

    init?(device: MTLDevice, art: LivingArt) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let relief = Self.pipeline(device, library, "livingReliefVertex", "livingReliefFragment", .scene),
              let boss = Self.pipeline(device, library, "livingBossVertex", "livingBossFragment", .scene),
              let sprite = Self.pipeline(device, library, "livingSpriteVertex", "livingSpriteFragment", .scene),
              let glass = Self.pipeline(device, library, "livingGlassVertex", "livingGlassFragment", .screen),
              let solid = Self.depthState(device, isSolid: true),
              let flat = Self.depthState(device, isSolid: false)
        else { return nil }
        let bytes = Format.mostSprites * Format.sprite * MemoryLayout<Float>.stride
        let buffers = (0..<Self.onTheWay).compactMap { _ in device.makeBuffer(length: bytes, options: .storageModeShared) }
        guard buffers.count == Self.onTheWay else { return nil }
        self.device = device
        self.art = art
        self.queue = queue
        self.relief = relief
        self.boss = boss
        self.sprite = sprite
        self.glass = glass
        self.solid = solid
        self.flat = flat
        spriteBuffers = buffers
    }

    // MARK: Pipelines

    private enum Target { case scene, screen }
    private static let sceneFormat = MTLPixelFormat.bgra8Unorm
    private static let depthFormat = MTLPixelFormat.depth32Float

    private static func pipeline(_ device: MTLDevice, _ library: MTLLibrary,
                                 _ vertex: String, _ fragment: String, _ target: Target) -> MTLRenderPipelineState? {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: vertex)
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        guard let color = descriptor.colorAttachments[0] else { return nil }
        color.pixelFormat = sceneFormat
        if target == .scene {
            descriptor.depthAttachmentPixelFormat = depthFormat
            // Every picture is premultiplied; light is a picture without alpha.
            color.isBlendingEnabled = true
            color.sourceRGBBlendFactor = .one
            color.sourceAlphaBlendFactor = .one
            color.destinationRGBBlendFactor = .oneMinusSourceAlpha
            color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        }
        do {
            return try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            #if DEBUG
            print("[LivingRenderer] \(fragment): \(error)")
            #endif
            return nil
        }
    }

    private static func depthState(_ device: MTLDevice, isSolid: Bool) -> MTLDepthStencilState? {
        let descriptor = MTLDepthStencilDescriptor()
        descriptor.depthCompareFunction = isSolid ? .less : .always
        descriptor.isDepthWriteEnabled = isSolid
        return device.makeDepthStencilState(descriptor: descriptor)
    }

    /// The grid a painting is bent on. Its points come from their number in the shader.
    private func mesh(_ across: Int, _ down: Int) -> Mesh? {
        let key = SIMD2(Int32(across), Int32(down))
        if let mesh = meshes[key] { return mesh }
        guard across > 0, down > 0, across <= 256, down <= 256 else { return nil }
        var indices: [UInt32] = []
        indices.reserveCapacity(across * down * 6)
        for y in 0..<UInt32(down) {
            for x in 0..<UInt32(across) {
                let a = y * UInt32(across + 1) + x
                let b = a + UInt32(across + 1)
                indices.append(contentsOf: [a, b, a + 1, a + 1, b, b + 1])
            }
        }
        guard let buffer = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt32>.stride,
                                             options: .storageModeShared) else { return nil }
        let mesh = Mesh(indices: buffer, count: indices.count, grid: SIMD2(Float(across), Float(down)))
        meshes[key] = mesh
        return mesh
    }

    private func prepareTargets(_ width: Int, _ height: Int) -> Bool {
        if let scene, scene.width == width, scene.height == height { return true }
        let color = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.sceneFormat, width: width, height: height, mipmapped: false)
        color.usage = [.renderTarget, .shaderRead]
        color.storageMode = .private
        let deep = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.depthFormat, width: width, height: height, mipmapped: false)
        deep.usage = .renderTarget
        #if targetEnvironment(simulator)
        deep.storageMode = .private
        #else
        // Never leaves the tile, so it costs no memory at all.
        deep.storageMode = .memoryless
        #endif
        scene = device.makeTexture(descriptor: color)
        depth = device.makeTexture(descriptor: deep)
        return scene != nil && depth != nil
    }

    // MARK: Drawing

    func draw(_ frame: Frame, in layer: CAMetalLayer, view: CGSize) {
        // The phone is still busy with three of them: skip one rather than wait on the main thread.
        guard slots.wait(timeout: .now()) == .success else { return }
        var isSent = false
        defer { if !isSent { slots.signal() } }

        settleSharpness()
        let scale = Self.pixelsPerPoint
        let size = CGSize(width: (view.width * scale).rounded(), height: (view.height * scale).rounded())
        if layer.drawableSize != size { layer.drawableSize = size }
        guard frame.commands.count >= Format.header,
              prepareTargets(Int((size.width * sharpness).rounded()), Int((size.height * sharpness).rounded())),
              let drawable = layer.nextDrawable(),
              let commands = queue.makeCommandBuffer()
        else { return }

        let next = (turn + 1) % Self.onTheWay
        let sprites = spriteBuffers[next]
        let spriteCount = min(frame.sprites.count / Format.sprite, Format.mostSprites)
        if spriteCount > 0, let source = frame.sprites.baseAddress {
            sprites.contents().copyMemory(from: source, byteCount: spriteCount * Format.sprite * MemoryLayout<Float>.stride)
        }
        guard let last = drawScene(frame, sprites: sprites, spriteCount: spriteCount, view: view, commands: commands),
              drawGlass(frame, at: last, onto: drawable.texture, commands: commands)
        else { return }

        commands.addCompletedHandler { [gpuTimes, slots] buffer in
            gpuTimes.add(buffer.gpuEndTime - buffer.gpuStartTime)
            slots.signal()
        }
        isSent = true
        turn = next
        commands.present(drawable)
        commands.commit()
    }

    /// Everything but the last pass. The answer is where the last pass stands in the list.
    private func drawScene(_ frame: Frame, sprites: MTLBuffer, spriteCount: Int, view: CGSize,
                           commands: MTLCommandBuffer) -> Int? {
        let list = frame.commands
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = scene
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: Double(list[1]), green: Double(list[2]), blue: Double(list[3]), alpha: 1)
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        defer { encoder.endEncoding() }
        encoder.setFragmentTexture(art.grain, index: 3)

        var screen = SIMD2(Float(view.width), Float(view.height))
        var at = Format.header
        var reliefs = 0
        while at + Format.command <= list.count {
            switch whole(list[at]) {
            case 1:
                let first = whole(list[at + 3]), count = whole(list[at + 4])
                if let sheet = art.texture(list[at + 1]), count > 0, first >= 0, first + count <= spriteCount {
                    var add = list[at + 2]
                    encoder.setRenderPipelineState(sprite)
                    encoder.setDepthStencilState(flat)
                    // An offset, not a base instance: the simulator has no such draw call.
                    encoder.setVertexBuffer(sprites, offset: first * Format.sprite * MemoryLayout<Float>.stride, index: 0)
                    encoder.setVertexBytes(&screen, length: MemoryLayout<SIMD2<Float>>.stride, index: 1)
                    encoder.setFragmentBytes(&add, length: MemoryLayout<Float>.stride, index: 0)
                    encoder.setFragmentTexture(sheet, index: 0)
                    encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
                }
                at += Format.command
            case 2:
                let parts = whole(list[at + 6]), block = at + Format.command
                let next = block + Format.relief + parts * Format.part
                guard parts >= 0, next <= list.count else { return nil }
                if reliefs < Format.slices, let mesh = mesh(whole(list[at + 4]), whole(list[at + 5])),
                   let picture = art.texture(list[at + 1]), let data = art.texture(list[at + 2]), let mask = art.texture(list[at + 3]) {
                    encoder.setRenderPipelineState(relief)
                    encoder.setDepthStencilState(list[at + 7] == 0 ? solid : flat)
                    encoder.setVertexTexture(data, index: 1)
                    encoder.setFragmentTexture(picture, index: 0)
                    encoder.setFragmentTexture(data, index: 1)
                    encoder.setFragmentTexture(mask, index: 2)
                    draw(mesh, number: reliefs, block: block, size: Format.relief, parts: parts, list: list, encoder: encoder)
                    reliefs += 1
                }
                at = next
            case 3:
                let parts = whole(list[at + 4]), block = at + Format.command
                let next = block + Format.boss + parts * Format.part
                guard parts >= 0, next <= list.count else { return nil }
                if let mesh = mesh(Format.bossMesh, Format.bossMesh),
                   let picture = art.texture(list[at + 1]), let mask = art.texture(list[at + 2]) {
                    encoder.setRenderPipelineState(boss)
                    encoder.setDepthStencilState(flat)
                    encoder.setFragmentTexture(picture, index: 0)
                    encoder.setFragmentTexture(mask, index: 1)
                    encoder.setFragmentTexture(art.texture(list[at + 3]) ?? art.white, index: 2)
                    draw(mesh, number: 0, block: block, size: Format.boss, parts: parts, list: list, encoder: encoder)
                }
                at = next
            case 4:
                return at
            default:
                return nil
            }
        }
        return nil
    }

    private func draw(_ mesh: Mesh, number: Int, block: Int, size: Int, parts: Int,
                      list: UnsafeBufferPointer<Float>, encoder: MTLRenderCommandEncoder) {
        guard let start = list.baseAddress else { return }
        let stride = MemoryLayout<Float>.stride
        encoder.setVertexBytes(start + block, length: size * stride, index: 0)
        encoder.setFragmentBytes(start + block, length: size * stride, index: 0)
        var grid = SIMD4<Float>(mesh.grid.x, mesh.grid.y, Float(number), 0)
        encoder.setVertexBytes(&grid, length: MemoryLayout<SIMD4<Float>>.stride, index: 2)
        for part in 0..<parts {
            let place = start + block + size + part * Format.part
            encoder.setVertexBytes(place, length: Format.part * stride, index: 1)
            encoder.setFragmentBytes(place, length: Format.part * stride, index: 1)
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint32,
                                          indexBuffer: mesh.indices, indexBufferOffset: 0)
        }
    }

    private func drawGlass(_ frame: Frame, at last: Int, onto screen: MTLTexture, commands: MTLCommandBuffer) -> Bool {
        let block = last + Format.command
        guard block + Format.glass <= frame.commands.count, let start = frame.commands.baseAddress else { return false }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = screen
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return false }
        encoder.setRenderPipelineState(glass)
        encoder.setFragmentBytes(start + block, length: Format.glass * MemoryLayout<Float>.stride, index: 0)
        encoder.setFragmentTexture(scene, index: 0)
        encoder.setFragmentTexture(art.grain, index: 3)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        return true
    }

    /// The scripts write numbers; a slip there must not take the app down here.
    private func whole(_ value: Float) -> Int { value.isFinite && abs(value) < 1e7 ? Int(value) : -1 }

    // MARK: Sharpness

    /// Follows what the picture costs the phone, a step a second. The glass pass
    /// scales the scene back up, so words and buttons over it stay sharp.
    private func settleSharpness() {
        guard let average = gpuTimes.takeAverage(of: 40) else { return }
        if average > 0.0125, sharpness > 0.6 {
            sharpness = max(0.6, sharpness * 0.86)
        } else if average < 0.006, sharpness < 1 {
            sharpness = min(1, sharpness * 1.1)
        }
        cost = Cost(gpu: average, sharpness: Double(sharpness))
    }
}

/// Frame times come in on Metal's own thread.
private final class LivingGPUTimes: @unchecked Sendable {
    private let lock = NSLock()
    private var sum = 0.0
    private var count = 0

    func add(_ seconds: Double) {
        lock.lock()
        defer { lock.unlock() }
        guard seconds > 0 else { return }
        sum += seconds
        count += 1
    }

    /// The average of the last `frames`, once there are that many.
    func takeAverage(of frames: Int) -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard count >= frames else { return nil }
        defer { (sum, count) = (0, 0) }
        return sum / Double(count)
    }
}
