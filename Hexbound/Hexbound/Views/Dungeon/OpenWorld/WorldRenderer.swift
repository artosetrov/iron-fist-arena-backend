import Accelerate
import ImageIO
import Metal
import MetalKit
import UIKit
import simd

// MARK: - The painted ground

/// What the camera looks at. Points are world units (`WorldMap.size`).
struct WorldCamera: Equatable {
    var center: CGPoint
    /// Screen points per world unit.
    var zoom: CGFloat
}

/// Draws the world with `OpenWorld.metal` into its own layer. It draws in
/// `layoutSubviews`, inside the same transaction that moves the scroll view, so
/// the painting and the pins over it never slide apart.
final class WorldCanvas: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

    /// Asked right before each frame.
    var frameState: (() -> (camera: WorldCamera, time: Double, veils: [SIMD4<Float>], sky: CitySky))?
    /// Whoever walks the land, as this camera sees him (`WorldFolk`), and the lamps that are out.
    var folk: ((_ camera: WorldCamera, _ view: CGSize, _ veils: [SIMD4<Float>]) -> (sprites: [FolkSprite], darkFires: Set<Int>))?
    /// Lightning has just struck somewhere on the screen. `isOmen`: it showed him (`Omen`).
    var onStrike: ((_ isOmen: Bool) -> Void)?

    private var renderer: WorldRenderer?
    private let device: MTLDevice?

    /// Gives the painting back (94 MB) while another screen covers the map. The
    /// layer keeps showing its last frame.
    func rest() { renderer = nil }

    /// Unpacks the painting again, as `init` does when the map opens.
    func wake() {
        guard renderer == nil else { return }
        renderer = device.flatMap(WorldRenderer.init(device:))
        setNeedsLayout()
    }

    override init(frame: CGRect) {
        let device = MTLCreateSystemDefaultDevice()
        self.device = device
        renderer = device.flatMap(WorldRenderer.init(device:))
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = UIColor(DarkFantasyTheme.worldDark)
        metalLayer.device = device
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.presentsWithTransaction = true
        metalLayer.isOpaque = true
        // The painting holds about 2.2 px per point; 3x would only cost battery.
        metalLayer.contentsScale = WorldRenderer.pixelsPerPoint
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let renderer, let state = frameState?(), bounds.width > 0, window != nil else { return }
        let scale = WorldRenderer.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        renderer.draw(in: metalLayer, view: bounds.size, camera: state.camera, time: state.time, veils: state.veils,
                      sky: state.sky, folk: folk?(state.camera, bounds.size, state.veils))
        if renderer.hasStruck { onStrike?(renderer.isOmen) }
    }
}

final class WorldRenderer {
    static var pixelsPerPoint: CGFloat { GraphicsLoad.pixelsPerPoint }

    // Mirrors the structs in OpenWorld.metal.
    private struct Frame {
        var camera: SIMD2<Float>
        var view: SIMD2<Float>
        var zoom: Float
        var time: Float
        var pixels: Float
        var veilCount: Float
        var tint: SIMD4<Float>
        var fog: SIMD4<Float>
        var air: SIMD4<Float>
        var wind: SIMD4<Float>
        var omen: SIMD4<Float>
    }

    /// The night the land was painted under: its weather changes nothing.
    private static let clear = CitySky(.skullMoon)

