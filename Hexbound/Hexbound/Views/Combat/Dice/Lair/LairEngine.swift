//
//  LairEngine.swift
//  Hexbound
//
//  Draws a guardian's lair with Metal: the room lit by the torch, the guardian,
//  the maggots, the dice, the blood. It knows nothing about the duel's rules or
//  about SwiftUI; `LairScene` moves things, this ticks and paints them.
//  Ported from the prototype "Спуск: жадность кормит стража" (2026-12-24).
//

import CoreGraphics
import Foundation
import Metal
import simd

typealias LairPoint = SIMD2<Float>

enum LairEase {
    static func linear(_ x: Float) -> Float { x }
    static func out(_ x: Float) -> Float { 1 - pow(1 - x, 3) }
    static func into(_ x: Float) -> Float { x * x * x }
}

/// One of the five dice of a duel.
struct LairDie {
    /// Server faces 0…5: head, head, chest, chest, legs, legs.
    var face = 0
    var home = LairPoint.zero
    var at = LairPoint.zero
    /// Height above the floor, in points.
    var height: Float = 0
    var size: Float = 80
    var scale: Float = 1
    var spin = SIMD3<Float>.zero
    /// It leans a little toward its owner's side.
    var lean: Float = 0.1
    var alpha: Float = 0
    /// In the air: no shadow on the floor.
    var flying = false
    /// Turning in the air until the server's face arrives.
    var hovering = false
    var glow: Float = 0
}

@MainActor
final class LairEngine {
    enum DieKey: Int, CaseIterable { case pa, pd, oa, od, oa2 }

    enum Cue { case maggotLands, maggotBursts }

    /// The guardian as she stands in the room (u, v in the painting; height as a share of it).
    struct Figure {
        var u: Float = 0.5
        var v: Float = 0.725
        var height: Float = 0.5
        var stretch: Float = 1
        var turn: Float = 0
        var breath: Float = 1.2
        var alpha: Float = 1
        var burn = SIMD3<Float>.zero
    }

    /// How the room's painting is framed and lit; the defaults are the guardian's duel.
    struct Stage {
        /// Width of the view in the painting, its centre, and how far the painting is pulled up.
        var width: Float = 0.74
        var centre: Float = 0.5
        var rise: Float = 0.002
        /// What a zoom closes in on (u, v).
        var focus = LairPoint(0.5, 0.45)
        var exposure: Float = 0.8
        var slate: Float = 1
        var mist: SIMD4<Float> = [0.36, 0.26, 0.24, 0.8]
        /// The light is the flame in the hand, not one over a fight.
        var torchLeads = false
    }

    /// A painted thing standing in the room or held up to the glass.
    struct Prop {
        enum Spot {
            /// u, v of its anchor in the painting; height as a share of the painting.
            case room(u: Float, v: Float, height: Float)
            /// In points of the screen.
            case glass(LairPoint, height: Float)
        }
        let id: String
        var art: String
        var spot: Spot
        /// The point of the picture that sits on the spot: 0.5, 1 = the feet.
        var anchor = LairPoint(0.5, 1)
        var turn: Float = 0
        var alpha: Float = 1
        /// 1 = a black shape.
        var shade: Float = 0
        var breath: Float = 0
        var ambient: Float = 0.4
        var burn = SIMD3<Float>.zero
    }

    /// Eyes that open in the dark (u, v of each; `size` as a share of the painting's height).
    struct Eyes { var at: [LairPoint]; var size: Float; var open: Float }

    struct Lamp { var at: LairPoint; var radius: Float; var strength: Float; var color: SIMD3<Float> }

    private struct Drop { var p: LairPoint; var v: LairPoint; var r: Float; var life: Float; var color: SIMD3<Float>; var gravity: Float; var spark: Bool }
    private struct Splat { var p: LairPoint; var size: Float; var kind: Int; var flip: Bool; var turn: Float; var age: Float = 0; var life: Float }
    private struct Slash { var p: LairPoint; var angle: Float; var length: Float; var age: Float = 0 }
    private struct Mote { var p: LairPoint; var depth: Float; var phase: Float }

    // MARK: State the scene moves

    private(set) var size = LairPoint(393, 852)
    private(set) var clock: Float = 0
    var figure = Figure()
    var stage = Stage()
    var props: [Prop] = []
    var eyes: Eyes?
    var dice: [DieKey: LairDie] = [:]
    var maggots: [LairMaggot] = []
    /// The flame in the player's fingers; nil when no finger is down.
    var fire: LairPoint? { didSet { if let fire, oldValue == nil { flameAt = fire } } }
    var lamp = Lamp(at: .zero, radius: 240, strength: 0.5, color: [0.7, 0.08, 0.05])
    /// The light over the fight.
    var hearthRadius: Float = 0
    var hearthTarget: Float = 470
    var shake: Float = 0
    var flash: Float = 0
    var wound: Float = 0
    var woundRest: Float = 0
    var walls: Float = 0.5
    var zoom: Float = 1
    /// How many maggots wander in by themselves.
    var strays = 4
    /// 0…1: everything goes dark.
    var dark: Float = 0
    var floorOfTheScene: Float = 640
    var onCue: ((Cue) -> Void)?

