import CoreGraphics
import Metal
import QuartzCore
import simd

// MARK: - Scene

/// What the map of the world looks like right now. A plain value: the stage moves
/// it, the renderer draws it.
struct AtlasScene {
    var size: CGSize = .zero
    var camera = AtlasCamera(center: .zero, zoom: 1)
    var tilt = CGPoint.zero
    var time: Double = 0
    /// The hand squeezes the hide and the mouth opens.
    var grip: Double = 0
    var quake: Double = 0
    /// What is left of a stroke of lightning.
    var flash: Double = 0

    // MARK: Everything small

    private struct Mote {
        enum Kind { case snow, ember, shard, crow, smoke, rain, fly, drip }
        let kind: Kind
        /// Which of the kind's places it belongs to.
        var home = 0
        /// 0…1 of its life.
        var age: Double
        var speed: Double
        var seed: Double
        var x: Double = 0
        var size: Double = 1
    }

    private var motes: [Mote] = AtlasScene.born()

    private static func born() -> [Mote] {
        func roll(_ range: ClosedRange<Double>) -> Double { Double.random(in: range) }
        var all: [Mote] = []
        for _ in 0..<46 {
            all.append(Mote(kind: .snow, age: roll(0...1), speed: roll(0.025...0.07), seed: roll(0...9),
                            x: roll(215...415), size: roll(0.5...1.3)))
        }
        for _ in 0..<16 { all.append(Mote(kind: .ember, age: roll(0...1), speed: roll(0.2...0.45), seed: roll(0...9))) }
        for _ in 0..<9 {
            all.append(Mote(kind: .shard, age: roll(0...1), speed: roll(0.09...0.19), seed: roll(0...9),
                            x: roll(45...180), size: roll(1...2.7)))
        }
        for index in 0..<12 {
            all.append(Mote(kind: .smoke, home: index % chimneys.count, age: roll(0...1), speed: roll(0.1...0.16), seed: roll(0...9)))
        }
        for _ in 0..<34 {
            all.append(Mote(kind: .rain, age: roll(0...1), speed: roll(620...880), seed: 0, x: roll(0...1.4), size: roll(13...29)))
        }
        for index in 0..<18 {
            all.append(Mote(kind: .fly, home: index % pits.count, age: 0, speed: roll(1.6...3.6), seed: roll(0...90), size: roll(7...20)))
        }
        for index in 0..<8 {
            all.append(Mote(kind: .drip, home: index % rags.count, age: roll(0...1), speed: roll(0.31...0.5), seed: 0))
        }
        for _ in 0..<9 {
            all.append(Mote(kind: .crow, age: 0, speed: roll(0.22...0.4), seed: roll(0...6.3), x: roll(34...80), size: roll(0...12)))
        }
        return all
    }

    private static let chimneys: [(Double, Double)] = [(182.0, 298.0), (262, 320), (205, 345), (148, 494)]
    /// Open graves and the mouth.
    private static let pits: [(Double, Double)] = [(186.0, 547.0), (163, 576), (226, 672)]
    /// Torn ends of the hide.
    private static let rags: [(Double, Double)] = [(50.5, 685.0), (72.5, 692), (378, 684), (396, 688)]

    /// `drawsWeather` is the player's: without it nothing falls from the sky.
    mutating func step(_ seconds: Double) {
        time += seconds
        flash = max(0, flash - seconds * 1.6)
        for index in motes.indices {
            switch motes[index].kind {
            case .crow, .fly: continue
            case .rain: motes[index].age += seconds * motes[index].speed / max(1, Double(size.height) + 40)
            default: motes[index].age += seconds * motes[index].speed
            }
            guard motes[index].age > 1 else { continue }
            motes[index].age = 0
            switch motes[index].kind {
            case .ember: motes[index].seed = .random(in: 0...9)
            case .shard: motes[index].x = .random(in: 45...180)
            case .rain: motes[index].x = .random(in: 0...1.4)
            default: break
            }
        }
    }