    private let queue: MTLCommandQueue
    private let ground: MTLRenderPipelineState
    private let sprites: MTLRenderPipelineState
    private let map: MTLTexture
    private let mask: MTLTexture
    private let relief: MTLTexture
    private let grain: MTLTexture
    /// The shadow of He Who Remembers (`Omen`): white where it lies.
    private let shadow: MTLTexture
    /// Without its page the land is as it was before anybody walked it.
    private let folk: (pipeline: MTLRenderPipelineState, page: MTLTexture)?
    private var life = WorldLife()
    private var lastTime: Double?
    /// The clouds' own clock: the wind winds it faster or slower.
    private var drift: Double = 0
    /// Lightning struck in the frame just drawn; and it was his.
    private(set) var hasStruck = false
    private(set) var isOmen = false

    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let ground = Self.pipeline(device, library, "worldGroundVertex", "worldGroundFragment", blends: false),
              let sprites = Self.pipeline(device, library, "worldSpriteVertex", "worldSpriteFragment", blends: true),
              let map = Self.texture(device, "open-world-map", mipmapped: true),
              let mask = Self.texture(device, "open-world-mask", mipmapped: false),
              let relief = Self.texture(device, "open-world-relief", mipmapped: false),
              let grain = Self.grainTexture(device),
              let shadow = Self.texture(device, "open-world-shadow", mipmapped: false)
        else { return nil }
        self.queue = queue
        self.ground = ground
        self.sprites = sprites
        self.map = map
        self.mask = mask
        self.relief = relief
        self.grain = grain
        self.shadow = shadow
        if let walkers = Self.pipeline(device, library, "worldFolkVertex", "worldFolkFragment", blends: true),
           let page = Self.texture(device, "world-folk", mipmapped: true, holes: true) {
            folk = (walkers, page)
        } else {
            folk = nil
        }
    }

    static func pipeline(_ device: MTLDevice, _ library: MTLLibrary,
                                 _ vertex: String, _ fragment: String, blends: Bool) -> MTLRenderPipelineState? {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: vertex)
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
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

    /// Straight from the catalog's data, not through `UIImage`: its cache would
    /// keep a second decoded copy of the largest picture in the app.
    ///
    /// The CPU writes every pixel, the small copies too. `MTKTextureLoader` with
    /// private storage fills a texture by a GPU command of its own and cannot say
    /// that the command was dropped (the app left the screen, the GPU was busy or
    /// out of memory): the texture is there, but empty.
    ///
    /// `holes`: the picture has them. Its colours come already multiplied by the alpha.
    static func texture(_ device: MTLDevice, _ name: String, mipmapped: Bool, holes: Bool = false) -> MTLTexture? {
        guard let data = NSDataAsset(name: name)?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        let width = image.width, height = image.height
        // The picture's own colour space: its numbers arrive as they are. A gray
        // picture (the cart's mask) gets an RGB one: its own would make pixels of
        // fewer than the four bytes the texture reads.
        let rgb = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: rgb,
                                      bitmapInfo: (holes ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue),
              let pixels = context.data
        else { return nil }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        // Halves down to a few pixels across; nothing is ever shown smaller.
        var levels = 1
        while mipmapped, min(width, height) >> levels >= 4 { levels += 1 }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false
        )
        descriptor.mipmapLevelCount = levels
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                        withBytes: pixels, bytesPerRow: context.bytesPerRow)

        var large = vImage_Buffer(data: pixels, height: vImagePixelCount(height), width: vImagePixelCount(width),
                                  rowBytes: context.bytesPerRow)
        var owned: [UnsafeMutableRawPointer] = []
        defer { owned.forEach { free($0) } }
        for level in 1..<levels {
            let w = width >> level, h = height >> level
            guard let memory = malloc(w * h * 4) else { return nil }
            owned.append(memory)
            var small = vImage_Buffer(data: memory, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w * 4)
            guard vImageScale_ARGB8888(&large, &small, nil, vImage_Flags(kvImageNoFlags)) == kvImageNoError else { return nil }
            texture.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: level, withBytes: memory, bytesPerRow: w * 4)
            large = small
        }
        // The context owns `pixels`: it must outlive the last read of them.
        return withExtendedLifetime(context) { texture }
    }

    static func grainTexture(_ device: MTLDevice) -> MTLTexture? {
        let side = 256
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r8Unorm, width: side, height: side, mipmapped: false
        )
        descriptor.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        // Seeded: the mist looks the same on every phone.
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        let bytes = (0..<side * side).map { _ -> UInt8 in
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return UInt8(truncatingIfNeeded: state >> 32)
        }
        texture.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, withBytes: bytes, bytesPerRow: side)
        return texture
    }

    func draw(in layer: CAMetalLayer, view: CGSize, camera: WorldCamera, time: Double, veils: [SIMD4<Float>],
              sky: CitySky, folk walkers: (sprites: [FolkSprite], darkFires: Set<Int>)? = nil) {
        hasStruck = false
        isOmen = false
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        // The hour is plenty; a day of uptime would run a Float out of digits.
        let clock = time.truncatingRemainder(dividingBy: 3600)
        let step = min(0.05, max(0, time - (lastTime ?? time)))
        lastTime = time
        // The sky is the city's (`WeatherClock`). On a clear night every number
        // below is what the painting always had: the clouds go at their old pace.
        let clear = Self.clear
        drift = (drift + step * Double(1 + sky.wind - clear.wind)).truncatingRemainder(dividingBy: 3600)
        hasStruck = life.strike(step: step, sky: sky, camera: camera, view: view)
        isOmen = hasStruck && life.isOmen
        let fog: Float = max(0, (sky.fog - clear.fog) / (1 - clear.fog))
        let heat: Float = 1 - 0.2 * sky.rain + 0.8 * max(0, sky.ember - 1)
        var frame = Frame(
            camera: SIMD2(Float(camera.center.x), Float(camera.center.y)),
            view: SIMD2(Float(view.width), Float(view.height)),
            zoom: Float(camera.zoom), time: Float(clock),
            pixels: Float(Self.pixelsPerPoint), veilCount: Float(veils.count),
            tint: SIMD4(sky.tint, Float(life.flash * 0.5)),
            fog: SIMD4(sky.fogColor, fog),
            air: SIMD4(sky.rain, sky.ash, sky.hex, sky.cloud / clear.cloud),
            wind: SIMD4(Float(drift), heat, 0, 0),
            omen: life.omen
        )
        encoder.setRenderPipelineState(ground)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        let veilBytes = veils.isEmpty ? [SIMD4<Float>.zero] : veils
        encoder.setFragmentBytes(veilBytes, length: MemoryLayout<SIMD4<Float>>.stride * veilBytes.count, index: 1)
        for (index, texture) in [map, mask, relief, grain, shadow].enumerated() {
            encoder.setFragmentTexture(texture, index: index)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if let folk, let sprites = walkers?.sprites, !sprites.isEmpty,
           let buffer = queue.device.makeBuffer(bytes: sprites, length: MemoryLayout<FolkSprite>.stride * sprites.count,
                                                options: .storageModeShared) {
            var page = WorldFolkArt.page
            encoder.setRenderPipelineState(folk.pipeline)
            encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            encoder.setVertexBuffer(buffer, offset: 0, index: 1)
            encoder.setVertexBytes(&page, length: MemoryLayout<SIMD2<Float>>.stride, index: 2)
            encoder.setFragmentTexture(folk.page, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: sprites.count)
        }

        life.darkFires = walkers?.darkFires ?? []
        let instances = life.sprites(time: clock, step: step, camera: camera, view: view, sky: sky)
        if !instances.isEmpty,
           let buffer = queue.device.makeBuffer(bytes: instances,
                                                length: MemoryLayout<WorldSprite>.stride * instances.count,
                                                options: .storageModeShared) {
            encoder.setRenderPipelineState(sprites)
            encoder.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
            encoder.setVertexBuffer(buffer, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: instances.count)
        }
        encoder.endEncoding()

        // With the layer's transaction, together with the scroll view.
        commands.commit()
        commands.waitUntilScheduled()
        drawable.present()
    }
}