    // MARK: Private

    private var drops: [Drop] = []
    private var splats: [Splat] = []
    private var slashes: [Slash] = []
    private var motes: [Mote] = []
    private var flameAt = LairPoint.zero
    private var flameDrift: Float = 0
    private var lean = LairPoint.zero
    private var jolt = LairPoint.zero

    private struct Tween { var t: Float; let duration: Float; let ease: (Float) -> Float; let step: (Float) -> Void; let done: () -> Void }
    private var tweens: [Tween] = []
    /// The screen is gone: nothing animates any more, nobody waits.
    private var closed = false
    /// Runs after every tick.
    var onTick: ((Float) -> Void)?

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let roomPipeline: MTLRenderPipelineState
    private let figurePipeline: MTLRenderPipelineState
    private let piecePipeline: MTLRenderPipelineState
    private let flamePipeline: MTLRenderPipelineState
    private var textures: [String: MTLTexture] = [:]
    private var diceArt: [DieKey: MTLTexture] = [:]

    private static let framesInFlight = 3
    private static let arenaBytes = 1_600_000
    private let gate = DispatchSemaphore(value: LairEngine.framesInFlight)
    private var arenas: [MTLBuffer] = []
    private var arena = 0
    private var arenaOffset = 0

    // MARK: - Setup

