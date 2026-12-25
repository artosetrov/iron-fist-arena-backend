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
    var frameState: (() -> (camera: WorldCamera, time: Double, veils: [SIMD4<Float>]))?

    /// The first picture of this map is on the canvas.
    var onFirstPainting: (() -> Void)?

    /// Arrives a moment after the screen (`WorldArt`). Without one the layer
    /// keeps its last frame, or the dark ground before the first.
    private var renderer: WorldRenderer? {
        didSet {
            if let renderer { metalLayer.device = renderer.device }
            setNeedsLayout()
        }
    }
    private var unpacking: Task<Void, Never>?
    private var isWanted = false
    private var hasPainted = false

    /// Gives the painting back (94 MB) while another screen covers the map. The
    /// layer keeps showing its last frame.
    func rest() {
        isWanted = false
        renderer = nil
    }

    /// Unpacks the painting, off the main thread: the screen does not wait.
    func wake() {
        isWanted = true
        guard renderer == nil, unpacking == nil else { return }
        unpacking = Task { [weak self] in
            let made = await WorldArt.unpack()
            guard let self else { return }
            self.unpacking = nil
            // Rested while it was being unpacked: the next `wake` starts over.
            if self.isWanted { self.renderer = made }
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = UIColor(DarkFantasyTheme.worldDark)
        metalLayer.device = MTLCreateSystemDefaultDevice()
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metalLayer.framebufferOnly = true
        metalLayer.presentsWithTransaction = true
        metalLayer.isOpaque = true
        // The painting holds about 2.2 px per point; 3x would only cost battery.
        metalLayer.contentsScale = WorldRenderer.pixelsPerPoint
        wake()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let renderer, let state = frameState?(), bounds.width > 0, window != nil else { return }
        let scale = WorldRenderer.pixelsPerPoint
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
        renderer.draw(in: metalLayer, view: bounds.size, camera: state.camera, time: state.time, veils: state.veils)
        if !hasPainted {
            hasPainted = true
            onFirstPainting?()
        }
    }
}

// MARK: - Loading

/// The world's painting is the largest picture in the app: sixteen million
/// pixels and their small copies take a while to unpack. Done off the main
/// thread, as the city's is (`CityArt`), so the map's screen opens at once and
/// the land comes up a moment later.
enum WorldArt {
    static func unpack() async -> WorldRenderer? {
        await Task.detached(priority: .userInitiated) {
            MTLCreateSystemDefaultDevice().flatMap(WorldRenderer.init(device:))
        }.value
    }
}

/// Made off the main thread (`WorldArt`), then used on it alone.
final class WorldRenderer: @unchecked Sendable {
    static let pixelsPerPoint: CGFloat = 2

    // Mirrors the structs in OpenWorld.metal.
    private struct Frame {
        var camera: SIMD2<Float>
        var view: SIMD2<Float>
        var zoom: Float
        var time: Float
        var pixels: Float
        var veilCount: Float
    }

    private let queue: MTLCommandQueue
    private let ground: MTLRenderPipelineState
    private let sprites: MTLRenderPipelineState
    private let map: MTLTexture
    private let mask: MTLTexture
    private let relief: MTLTexture
    private let grain: MTLTexture
    private var life = WorldLife()
    private var lastTime: Double?

    var device: MTLDevice { queue.device }

    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let ground = Self.pipeline(device, library, "worldGroundVertex", "worldGroundFragment", blends: false),
              let sprites = Self.pipeline(device, library, "worldSpriteVertex", "worldSpriteFragment", blends: true),
              let map = Self.texture(device, "open-world-map", mipmapped: true),
              let mask = Self.texture(device, "open-world-mask", mipmapped: false),
              let relief = Self.texture(device, "open-world-relief", mipmapped: false),
              let grain = Self.grainTexture(device)
        else { return nil }
        self.queue = queue
        self.ground = ground
        self.sprites = sprites
        self.map = map
        self.mask = mask
        self.relief = relief
        self.grain = grain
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
    static func texture(_ device: MTLDevice, _ name: String, mipmapped: Bool) -> MTLTexture? {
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
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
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

    func draw(in layer: CAMetalLayer, view: CGSize, camera: WorldCamera, time: Double, veils: [SIMD4<Float>]) {
        guard let drawable = layer.nextDrawable(), let commands = queue.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }

        // The hour is plenty; a day of uptime would run a Float out of digits.
        let clock = time.truncatingRemainder(dividingBy: 3600)
        var frame = Frame(
            camera: SIMD2(Float(camera.center.x), Float(camera.center.y)),
            view: SIMD2(Float(view.width), Float(view.height)),
            zoom: Float(camera.zoom), time: Float(clock),
            pixels: Float(Self.pixelsPerPoint), veilCount: Float(veils.count)
        )
        encoder.setRenderPipelineState(ground)
        encoder.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        let veilBytes = veils.isEmpty ? [SIMD4<Float>.zero] : veils
        encoder.setFragmentBytes(veilBytes, length: MemoryLayout<SIMD4<Float>>.stride * veilBytes.count, index: 1)
        for (index, texture) in [map, mask, relief, grain].enumerated() {
            encoder.setFragmentTexture(texture, index: index)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        let step = min(0.05, max(0, time - (lastTime ?? time)))
        lastTime = time
        let instances = life.sprites(time: clock, step: step, camera: camera, view: view)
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
    /// Metal rounds the struct up to the alignment of `float4`.
    private var pad: SIMD2<Float> = .zero

    static let glow: Float = 0, mote: Float = 1, smoke: Float = 2, crow: Float = 3

    init(_ kind: Float, at point: CGPoint, radius: Double, color: SIMD3<Float>, strength: Double,
         minRadius: Double = 0, flap: Double = 0) {
        self.kind = kind
        position = SIMD2(Float(point.x), Float(point.y))
        self.radius = Float(radius)
        self.minRadius = Float(minRadius)
        self.color = SIMD4(color, Float(strength))
        self.flap = Float(flap)
    }
}

/// Snow on the peaks, spores in the swamp, embers and smoke over the volcano,
/// fireflies, violet motes, fires and flights of crows.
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

    /// Torches, lanterns, campfires, the crater: x, y, radius.
    private static let fires: [(Double, Double, Double)] = [
        (848, 1608, 46), (998, 698, 40), (656, 322, 34), (862, 352, 34), (452, 446, 34), (910, 785, 34),
        (948, 1000, 34), (1030, 1192, 34), (943, 1548, 28), (1008, 1562, 28), (692, 105, 44), (806, 105, 44),
        (268, 398, 40), (330, 425, 40), (1175, 400, 34), (1290, 385, 34), (787, 990, 120), (610, 1290, 80), (826, 1240, 90),
    ]
    private static let dragonEyes = [CGPoint(x: 1198, y: 1800), CGPoint(x: 1227, y: 1797)]

    private var motes: [Mote] = []
    private var flocks: [Flock] = []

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
    }

    mutating func sprites(time t: Double, step dt: Double, camera: WorldCamera, view: CGSize) -> [WorldSprite] {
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

        for (index, fire) in Self.fires.enumerated() {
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
        return lights + solids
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