// MARK: - Everything that moves

/// One quad for `worldSpriteVertex`. Mirrors `WorldSprite` in OpenWorld.metal.
struct WorldSprite {
    var position: SIMD2<Float>
    var radius: Float
    var minRadius: Float = 0
    var color: SIMD4<Float>
    var kind: Float
    var flap: Float = 0
    /// Rain, lightning and ash: turned, and flatter than wide. With these two
    /// the struct is as long as Metal makes it (the alignment of `float4`).
    var angle: Float = 0
    var squash: Float = 1

    static let glow: Float = 0, mote: Float = 1, smoke: Float = 2, crow: Float = 3
    static let streak: Float = 4, ring: Float = 5, flake: Float = 6

    init(_ kind: Float, at point: CGPoint, radius: Double, color: SIMD3<Float>, strength: Double,
         minRadius: Double = 0, flap: Double = 0, angle: Double = 0, squash: Double = 1) {
        self.kind = kind
        position = SIMD2(Float(point.x), Float(point.y))
        self.radius = Float(radius)
        self.minRadius = Float(minRadius)
        self.color = SIMD4(color, Float(strength))
        self.flap = Float(flap)
        self.angle = Float(angle)
        self.squash = Float(squash)
    }
}

/// Snow on the peaks, spores in the swamp, embers and smoke over the volcano,
/// fireflies, violet motes, fires and flights of crows. And what the sky sends
/// down: rain with its lightning, bone ash, the sparks of a blood moon, the
/// lights in the hex fog.
struct WorldLife {
    private struct Mote {
        enum Kind { case snow, spore, firefly, ember, hex, smoke }
        let kind: Kind
        var x: Double
        var y: Double
        var age: Double
        let speed: Double
        var seed: Double
        let size: Double
        /// Embers: from the crater, or from the forge.
        var isFromForge = false
    }