    /// nil without Metal (the duel then stays on the table).
    init?(device: MTLDevice, library: MTLLibrary, pixelFormat: MTLPixelFormat) {
        guard let queue = device.makeCommandQueue(),
              let vertex = library.makeFunction(name: "lairVertex") else { return nil }
        func pipeline(_ fragment: String) -> MTLRenderPipelineState? {
            guard let function = library.makeFunction(name: fragment) else { return nil }
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = vertex
            d.fragmentFunction = function
            let target = d.colorAttachments[0]!
            target.pixelFormat = pixelFormat
            target.isBlendingEnabled = true
            target.sourceRGBBlendFactor = .one
            target.sourceAlphaBlendFactor = .one
            target.destinationRGBBlendFactor = .oneMinusSourceAlpha
            target.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        guard let room = pipeline("lairRoomFragment"), let figure = pipeline("lairFigureFragment"),
              let piece = pipeline("lairPieceFragment"), let flame = pipeline("lairFlameFragment") else { return nil }
        self.device = device
        self.queue = queue
        roomPipeline = room
        figurePipeline = figure
        piecePipeline = piece
        flamePipeline = flame
        for _ in 0..<Self.framesInFlight {
            guard let buffer = device.makeBuffer(length: Self.arenaBytes, options: .storageModeShared) else { return nil }
            arenas.append(buffer)
        }
        paintShapes()
        for key in DieKey.allCases { dice[key] = LairDie() }
        motes = (0..<34).map { _ in
            Mote(p: [Float.random(in: 0...440), Float.random(in: 0...950)], depth: .random(in: 0.5...1.6), phase: .random(in: 0...6.28))
        }
    }

    func setTexture(_ name: String, _ image: CGImage?) {
        guard let image else { return }
        textures[name] = makeTexture(image)
    }

    func dropTextures(_ names: Set<String>) { for name in names { textures[name] = nil } }

    /// Width ÷ height of a picture that was set, 1 while it is not here.
    func aspect(of name: String) -> Float {
        guard let t = textures[name] else { return 1 }
        return Float(t.width) / Float(t.height)
    }

    func prop(_ id: String, _ change: (inout Prop) -> Void) {
        guard let i = props.firstIndex(where: { $0.id == id }) else { return }
        change(&props[i])
    }

    /// Six faces side by side.
    func setDiceArt(_ key: DieKey, _ faces: [CGImage]) {
        guard faces.count == 6 else { return }
        let side = 256
        let atlas = Self.canvas(side * 6, side) { cg in
            for (i, face) in faces.enumerated() {
                cg.draw(face, in: CGRect(x: i * side, y: 0, width: side, height: side))
            }
        }
        if let atlas { diceArt[key] = makeTexture(atlas) }
    }

    func resize(_ new: CGSize) {
        guard new.width > 1, new.height > 1 else { return }
        size = [Float(new.width), Float(new.height)]
    }

    private static func canvas(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        cg.interpolationQuality = .high
        draw(cg)
        return cg.makeImage()
    }

    /// Premultiplied, gamma-space, with mip levels (the pieces are drawn small).
    private func makeTexture(_ image: CGImage) -> MTLTexture? {
        let w = image.width, h = image.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        cg.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = cg.data else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: true)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: d) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: w * 4)
        if texture.mipmapLevelCount > 1, let commands = queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: texture)
            blit.endEncoding()
            commands.commit()
        }
        return texture
    }

    /// Small shapes painted once in code: a shadow, slime, a drop, a slash.
    private func paintShapes() {
        let space = CGColorSpaceCreateDeviceRGB()
        func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat) -> CGColor {
            CGColor(colorSpace: space, components: [r, g, b, a]) ?? CGColor(gray: 0, alpha: a)
        }
        setTexture("shadow", Self.canvas(64, 64) { cg in
            let stops = [color(0, 0, 0, 0.95), color(0, 0, 0, 0.6), color(0, 0, 0, 0)] as CFArray
            guard let g = CGGradient(colorsSpace: space, colors: stops, locations: [0, 0.55, 1]) else { return }
            cg.drawRadialGradient(g, startCenter: CGPoint(x: 32, y: 32), startRadius: 2,
                                  endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: [])
        })
        setTexture("glow", Self.canvas(32, 32) { cg in
            cg.setFillColor(color(1, 1, 1, 1))
            cg.fillEllipse(in: CGRect(x: 3, y: 3, width: 26, height: 26))
        })
        setTexture("slime", Self.canvas(16, 32) { cg in
            let stops = [color(0.59, 0.61, 0.35, 0), color(0.8, 0.8, 0.55, 0.55), color(0.47, 0.49, 0.27, 0.3),
                         color(0.47, 0.49, 0.27, 0.32), color(0.59, 0.61, 0.35, 0)] as CFArray
            guard let g = CGGradient(colorsSpace: space, colors: stops, locations: [0, 0.3, 0.42, 0.75, 1]) else { return }
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 32), options: [])
        })
        // A drop flying to the right: tail at the left. White, so it takes any colour; its rim stays ink.
        setTexture("drop", Self.canvas(128, 64) { cg in
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 6, y: 32))
            path.addQuadCurve(to: CGPoint(x: 96, y: 10), control: CGPoint(x: 62, y: 26))
            path.addArc(center: CGPoint(x: 98, y: 32), radius: 22, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
            path.addQuadCurve(to: CGPoint(x: 6, y: 32), control: CGPoint(x: 62, y: 38))
            path.closeSubpath()
            cg.addPath(path)
            cg.setFillColor(color(1, 1, 1, 1))
            cg.fillPath()
            cg.addPath(path)
            cg.setStrokeColor(color(0.07, 0.05, 0.05, 1))
            cg.setLineWidth(8)
            cg.setLineJoin(.round)
            cg.strokePath()
        })
        setTexture("slash", Self.canvas(512, 64) { cg in
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 4, y: 26))
            path.addQuadCurve(to: CGPoint(x: 508, y: 26), control: CGPoint(x: 256, y: 92))
            path.addQuadCurve(to: CGPoint(x: 4, y: 26), control: CGPoint(x: 256, y: 34))
            path.closeSubpath()
            cg.addPath(path)
            cg.setFillColor(color(1, 0.96, 0.86, 1))
            cg.fillPath()
            cg.addPath(path)
            cg.setStrokeColor(color(0.07, 0.05, 0.05, 1))
            cg.setLineWidth(5)
            cg.strokePath()
        })
    }

    // MARK: - Moving things

    /// Runs `step` from 0 to 1 over `duration` seconds of the scene's own clock.
    func tween(_ duration: Float, ease: @escaping (Float) -> Float = LairEase.linear, _ step: @escaping (Float) -> Void) async {
        guard !closed else { step(ease(1)); return }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            tweens.append(Tween(t: 0, duration: max(duration, 0.001), ease: ease, step: step, done: { cont.resume() }))
        }
    }

    func wait(_ seconds: Float) async { await tween(seconds) { _ in } }

    /// The screen is gone: let everyone who waits go.
    func close() {
        closed = true
        let pending = tweens
        tweens.removeAll()
        for t in pending { t.step(t.ease(1)); t.done() }
    }

    func spray(at p: LairPoint, count: Int, speed: Float = 420, radius: Float = 6, color: SIMD3<Float>? = nil, up: Bool = false) {
        for _ in 0..<count {
            let a = up ? -.pi / 2 + Float.random(in: -0.9...0.9) : Float.random(in: 0...(2 * .pi))
            let v = Float.random(in: 0.3...1) * speed
            let c = color ?? (Bool.random() ? [0.55, 0.063, 0.075] : [0.36, 0.035, 0.047])
            drops.append(Drop(p: p, v: [cos(a) * v, sin(a) * v], r: .random(in: 1.5...max(radius, 1.6)),
                              life: .random(in: 0.5...1.1), color: c, gravity: 1100, spark: false))
        }
        if drops.count > 320 { drops.removeFirst(drops.count - 320) }
    }

    func sparks(at p: LairPoint, count: Int, color: SIMD3<Float>) {
        for _ in 0..<count {
            drops.append(Drop(p: p, v: [.random(in: -360...360), .random(in: -360...80)], r: .random(in: 1.2...2.6),
                              life: 0.5, color: color, gravity: 260, spark: true))
        }
    }

    /// Blood on the glass between the player and the scene.
    func splat(at p: LairPoint, size: Float, life: Float = 4) {
        splats.append(Splat(p: p, size: size * 3.1, kind: Float.random(in: 0...1) < 0.6 ? 1 : 2, flip: .random(),
                            turn: .random(in: -0.25...0.25), life: life))
        if splats.count > 11 { splats.removeFirst() }
    }

    func slash(at p: LairPoint, length: Float = 380) {
        slashes.append(Slash(p: p, angle: Float.random(in: -0.9...0.9) + (Bool.random() ? .pi : 0), length: length))
    }

    func addMaggot(at p: LairPoint, thrown v: LairPoint = .zero, airborne: Float = 0, life: Float = .infinity, girth: Float? = nil) {
        guard maggots.count < 46 else { return }
        let mutant = Float.random(in: 0...1) < 0.22
        maggots.append(LairMaggot(at: p, girth: girth ?? .random(in: 6...11), mutant: mutant,
                                  heading: .random(in: 0...(2 * .pi)), velocity: v, airborne: airborne, life: life))
    }

    func clearBlood() { splats.removeAll(); drops.removeAll(); slashes.removeAll() }

    // MARK: - Where things are

    var paintingAspect: Float {
        guard let t = textures["room"] else { return 0.738 }
        return Float(t.width) / Float(t.height)
    }

    /// Short phones see a little more of the room, so she keeps her head.
    private var viewWidth: Float { stage.width * pow(max(1, 1.95 / (size.y / size.x)), 0.75) }

    private var camera: SIMD4<Float> {
        let vw = viewWidth, asp = paintingAspect
        let perPoint = vw / size.x
        let u = stage.centre - jolt.x * perPoint
        let v = (size.y / 2 - jolt.y) * perPoint * asp + stage.rise
        return SIMD4<Float>(u, v, vw, zoom)
    }

    /// A spot of the painting on screen (near the vanishing point, where depth plays no part).
    func onScreen(u: Float, v: Float) -> LairPoint {
        let cam = camera, asp = paintingAspect
        let f = stage.focus
        let x = f.x + (u - f.x) * zoom, y = f.y + (v - f.y) * zoom
        let perUnit = size.x / cam.z
        let sx = (x - cam.x) * perUnit + size.x / 2
        let sy = (y - cam.y) / asp * perUnit + size.y / 2
        return LairPoint(sx, sy)
    }

    func points(_ share: Float) -> Float { share / paintingAspect / viewWidth * size.x * zoom }

    /// A height on the guardian's body, 0 at the feet, 1 at the crown.
    func onFigure(_ share: Float, side: Float = 0) -> LairPoint {
        onScreen(u: figure.u + side, v: figure.v - figure.height * share)
    }

    // MARK: - Tick

    func tick(_ raw: Double) {
        let dt = Float(min(max(raw, 0), 0.05))
        clock += dt
        shake = max(0, shake - dt * shake * 5 - dt * 2)
        let sway = sin(clock * 71) + sin(clock * 47) * 0.6
        let kick = GraphicsLoad.shakes ? shake : 0
        jolt = LairPoint(sway * kick, cos(clock * 63) * kick)
        flash = max(0, flash - dt * 3.4)
        wound += (woundRest - wound) * min(1, dt * 3)
        hearthRadius += (hearthTarget - hearthRadius) * (1 - exp(-dt * 6))

        var i = 0
        var finished: [() -> Void] = []
        while i < tweens.count {
            tweens[i].t += dt
            let t = tweens[i]
            let k = min(1, t.t / t.duration)
            t.step(t.ease(k))
            if k >= 1 { finished.append(t.done); tweens.remove(at: i) } else { i += 1 }
        }
        finished.forEach { $0() }
        onTick?(dt)

        for key in DieKey.allCases where dice[key]?.hovering == true {
            dice[key]?.spin += [dt * 13, dt * 10, 0]
        }

        if let fire {
            let before = flameAt
            flameAt += (fire - flameAt) * (1 - exp(-dt * 16))
            let drift = (flameAt.x - before.x) / max(dt, 0.001)
            flameDrift += (max(-900, min(900, drift)) / 900 - flameDrift) * min(1, dt * 8)
            if Float.random(in: 0...1) < dt * 14 {
                let p = flameAt + LairPoint(Float.random(in: -7...7), -18)
                let v = LairPoint(Float.random(in: -20...20), Float.random(in: -90 ... -30))
                drops.append(Drop(p: p, v: v, r: .random(in: 0.8...1.8), life: .random(in: 0.5...1.2),
                                  color: SIMD3<Float>(1, 0.62, 0.24), gravity: -40, spark: true))
            }
        }
        let look = fire ?? size / 2
        let leanTo = (look / size - 0.5) * LairPoint(0.06, 0.02)
        lean += (leanTo - lean) * min(1, dt * 4)

        stepMaggots(dt)
        for i in drops.indices {
            drops[i].life -= dt
            drops[i].v.y += drops[i].gravity * dt
            drops[i].p += drops[i].v * dt
        }
        drops.removeAll { $0.life <= 0 }
        for i in splats.indices { splats[i].age += dt }
        splats.removeAll { $0.age > $0.life }
        for i in slashes.indices { slashes[i].age += dt }
        slashes.removeAll { $0.age > 0.2 }
        for i in motes.indices {
            motes[i].p.y -= dt * 7 * motes[i].depth
            motes[i].p.x += sin(clock * 0.6 + motes[i].phase) * dt * 9
            if motes[i].p.y < -5 { motes[i].p = [.random(in: 0...size.x), size.y + 5] }
        }
    }

    private func stepMaggots(_ dt: Float) {
        if maggots.count < strays, Float.random(in: 0...1) < dt * 1.1 {
            let side = Int.random(in: 0..<3)
            let y = Float.random(in: 140...max(141, size.y * 0.7))
            switch side {
            case 0: addMaggot(at: LairPoint(-24, y))
            case 1: addMaggot(at: LairPoint(size.x + 24, y))
            default: addMaggot(at: LairPoint(Float.random(in: 0...size.x), -24))
            }
        }
        let resting = dice.values.filter { $0.alpha > 0.5 }.map { SIMD3<Float>($0.home.x, $0.home.y, $0.size / 2) }
        let world = LairMaggot.World(size: size, fire: fire == nil ? nil : flameAt, dice: resting, floor: floorOfTheScene, clock: clock)
        var kept: [LairMaggot] = []
        kept.reserveCapacity(maggots.count)
        for var m in maggots {
            switch m.step(dt, in: world) {
            case .alive: kept.append(m)
            case .landed:
                if m.girth > 6, Bool.random() {
                    spray(at: m.middle, count: 3, speed: 120, radius: 3, color: Self.goo)
                    onCue?(.maggotLands)
                }
                kept.append(m)
            case .burst:
                spray(at: m.middle, count: 12 + Int(m.girth), speed: 260, radius: m.girth * 0.5, color: Self.goo)
                spray(at: m.middle, count: 6, speed: 200, radius: m.girth * 0.35)
                splat(at: m.middle, size: m.girth * 1.7, life: 3)
                onCue?(.maggotBursts)
            case .gone: break
            }
        }
        maggots = kept
    }

    static let goo = SIMD3<Float>(0.55, 0.54, 0.27)

    // MARK: - Draw

    private struct Vertex {
        var position: SIMD4<Float>
        var uv: SIMD4<Float>
        var color: SIMD4<Float>
    }

    private struct Frame {
        var res: SIMD4<Float>
        var torch: SIMD4<Float>
        var lampAt: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
        var lampColor: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
        var fx: SIMD4<Float>
    }

    private struct Room {
        var cam: SIMD4<Float>
        var focus: SIMD4<Float>
        var mist: SIMD4<Float>
        var grade: SIMD4<Float>
        var look: SIMD4<Float>
    }

    private struct Paint {
        var tint = SIMD4<Float>.zero
        /// alpha, silhouette, breath, ambient
        var a: SIMD4<Float>
        init(alpha: Float = 1, silhouette: Float = 0, breath: Float = 0, ambient: Float = 0.6, tint: SIMD3<Float> = .zero) {
            a = [alpha, silhouette, breath, ambient]
            self.tint = SIMD4(tint, 0)
        }
    }

    /// Paints the frame into `pass`; `present` runs on the command buffer before it is committed.
    @discardableResult
    func draw(pass: MTLRenderPassDescriptor, scale: Float, present: (MTLCommandBuffer) -> Void) -> MTLCommandBuffer? {
        gate.wait()
        guard let commands = queue.makeCommandBuffer() else { gate.signal(); return nil }
        let gate = self.gate
        commands.addCompletedHandler { _ in gate.signal() }
        arena = (arena + 1) % arenas.count
        arenaOffset = 0
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let e = commands.makeRenderCommandEncoder(descriptor: pass) else { commands.commit(); return commands }

        var frame = makeFrame(scale)
        e.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 1)
        e.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 1)
        drawRoom(e)
        drawFigure(e)
        drawProps(e)
        drawMotes(e)
        // Crawling ones go under the dice, so a face is never hidden.
        drawMaggots(e, flying: false)
        drawDice(e)
        drawMaggots(e, flying: true)
        drawBlood(e)
        drawTorch(e)
        if dark > 0 {
            piece(e, "drop", quad(centre: size / 2, half: size, uv: [0.75, 0.5, 0.75, 0.5], color: [0, 0, 0, 1]), Paint(alpha: min(1, dark), silhouette: 0, ambient: 0))
        }
        e.endEncoding()
        present(commands)
        commands.commit()
        return commands
    }

    private var hearthAt: LairPoint { stage.torchLeads ? flameAt - LairPoint(0, 14) : LairPoint(size.x / 2, size.y * 0.48) }

    private func makeFrame(_ scale: Float) -> Frame {
        let flicker = 1 + 0.05 * sin(clock * 13) + 0.035 * sin(clock * 31.7)
        // One light over the fight; the flame in the hand is a second, nearer one.
        let hearth = SIMD4<Float>(hearthAt.x, hearthAt.y, hearthRadius * flicker, 1)
        let flame = SIMD4<Float>(flameAt.x, flameAt.y - 14, 150 * flicker, fire == nil ? 0 : stage.torchLeads ? 0.3 : 0.9)
        return Frame(res: [size.x, size.y, clock.truncatingRemainder(dividingBy: 600), scale], torch: hearth,
                     lampAt: (SIMD4(lamp.at.x, lamp.at.y, lamp.radius, lamp.strength), flame, .zero),
                     lampColor: (SIMD4(lamp.color, 0), [1, 0.55, 0.2, 0], .zero),
                     fx: [flash, wound, 0, 0])
    }

    private func drawRoom(_ e: MTLRenderCommandEncoder) {
        guard let painting = textures["room"] else { return }
        var room = Room(cam: camera, focus: [stage.focus.x, stage.focus.y, lean.x, lean.y], mist: stage.mist,
                        grade: [paintingAspect, stage.exposure, stage.slate, walls], look: [1, 0, 0, 0])
        e.setRenderPipelineState(roomPipeline)
        e.setFragmentBytes(&room, length: MemoryLayout<Room>.stride, index: 2)
        e.setFragmentTexture(painting, index: 0)
        submit(e, quad(centre: size / 2, half: size / 2))
    }

    private func drawFigure(_ e: MTLRenderCommandEncoder) {
        guard let art = textures["figure"], figure.alpha > 0 else { return }
        let foot = onScreen(u: figure.u, v: figure.v)
        let h = points(figure.height)
        let w = h * Float(art.width) / Float(art.height) * figure.stretch
        let c = cos(figure.turn), s = sin(figure.turn)
        func corner(_ x: Float, _ y: Float) -> SIMD4<Float> {
            let dx = x * c - y * s, dy = x * s + y * c
            return SIMD4<Float>(foot.x + dx, foot.y + dy, 1, 0)
        }
        let white = SIMD4<Float>(repeating: 1)
        let a = Vertex(position: corner(-w / 2, -h), uv: [0, 0, 0, 0], color: white)
        let b = Vertex(position: corner(w / 2, -h), uv: [1, 0, 0, 0], color: white)
        let d = Vertex(position: corner(-w / 2, 0), uv: [0, 1, 0, 0], color: white)
        let f = Vertex(position: corner(w / 2, 0), uv: [1, 1, 0, 0], color: white)
        var paint = Paint(alpha: figure.alpha, breath: figure.breath, ambient: 0.36, tint: figure.burn)
        e.setRenderPipelineState(figurePipeline)
        e.setFragmentBytes(&paint, length: MemoryLayout<Paint>.stride, index: 2)
        e.setFragmentTexture(art, index: 0)
        submit(e, [a, b, d, d, b, f])
    }

    private func drawProps(_ e: MTLRenderCommandEncoder) {
        for p in props where p.alpha > 0.01 {
            guard let art = textures[p.art] else { continue }
            let at: LairPoint, h: Float
            switch p.spot {
            case .room(let u, let v, let height): at = onScreen(u: u, v: v); h = points(height)
            case .glass(let point, let height): at = point + jolt; h = height
            }
            let w = h * Float(art.width) / Float(art.height)
            let c = cos(p.turn), s = sin(p.turn)
            func corner(_ i: Float, _ j: Float) -> Vertex {
                let x = (i - p.anchor.x) * w, y = (j - p.anchor.y) * h
                let place = SIMD4<Float>(at.x + x * c - y * s, at.y + x * s + y * c, 1, 0)
                return Vertex(position: place, uv: [i, j, 0, 0], color: SIMD4(repeating: 1))
            }
            let a = corner(0, 0), b = corner(1, 0), d = corner(0, 1), f = corner(1, 1)
            var paint = Paint(alpha: p.alpha, silhouette: p.shade, breath: p.breath, ambient: p.ambient, tint: p.burn)
            e.setRenderPipelineState(figurePipeline)
            e.setFragmentBytes(&paint, length: MemoryLayout<Paint>.stride, index: 2)
            e.setFragmentTexture(art, index: 0)
            submit(e, [a, b, d, d, b, f])
        }
        guard let eyes, eyes.open > 0.02 else { return }
        let s = points(eyes.size)
        for spot in eyes.at {
            let p = onScreen(u: spot.x, v: spot.y)
            let tall = s * 1.3 * eyes.open
            piece(e, "glow", quad(centre: p, half: [s * 4, s * 2.6 * eyes.open], color: [1, 0.35, 0.06, 0.55]), Paint(ambient: 1.2))
            piece(e, "glow", quad(centre: p, half: [s * 1.7, tall], color: [1, 0.82, 0.25, 1]), Paint(ambient: 1.4))
            piece(e, "glow", quad(centre: p, half: [s * 0.35, tall * 0.8], color: [0.05, 0.01, 0.01, 1]), Paint(ambient: 1))
        }
    }

    private func drawMotes(_ e: MTLRenderCommandEncoder) {
        var v: [Vertex] = []
        for m in motes {
            let near = 1 - simd_distance(m.p, stage.torchLeads ? hearthAt : size / 2) / max(hearthRadius, 1)
            guard near > 0 else { continue }
            v += quad(centre: m.p, half: LairPoint(repeating: m.depth * 1.6), color: [1, 0.86, 0.63, near * 0.5])
        }
        piece(e, "glow", v, Paint(ambient: 1.2))
    }

    // MARK: Dice

    /// Turns server face i toward the player.
    private static let facing: [simd_quatf] = [
        simd_quatf(angle: 0, axis: [0, 1, 0]), simd_quatf(angle: .pi, axis: [0, 1, 0]),
        simd_quatf(angle: -.pi / 2, axis: [0, 1, 0]), simd_quatf(angle: .pi / 2, axis: [0, 1, 0]),
        simd_quatf(angle: .pi / 2, axis: [1, 0, 0]), simd_quatf(angle: -.pi / 2, axis: [1, 0, 0]),
    ]
    private static let corners: [[SIMD3<Float>]] = facing.map { q in
        let back = q.inverse
        let front: [SIMD3<Float>] = [[-1, 1, 1], [1, 1, 1], [-1, -1, 1], [1, -1, 1]]
        return front.map { back.act($0) }
    }
    private static let normals: [SIMD3<Float>] = facing.map { $0.inverse.act([0, 0, 1]) }

    private func mesh(_ die: LairDie, grow: Float, lit: Bool) -> [Vertex] {
        let spin = simd_quatf(angle: die.spin.z, axis: [0, 0, 1]) * simd_quatf(angle: die.spin.y, axis: [0, 1, 0]) * simd_quatf(angle: die.spin.x, axis: [1, 0, 0])
        let pose = simd_quatf(angle: -0.36, axis: [1, 0, 0]) * simd_quatf(angle: die.lean, axis: [0, 1, 0])
        let turn = pose * spin * Self.facing[max(0, min(5, die.face))]
        let half = die.size * 0.5 * grow * die.scale * (1 + die.height / 520)
        let centre = LairPoint(die.at.x, die.at.y - die.height) + jolt
        var out: [Vertex] = []
        for f in 0..<6 {
            let p: [SIMD4<Float>] = Self.corners[f].map { corner in
                let q = turn.act(corner) * half
                let w = 1 - q.z / 520
                return [centre.x + q.x / w, centre.y - q.y / w, w, 0]
            }
            let ab = p[1] - p[0], ac = p[2] - p[0]
            guard ab.x * ac.y - ab.y * ac.x > 0 else { continue }   // turned away
            let n = turn.act(Self.normals[f])
            let light = lit ? 0.5 + 0.78 * max(0, simd_dot(n, [-0.3, 0.5, 0.78])) : 1
            let color = SIMD4<Float>(light, light, light, 1)
            let u0 = (Float(f) + 0.008) / 6, u1 = (Float(f) + 0.992) / 6
            let a = Vertex(position: p[0], uv: [u0, 0.006, 0, 0], color: color)
            let b = Vertex(position: p[1], uv: [u1, 0.006, 0, 0], color: color)
            let c = Vertex(position: p[2], uv: [u0, 0.994, 0, 0], color: color)
            let d = Vertex(position: p[3], uv: [u1, 0.994, 0, 0], color: color)
            out += [a, b, c, c, b, d]
        }
        return out
    }

    /// Drawn later = nearer: whatever flies passes over whatever lies.
    private static func rank(_ die: LairDie) -> Float { die.height + (die.flying ? 1000 * die.scale : 0) }

    private func drawDice(_ e: MTLRenderCommandEncoder) {
        let visible = DieKey.allCases.compactMap { key -> (DieKey, LairDie)? in
            guard let die = dice[key], die.alpha > 0.01 else { return nil }
            return (key, die)
        }
        for (_, die) in visible where !die.flying {
            let r = die.size * 0.82 * die.scale * (1 + die.height / 260)
            let at = die.at + jolt + LairPoint(5, die.size * 0.24)
            let alpha = die.alpha * max(0.15, min(0.85, 1 - die.height / 420))
            piece(e, "shadow", quad(centre: at, half: LairPoint(r, r * 0.68)), Paint(alpha: alpha, silhouette: 1))
        }
        for (key, die) in visible.sorted(by: { Self.rank($0.1) < Self.rank($1.1) }) {
            guard let art = diceArt[key] else { continue }
            piece(e, art, mesh(die, grow: 1.075, lit: false), Paint(alpha: die.alpha, silhouette: 1))
            piece(e, art, mesh(die, grow: 1, lit: true),
                  Paint(alpha: die.alpha, ambient: 0.92, tint: SIMD3<Float>(0.9, 0.62, 0.2) * die.glow))
        }
    }

    // MARK: Maggots

    private func strip(_ r: LairRibbon, into out: inout [Vertex]) {
        var previous: (Vertex, Vertex)?
        let color = SIMD4<Float>(r.shade, r.shade, r.shade, 1)
        for i in r.points.indices {
            let d = r.points[min(r.points.count - 1, i + 1)] - r.points[max(0, i - 1)]
            let l = max(simd_length(d), 0.001)
            let n = LairPoint(-d.y, d.x) / l * r.widths[i]
            let p = r.points[i]
            let a = Vertex(position: [p.x + n.x, p.y + n.y, 1, 0], uv: [r.us[i], 1, 0, 0], color: color)
            let b = Vertex(position: [p.x - n.x, p.y - n.y, 1, 0], uv: [r.us[i], 0, 0, 0], color: color)
            if let (pa, pb) = previous { out += [pa, pb, a, a, pb, b] }
            previous = (a, b)
        }
    }

    private func drawMaggots(_ e: MTLRenderCommandEncoder, flying: Bool) {
        var slime: [Vertex] = [], shade: [Vertex] = [], plain: [Vertex] = [], mutants: [Vertex] = []
        for m in maggots where (m.airborne > 0) == flying {
            if let trail = m.slime { strip(trail, into: &slime) }
            strip(m.body(offset: m.airborne > 0 ? [12, 22] : [3, 6]), into: &shade)
            if m.mutant { strip(m.body(), into: &mutants) } else { strip(m.body(), into: &plain) }
        }
        piece(e, "slime", slime, Paint(alpha: 0.5, ambient: 0.8))
        piece(e, "maggot", shade, Paint(alpha: 0.42, silhouette: 1))
        piece(e, "maggot", plain, Paint(ambient: 0.92))
        piece(e, "mutant", mutants, Paint(ambient: 1))
    }

    // MARK: Blood, sparks, torch

    private func drawBlood(_ e: MTLRenderCommandEncoder) {
        for s in splats {
            guard let art = textures["blood\(s.kind)"] else { continue }
            let grown = LairEase.out(min(1, s.age * 9))
            let h = s.size * (0.55 + 0.45 * grown) * (1 + s.age * 0.03)
            let w = h * Float(art.width) / Float(art.height)
            let alpha = min(1, max(0, (s.life - s.age) / 1.6))
            piece(e, art, quad(centre: s.p + LairPoint(0, h * 0.12 + s.age * 5), half: LairPoint(s.flip ? -w / 2 : w / 2, h / 2), turn: s.turn),
                  Paint(alpha: alpha, ambient: 0.8))
        }
        var wet: [Vertex] = [], hot: [Vertex] = []
        for d in drops {
            let fade = min(1, d.life * 4)
            let speed = simd_length(d.v)
            if d.spark {
                hot += quad(centre: d.p, half: LairPoint(repeating: d.r * 1.7), color: SIMD4(d.color, fade))
            } else {
                let long = d.r * (1.4 + min(2.4, speed * 0.005))
                wet += quad(centre: d.p, half: [long, d.r * 0.95], turn: atan2(d.v.y, d.v.x), color: SIMD4(d.color, fade))
            }
        }
        piece(e, "drop", wet, Paint(ambient: 1.05))
        piece(e, "glow", hot, Paint(ambient: 1.3))
        for s in slashes {
            let k = s.age / 0.2
            let long = s.length * LairEase.out(min(1, k * 2.4))
            piece(e, "slash", quad(centre: s.p, half: [long / 2, 30 * (1 - k)], turn: s.angle), Paint(alpha: 1, ambient: 1.2))
        }
    }

    private func drawTorch(_ e: MTLRenderCommandEncoder) {
        guard fire != nil, let wood = textures["torch"] else { return }
        let h: Float = 104, w = h * Float(wood.width) / Float(wood.height)
        let swing: Float = max(-0.35, min(0.35, flameDrift * 0.4))
        let turn: Float = swing - 0.16
        let c = cos(turn), s = sin(turn)
        let local = LairPoint(w * -0.2, h * 0.36)
        let centre = flameAt + LairPoint(local.x * c - local.y * s, local.x * s + local.y * c)
        piece(e, "torch", quad(centre: centre, half: [w / 2, h / 2], turn: turn), Paint(ambient: 1))
        e.setRenderPipelineState(flamePipeline)
        submit(e, quad(centre: flameAt + [2, -20], half: [27, 34], color: [-flameDrift, 0, 0, 1]))
    }

    // MARK: Triangles

    private func quad(centre: LairPoint, half: LairPoint, turn: Float = 0, uv: SIMD4<Float> = [0, 0, 1, 1],
                      color: SIMD4<Float> = SIMD4(repeating: 1)) -> [Vertex] {
        let c = cos(turn), s = sin(turn)
        func at(_ x: Float, _ y: Float, _ u: Float, _ v: Float) -> Vertex {
            let dx = x * half.x, dy = y * half.y
            let rx = dx * c - dy * s, ry = dx * s + dy * c
            return Vertex(position: SIMD4<Float>(centre.x + rx, centre.y + ry, 1, 0), uv: SIMD4<Float>(u, v, 0, 0), color: color)
        }
        let a = at(-1, -1, uv.x, uv.y), b = at(1, -1, uv.z, uv.y), d = at(-1, 1, uv.x, uv.w), f = at(1, 1, uv.z, uv.w)
        return [a, b, d, d, b, f]
    }

    private func piece(_ e: MTLRenderCommandEncoder, _ name: String, _ v: [Vertex], _ paint: Paint) {
        guard let art = textures[name] else { return }
        piece(e, art, v, paint)
    }

    private func piece(_ e: MTLRenderCommandEncoder, _ art: MTLTexture, _ v: [Vertex], _ paint: Paint) {
        guard !v.isEmpty else { return }
        var paint = paint
        e.setRenderPipelineState(piecePipeline)
        e.setFragmentBytes(&paint, length: MemoryLayout<Paint>.stride, index: 2)
        e.setFragmentTexture(art, index: 0)
        submit(e, v)
    }

    private func submit(_ e: MTLRenderCommandEncoder, _ v: [Vertex]) {
        let bytes = v.count * MemoryLayout<Vertex>.stride
        guard bytes > 0, arenaOffset + bytes <= Self.arenaBytes else { return }
        let buffer = arenas[arena]
        v.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            buffer.contents().advanced(by: arenaOffset).copyMemory(from: base, byteCount: bytes)
        }
        e.setVertexBuffer(buffer, offset: arenaOffset, index: 0)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: v.count)
        arenaOffset += (bytes + 255) & ~255
    }
}