    private func onScreen(_ x: Double, _ y: Double) -> SIMD2<Float> {
        SIMD2(Float((x - Double(camera.center.x)) * Double(camera.zoom) + Double(size.width) / 2),
              Float((y - Double(camera.center.y)) * Double(camera.zoom) + Double(size.height) / 2))
    }

    func sprites(withWeather: Bool) -> [AtlasSprite] {
        let zoom = Float(camera.zoom)
        return motes.compactMap { mote -> AtlasSprite? in
            let age = mote.age
            switch mote.kind {
            case .snow:
                // Over the Spine only, thinner at both ends of the fall.
                let y = 110 + age * 205
                let x = mote.x + sin(time + mote.seed) * 4
                let edge = min(1, (y - 110) / 40, (315 - y) / 40) * min(1, max(0, (x - (y - 110) * 0.4 - 205) / 30))
                return AtlasSprite(at: onScreen(x, y), reach: Float(mote.size) * zoom,
                                   color: SIMD4(0.88, 0.91, 0.94, Float(max(0, edge) * 0.6)), kind: 0)
            case .ember:
                let x = 144 + sin(mote.seed * 7) * 5 + age * 14 + sin(time * 2 + mote.seed) * 3
                return AtlasSprite(at: onScreen(x, 497 - age * 46), reach: Float(1.2 - age * 0.5) * zoom,
                                   color: SIMD4(1, Float(0.59 + age * 0.23), 0.27, Float(1 - age)), kind: 0)
            case .shard:
                return AtlasSprite(at: onScreen(mote.x, 250 + age * age * 110), reach: Float(mote.size * 1.25) * zoom,
                                   color: SIMD4(0.4, 0.42, 0.44, Float(sin(age * .pi) * 0.9)), kind: 5,
                                   angle: Float(time * 1.5 + mote.seed))
            case .smoke:
                let home = Self.chimneys[mote.home]
                let x = home.0 + age * 13 + sin(mote.seed + age * 5) * 2
                return AtlasSprite(at: onScreen(x, home.1 - age * 34), reach: Float(1.6 + age * 6.5) * zoom,
                                   color: SIMD4(0.27, 0.27, 0.28, Float(sin(min(1, age * 1.3) * .pi) * 0.5)), kind: 1)
            case .crow:
                let turn = time * mote.speed + mote.seed
                return AtlasSprite(at: onScreen(226 + cos(turn) * mote.x, 300 + sin(turn) * mote.x * 0.5 - mote.size),
                                   reach: 4.4 * zoom, color: SIMD4(0.03, 0.03, 0.04, 1), kind: 3,
                                   flap: Float(sin(time * 7 + mote.seed * 5) * 0.6))
            case .rain:
                guard withWeather else { return nil }
                let y = age * (Double(size.height) + 40) - 20
                let x = mote.x * Double(size.width) - y * 0.22
                return AtlasSprite(at: SIMD2(Float(x), Float(y)), reach: 0.6, tall: Float(mote.size / 2),
                                   color: SIMD4(0.65, 0.75, 0.78, 0.17), kind: 2, angle: 0.217)
            case .fly:
                let home = Self.pits[mote.home], beat = time * mote.speed + mote.seed
                let x = home.0 + sin(beat * 1.7) * mote.size + sin(beat * 4.1) * 3
                let y = home.1 - 4 + cos(beat * 1.3) * mote.size * 0.45 + sin(beat * 5.3) * 2
                return AtlasSprite(at: onScreen(x, y), reach: 0.8 * zoom, color: SIMD4(0.03, 0.03, 0.03, 0.9), kind: 0)
            case .drip:
                // Gathers for a third of its life, then falls.
                let home = Self.rags[mote.home], fall = max(0, age * 1.6 - 0.5)
                let side = Float(min(1, age * 3.2) * 1.6) * zoom
                return AtlasSprite(at: onScreen(home.0, home.1 + fall * fall * 62), reach: side, tall: side * 1.7,
                                   color: SIMD4(0.48, 0.08, 0.09, Float(min(1, max(0, (1.1 - fall) * 4)))), kind: 4)
            }
        }
    }
}