    private struct Flock {
        var x: Double
        var y: Double
        let speed: Double
        let count: Int
        let seed: Double
    }

    /// Lamps a finger has put out (`WorldFolk`): places in `fires`.
    var darkFires: Set<Int> = []

    /// Torches, lanterns, campfires, the crater: x, y, radius.
    private static let fires: [(Double, Double, Double)] = [
        (848, 1608, 46), (998, 698, 40), (656, 322, 34), (862, 352, 34), (452, 446, 34), (910, 785, 34),
        (948, 1000, 34), (1030, 1192, 34), (943, 1548, 28), (1008, 1562, 28), (692, 105, 44), (806, 105, 44),
        (268, 398, 40), (330, 425, 40), (1175, 400, 34), (1290, 385, 34), (787, 990, 120), (610, 1290, 80), (826, 1240, 90),
    ]
    private static let dragonEyes = [CGPoint(x: 1198, y: 1800), CGPoint(x: 1227, y: 1797)]

    /// One thing out of the sky.
    private struct Speck {
        var x: Double
        var y: Double
        var age: Double = 0
        let speed: Double
        let seed: Double
        var size: Double = 1
    }

    private var motes: [Mote] = []
    private var flocks: [Flock] = []
    // Rain and ash fall over the screen, not over the land: 0…1 of it.
    private var drops: [Speck] = []
    private var flakes: [Speck] = []
    // Where the rain lands, and the lights in the fog: world units.
    private var splashes: [Speck] = []
    private var wisps: [Speck] = []

    // The storm.
    private var untilBolt: Double = 3
    private var bolt: Double = 0
    /// Where it lands, and how many world units a point was when it struck.
    private var boltAt = CGPoint.zero
    private var boltScale: Double = 1
    private var boltSeed: Double = 0

    // The omen: this strike shows He Who Remembers (`Omen`).
    private(set) var isOmen = false
    private var quiet: Double = Omen.rest
    /// Where his shadow lies: its middle, and how wide the whole stencil is, world units.
    private var omenAt = CGPoint.zero
    private var omenSpan: Double = 1

    /// 0…1 of the light of a strike.
    var flash: Double { Omen.flash(bolt: bolt, isHis: isOmen) }

    /// His shadow for the shader: middle, width, how much of it this strike shows.
    var omen: SIMD4<Float> {
        guard isOmen else { return .zero }
        return SIMD4(Float(omenAt.x), Float(omenAt.y), Float(omenSpan), Float(Omen.presence(bolt: bolt)))
    }

    init() {
        func add(_ count: Int, _ make: () -> Mote) { for _ in 0..<count { motes.append(make()) } }
        func pick(_ range: ClosedRange<Double>) -> Double { .random(in: range) }
        add(90) { Mote(kind: .snow, x: pick(170...830), y: pick(420...920), age: 0, speed: pick(14...34), seed: pick(0...9), size: pick(0.8...2.5)) }
        add(34) { Mote(kind: .spore, x: pick(30...450), y: pick(780...1110), age: 0, speed: 0, seed: pick(0...9), size: pick(1.2...3)) }
        add(18) { Mote(kind: .firefly, x: pick(30...450), y: pick(1250...1510), age: 0, speed: 0, seed: pick(0...9), size: 1.6) }
        add(18) { Mote(kind: .ember, x: 0, y: 0, age: pick(0...1), speed: pick(0.16...0.36), seed: pick(0...9), size: 1.5) }
        add(8) { Mote(kind: .ember, x: 0, y: 0, age: pick(0...1), speed: pick(0.16...0.36), seed: pick(0...9), size: 1.5, isFromForge: true) }
        add(34) { Mote(kind: .hex, x: pick(1000...1460), y: pick(1560...1920), age: pick(0...1), speed: pick(0.1...0.24), seed: pick(0...9), size: 1.8) }
        add(16) { Mote(kind: .hex, x: pick(1210...1440), y: pick(1130...1360), age: pick(0...1), speed: pick(0.1...0.22), seed: pick(0...9), size: 1.8) }
        add(16) { Mote(kind: .smoke, x: 0, y: 0, age: pick(0...1), speed: pick(0.05...0.08), seed: pick(0...9), size: 0) }
        flocks = (0..<3).map { i -> Flock in
            let n = Double(i)
            return Flock(x: -200 - n * 700, y: 300 + n * 560, speed: 46 + n * 9, count: 5 + i, seed: n * 3)
        }
        drops = (0..<170).map { _ in Speck(x: pick(0...1.3), y: pick(0...1), speed: pick(900...1400), seed: 0, size: pick(14...32)) }
        flakes = (0..<120).map { _ in Speck(x: pick(0...1), y: pick(0...1), speed: pick(18...56), seed: pick(0...9), size: pick(0.8...3)) }
        splashes = (0..<60).map { _ in Speck(x: 0, y: 0, age: pick(0...1), speed: 3, seed: 0) }
        wisps = (0..<150).map { _ in Speck(x: pick(20...1480), y: pick(20...1980), speed: 0, seed: pick(0...9)) }
    }

    // MARK: The storm

    /// Winds the storm on. True in the step lightning strikes.
    mutating func strike(step dt: Double, sky: CitySky, camera: WorldCamera, view: CGSize) -> Bool {
        var hasStruck = false
        quiet += dt
        if sky.rain > 0.6, dt > 0 {
            untilBolt -= dt
            if untilBolt < 0 {
                untilBolt = .random(in: 6...14)
                bolt = 1
                boltSeed = .random(in: 0...99)
                let scale: Double = 1 / Double(camera.zoom)
                boltScale = scale
                isOmen = Omen.shows(after: quiet)
                // In the upper half of what is seen, clear of the edges. His strike lands
                // beside his head, not on it: the glare would hide the face.
                var across: Double = Double.random(in: -0.35...0.35)
                var down: Double = Double.random(in: -0.3...0.1)
                if isOmen {
                    quiet = 0
                    across = Double.random(in: 0.26...0.36)
                    down = Double.random(in: -0.36...(-0.26))
                    // The stencil is 9 wide and 16 tall, and covers all that is seen on any phone.
                    omenAt = camera.center
                    omenSpan = max(Double(view.width), Double(view.height) * 9 / 16) * scale
                }
                boltAt = CGPoint(x: Double(camera.center.x) + Double(view.width) * scale * across,
                                 y: Double(camera.center.y) + Double(view.height) * scale * down)
                hasStruck = true
            }
        }
        bolt = Omen.burn(bolt, step: dt, isHis: isOmen)
        if bolt <= 0 { isOmen = false }
        return hasStruck
    }

    /// A crooked limb from over the top of the screen down to where it lands.
    /// In world units: it stays on its place while the land is dragged.
    private func lightning(above top: Double) -> [WorldSprite] {
        var list: [WorldSprite] = []
        let k = boltScale
        let strength: Double = min(1, bolt * 1.3)
        let white = SIMD3<Float>(0.88, 0.93, 1)
        func limb(_ a: SIMD2<Double>, _ b: SIMD2<Double>) {
            let middle: SIMD2<Double> = (a + b) / 2
            let half: Double = simd_distance(a, b) * 0.75
            let angle: Double = atan2(b.y - a.y, b.x - a.x)
            for (thick, light) in [(14.0, 0.22), (3.2, 1.0)] {
                let squash: Double = thick * k / 2 / max(half, 0.001)
                list.append(WorldSprite(WorldSprite.streak, at: CGPoint(x: middle.x, y: middle.y), radius: half,
                                        color: white, strength: strength * light, angle: angle, squash: squash))
            }
        }
        var from = SIMD2<Double>(Double(boltAt.x), Double(boltAt.y))
        var index = 0
        while from.y > top, index < 60 {
            let n = Double(index)
            let sway: Double = sin(boltSeed * (n + 1) * 7.3) * 18 * k
            let to: SIMD2<Double> = from + SIMD2(sway, -24 * k)
            limb(from, to)
            if index == 3 || index == 6 {
                let fork: Double = 26 * k * sin(boltSeed + n)
                limb(from, from + SIMD2(fork, 20 * k))
            }
            from = to
            index += 1
        }
        let glare: Double = min(1, flash * 0.7 + strength * 0.25)
        list.append(WorldSprite(WorldSprite.glow, at: boltAt, radius: 70 * k, color: white, strength: glare))
        return list
    }

    // MARK: Rain, ash, sparks