/// Mirrors the struct in WorldAtlas.metal.
struct AtlasSprite {
    var position: SIMD2<Float>
    var reach: SIMD2<Float>
    var color: SIMD4<Float>
    var kind: Float
    var angle: Float
    var flap: Float
    var spare: Float = 0

    init(at position: SIMD2<Float>, reach: Float, tall: Float? = nil, color: SIMD4<Float>, kind: Float,
         angle: Float = 0, flap: Float = 0) {
        self.position = position
        self.reach = SIMD2(reach, tall ?? reach)
        self.color = color
        self.kind = kind
        self.angle = angle
        self.flap = flap
    }
}

// MARK: - Renderer

/// Draws the map of the world: the painting, then everything small in one call.
final class AtlasRenderer: @unchecked Sendable {
    // Mirrors the struct in WorldAtlas.metal.
    private struct Frame {
        var view: SIMD2<Float>
        var camera: SIMD2<Float>
        var tilt: SIMD2<Float>
        var zoom: Float
        var time: Float
        var pixels: Float
        var grip: Float
        var quake: Float
        var flash: Float
    }

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let painting: MTLRenderPipelineState
    private let small: MTLRenderPipelineState
    /// map, ground, water, glow
    private let textures: [MTLTexture]

    /// Decodes four pictures: off the main thread.
    private init?(device: MTLDevice) {
        let names = ["atlas-map", "atlas-ground", "atlas-water", "atlas-glow"]
        let textures = names.compactMap { WorldRenderer.texture(device, $0, mipmapped: $0 == "atlas-map") }
        guard textures.count == names.count,
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let painting = WorldRenderer.pipeline(device, library, "atlasScreenVertex", "atlasFragment", blends: false),
              let small = WorldRenderer.pipeline(device, library, "atlasSpriteVertex", "atlasSpriteFragment", blends: true)
        else { return nil }
        self.device = device
        self.queue = queue
        self.painting = painting
        self.small = small
        self.textures = textures
    }

    static func load() async -> AtlasRenderer? {
        await Task.detached(priority: .userInitiated) {
            MTLCreateSystemDefaultDevice().flatMap(AtlasRenderer.init(device:))
        }.value
    }

    func draw(_ scene: AtlasScene, in layer: CAMetalLayer) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        var frame = Frame(
            view: SIMD2(Float(scene.size.width), Float(scene.size.height)),
            camera: SIMD2(Float(scene.camera.center.x), Float(scene.camera.center.y)),
            tilt: SIMD2(Float(scene.tilt.x), Float(scene.tilt.y)),
            zoom: Float(scene.camera.zoom),
            // The hour is plenty: a day of it would run a Float out of digits.
            time: Float(scene.time.truncatingRemainder(dividingBy: 3600)),
            pixels: Float(CGFloat(drawable.texture.width) / max(1, scene.size.width)),
            grip: Float(scene.grip),
            quake: Float(scene.quake),
            flash: Float(scene.flash * scene.flash)
        )
        encoder.setRenderPipelineState(painting)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        for (index, texture) in textures.enumerated() { encoder.setFragmentTexture(texture, index: index) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        let sprites = scene.sprites(withWeather: GraphicsLoad.drawsWeather)
        if !sprites.isEmpty,
           let buffer = device.makeBuffer(bytes: sprites, length: MemoryLayout<AtlasSprite>.stride * sprites.count,
                                          options: .storageModeShared) {
            encoder.setRenderPipelineState(small)
            encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            encoder.setVertexBuffer(buffer, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: sprites.count)
        }
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }
}