    private mutating func rainfall(_ rain: Double, step dt: Double, seen: CGRect, zoom: Double, view: CGSize) -> [WorldSprite] {
        var list: [WorldSprite] = []
        let width = Double(view.width), height = Double(view.height)
        let left = Double(seen.minX), top = Double(seen.minY)
        let tilt: Double = atan2(1, -0.2)
        for index in drops.indices {
            drops[index].y += drops[index].speed * dt / height
            drops[index].x -= drops[index].speed * 0.2 * dt / width
            if drops[index].y > 1 {
                drops[index].y = -0.04
                drops[index].x = .random(in: 0...1.4)
            }
            let drop = drops[index]
            let point = CGPoint(x: left + drop.x * width / zoom, y: top + drop.y * height / zoom)
            let half: Double = drop.size * 0.65 / zoom
            list.append(WorldSprite(WorldSprite.streak, at: point, radius: half, color: SIMD3(0.69, 0.77, 0.88),
                                    strength: 0.5 * rain, angle: tilt, squash: 0.8 / zoom / half))
        }
        for index in splashes.indices {
            splashes[index].age += dt * splashes[index].speed
            if splashes[index].age > 1 {
                splashes[index].age = 0
                splashes[index].x = left + Double(seen.width) * Double.random(in: 0...1)
                splashes[index].y = top + Double(seen.height) * Double.random(in: 0...1)
            }
            let splash = splashes[index]
            let point = CGPoint(x: splash.x, y: splash.y)
            guard seen.contains(point) else { continue }
            let strength: Double = 0.5 * rain * (1 - splash.age * 0.5)
            list.append(WorldSprite(WorldSprite.ring, at: point, radius: (1.5 + splash.age * 5) / zoom,
                                    color: SIMD3(0.75, 0.82, 0.91), strength: strength, squash: 0.46))
        }
        return list
    }

    /// Sparks go up on a blood moon, bone ash comes down.
    private mutating func ashfall(time t: Double, step dt: Double, sparks: Double, ash: Double, wind: Double,
                                  seen: CGRect, zoom: Double, view: CGSize) -> [WorldSprite] {
        var list: [WorldSprite] = []
        let width = Double(view.width), height = Double(view.height)
        let left = Double(seen.minX), top = Double(seen.minY)
        let way: Double = sparks > 0.02 ? -1.3 : 1
        for index in flakes.indices {
            let sway: Double = sin(t + flakes[index].seed) * 12 - 16 * wind
            flakes[index].y += flakes[index].speed * way * dt / height
            flakes[index].x += sway * dt / width
            if flakes[index].y > 1 || flakes[index].y < 0 {
                flakes[index].y = way > 0 ? 0 : 1
                flakes[index].x = .random(in: 0...1)
            }
            if flakes[index].x < 0 { flakes[index].x = 1 }
            let flake = flakes[index]
            let point = CGPoint(x: left + flake.x * width / zoom, y: top + flake.y * height / zoom)
            if sparks > 0.02 {
                guard index.isMultiple(of: 2) else { continue }
                let flicker: Double = 0.4 + 0.5 * sin(t * 5 + flake.seed)
                let strength: Double = min(1, max(0, sparks * 1.3 * flicker))
                list.append(WorldSprite(WorldSprite.mote, at: point, radius: flake.size * 0.8 / zoom,
                                        color: SIMD3(1, 0.5, 0.16), strength: strength))
            } else {
                list.append(WorldSprite(WorldSprite.flake, at: point, radius: flake.size * 1.1 / zoom,
                                        color: SIMD3(0.84, 0.82, 0.81), strength: 0.8 * ash,
                                        angle: t + flake.seed, squash: 0.5))
            }
        }
        return list
    }

    // MARK: Every frame

    mutating func sprites(time t: Double, step dt: Double, camera: WorldCamera, view: CGSize, sky: CitySky) -> [WorldSprite] {
        let half = CGSize(width: view.width / 2 / camera.zoom, height: view.height / 2 / camera.zoom)
        let seen = CGRect(x: camera.center.x - half.width, y: camera.center.y - half.height,
                          width: half.width * 2, height: half.height * 2)
        var lights: [WorldSprite] = []
        var solids: [WorldSprite] = []

        func light(_ kind: Float, _ x: Double, _ y: Double, _ radius: Double, _ color: SIMD3<Float>, _ strength: Double,
                   minRadius: Double = 0) {
            guard strength > 0.02, seen.insetBy(dx: -radius, dy: -radius).contains(CGPoint(x: x, y: y)) else { return }
            lights.append(WorldSprite(kind, at: CGPoint(x: x, y: y), radius: radius, color: color,
                                      strength: min(1, strength), minRadius: minRadius))
        }

        for (index, fire) in Self.fires.enumerated() where !darkFires.contains(index) {
            let i = Double(index)
            let flicker: Double = sin(t * 7 + i * 2.1) * sin(t * 3.3 + i)
            light(WorldSprite.glow, fire.0, fire.1, fire.2 * 1.6, SIMD3(1, 0.55, 0.2), 0.25 + 0.12 * flicker)
        }
        light(WorldSprite.glow, 1218, 1770, 210, SIMD3(0.55, 0.2, 0.92), 0.2 + 0.12 * sin(t * 1.6))
        for eye in Self.dragonEyes {
            light(WorldSprite.glow, eye.x, eye.y, 11, SIMD3(0.84, 0.55, 1), 0.55 + 0.45 * sin(t * 2.3))
        }

        for (index, spot) in WorldMap.spots.enumerated() {
            let wave: Double = max(0, sin(t * 1.5 + Double(index) * 2.3))
            let glint: Double = pow(wave, 8)
            let x = Double(spot.point.x), y = Double(spot.point.y)
            light(WorldSprite.glow, x, y, 20 + 12 * glint, SIMD3(1, 0.84, 0.5), 0.75 * glint)
            light(WorldSprite.mote, x, y, 2.6 * glint, SIMD3(1, 0.97, 0.86), glint)
        }

        for index in motes.indices {
            var mote = motes[index]
            defer { motes[index] = mote }
            if mote.kind == .ember || mote.kind == .hex || mote.kind == .smoke {
                mote.age += mote.speed * dt
                if mote.age > 1 {
                    mote.age = 0
                    if mote.kind != .hex { mote.seed = .random(in: 0...9) }
                }
            }
            let age = mote.age, seed = mote.seed
            switch mote.kind {
            case .snow:
                mote.y += mote.speed * dt
                mote.x += (sin(t + seed) * 8 - 10) * dt
                if mote.y > 940 || mote.x < 150 {
                    mote.y = 420
                    mote.x = .random(in: 170...830)
                }
                let vertical: Double = min((mote.y - 420) / 60, (940 - mote.y) / 80)
                let sideways: Double = min((mote.x - 150) / 80, max(0, (840 - mote.x) / 80))
                let edge: Double = min(1, vertical, sideways)
                light(WorldSprite.mote, mote.x, mote.y, mote.size, SIMD3(1, 1, 1), 0.75 * edge, minRadius: 0.6)
            case .spore:
                let x: Double = mote.x + sin(t * 0.4 + seed) * 24
                let y: Double = mote.y + cos(t * 0.33 + seed * 2) * 18
                let strength: Double = 0.35 + 0.4 * sin(t * 1.4 + seed)
                light(WorldSprite.mote, x, y, mote.size, SIMD3(0.51, 1, 0.47), strength, minRadius: 0.6)
            case .firefly:
                let x: Double = mote.x + sin(t * 0.5 + seed) * 30
                let y: Double = mote.y + sin(t * 0.7 + seed * 3) * 16
                let strength: Double = 0.9 * sin(t * 1.9 + seed * 4)
                light(WorldSprite.mote, x, y, mote.size, SIMD3(1, 0.89, 0.51), strength, minRadius: 0.6)
            case .ember:
                let from: (x: Double, y: Double, rise: Double) = mote.isFromForge ? (826, 1190, 60) : (787, 985, 150)
                let spread: Double = sin(seed * 5) * 26
                let sway: Double = sin(t * 2 + seed) * 10
                let x: Double = from.x + spread + sway + age * 34
                let y: Double = from.y - age * from.rise
                let left: Double = 1 - age
                light(WorldSprite.mote, x, y, mote.size + left * 1.1, SIMD3(1, 0.67, 0.27), left * 0.95, minRadius: 0.6)
            case .hex:
                let x: Double = mote.x + sin(t * 0.8 + seed) * 10
                let y: Double = mote.y - age * 80
                let strength: Double = sin(age * Double.pi) * 0.85
                light(WorldSprite.mote, x, y, mote.size, SIMD3(0.75, 0.43, 1), strength, minRadius: 0.6)
            case .smoke:
                let x: Double = 790 + age * 190 + sin(seed) * 14
                let y: Double = 968 - age * 250 + cos(seed) * 10
                let point = CGPoint(x: x, y: y)
                let radius: Double = 16 + age * 62
                let tint: SIMD3<Float> = age < 0.12 ? SIMD3(0.47, 0.24, 0.14) : SIMD3(0.23, 0.2, 0.2)
                let strength: Double = sin(min(1, age * 1.15) * Double.pi) * 0.5
                guard seen.insetBy(dx: -radius, dy: -radius).contains(point) else { continue }
                solids.append(WorldSprite(WorldSprite.smoke, at: point, radius: radius, color: tint, strength: strength))
            }
        }

        for index in flocks.indices {
            flocks[index].x += flocks[index].speed * dt
            if flocks[index].x > WorldMap.size.width + 300 {
                flocks[index].x = -260
                flocks[index].y = .random(in: 200...1700)
            }
            let flock = flocks[index]
            for i in 0..<flock.count {
                let n = Double(i)
                let place: Double = n - Double(flock.count) / 2
                let x: Double = flock.x - abs(place) * 24 - n * 3
                let y: Double = flock.y + place * 21 + sin(t * 0.8 + n) * 6
                let point = CGPoint(x: x, y: y)
                guard seen.insetBy(dx: -80, dy: -80).contains(point) else { continue }
                let flap: Double = sin(t * 8 + n * 1.7 + flock.seed)
                solids.append(WorldSprite(WorldSprite.crow, at: CGPoint(x: point.x + 14, y: point.y + 46), radius: 11,
                                          color: .zero, strength: 0.28, flap: flap))
                solids.append(WorldSprite(WorldSprite.crow, at: point, radius: 11,
                                          color: SIMD3(0.04, 0.04, 0.05), strength: 1, flap: flap))
            }
        }

        // The sky over all of it. On a clear night nothing of this is drawn.
        let rain = Double(sky.rain), hex = Double(sky.hex), sparks = Double(sky.ember) - 1
        let zoom = Double(camera.zoom)
        if hex > 0.02 {
            let green = SIMD3<Float>(0.59, 1, 0.47)
            for wisp in wisps {
                let strength: Double = hex * 0.9 * max(0, sin(t * 1.3 + wisp.seed * 4))
                let x: Double = wisp.x + sin(t * 0.4 + wisp.seed) * 40
                let y: Double = wisp.y + sin(t * 0.6 + wisp.seed * 3) * 18
                light(WorldSprite.glow, x, y, 13, green, strength * 0.6)
                light(WorldSprite.mote, x, y, 1.7, green, strength, minRadius: 0.8)
            }
        }
        var air: [WorldSprite] = []
        if rain > 0.02 { air += rainfall(rain, step: dt, seen: seen, zoom: zoom, view: view) }
        if sparks > 0.02 || sky.ash > 0.3 {
            air += ashfall(time: t, step: dt, sparks: sparks, ash: Double(sky.ash), wind: Double(sky.wind),
                           seen: seen, zoom: zoom, view: view)
        }
        if bolt > 0.02 { air += lightning(above: Double(seen.minY) - 24 * boltScale) }
        return lights + solids + air
    }
}

// MARK: - Paintings nobody sees

/// The map and the city are whole paintings in memory: 94 MB and 76 MB. A phone
/// with little memory gives them back as soon as another screen covers them and
/// unpacks them again on the way back; every phone does it when iOS warns that
/// memory is short (performance audit 2026-12-25).
enum ArtMemory {
    /// 4 GB and less: iPhone 11, 12, 13, SE and older.
    static let isTight = ProcessInfo.processInfo.physicalMemory < 5_000_000_000
    #if DEBUG
    /// Set from a debug tool to try the tight path on any phone.
    nonisolated(unsafe) static var actsTight: Bool?
    static var givesBackAtOnce: Bool { actsTight ?? isTight }
    #else
    static var givesBackAtOnce: Bool { isTight }
    #endif

    /// A dungeon's own world has opened: the city under the map can rest.
    static let dungeonOpened = Notification.Name("ArtMemory.dungeonOpened")

    @MainActor static func dungeonDidOpen() {
        if givesBackAtOnce { NotificationCenter.default.post(name: dungeonOpened, object: nil) }
    }

    /// The player is on his way back: the city is unpacked ahead of him.
    @MainActor static func dungeonDidClose() { CityArt.prewarm() }
}
