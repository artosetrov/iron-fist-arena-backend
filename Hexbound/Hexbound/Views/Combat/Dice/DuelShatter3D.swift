//
//  DuelShatter3D.swift
//  Hexbound
//
//  The loser's card breaking in real 3D (Art, 2026-12-20: "more realistic,
//  super realistic and volumetric — wow"). RealityKit, its own transparent
//  ARView over the duel for the length of the finale.
//
//  The card is rendered once to a texture and cut along an impact fracture
//  (rays from the point of the blow, broken by rings, clipped to the card).
//  Every piece is a solid slab: the painted face in front, blackened iron
//  behind, bronze on its broken edges — so the pieces catch the light as
//  they turn. Behind the card burns an ember plate: while it cracks the seams
//  open and the light leaks through them; at the burst a hot light flares
//  from behind, the pieces fly at the camera in slow motion, then gravity
//  takes them. No physics engine: each piece follows its own fixed path, the
//  same every time for the same fighter.
//

import Combine
import RealityKit
import SwiftUI
import UIKit
import simd

// MARK: - Fracture

/// The card cut into pieces, in card points (origin top-left, y down).
enum CardFracture {
    static func pieces(card: CGSize, seed: String) -> [[CGPoint]] {
        var rng = ShatterRNG(seed: seed)
        let impact = CGPoint(x: card.width * (0.42 + 0.16 * rng.next()),
                             y: card.height * (0.36 + 0.16 * rng.next()))
        let rays = 13
        let big = max(card.width, card.height)
        let rings: [CGFloat] = [0.11, 0.26, 0.45, 0.72, 1.7].map { $0 * big }
        var angles: [Double] = []
        var radius: [[CGFloat]] = []
        for i in 0..<rays {
            let jitter: Double = 0.15 + 0.7 * rng.next()
            let a: Double = (Double(i) + jitter) / Double(rays) * 2 * Double.pi
            angles.append(a)
        }
        angles.append(angles[0] + 2 * Double.pi)
        for _ in 0..<rays {
            var row: [CGFloat] = []
            for ring in rings {
                let k: Double = 0.78 + 0.44 * rng.next()
                row.append(ring * CGFloat(k))
            }
            radius.append(row)
        }
        radius.append(radius[0])
        func point(_ ray: Int, _ ring: Int) -> CGPoint {
            CGPoint(x: impact.x + cos(angles[ray]) * radius[ray][ring],
                    y: impact.y + sin(angles[ray]) * radius[ray][ring])
        }
        var out: [[CGPoint]] = []
        let rect = CGRect(origin: .zero, size: card)
        for i in 0..<rays {
            for k in 0..<rings.count {
                var polys: [[CGPoint]]
                if k == 0 {
                    polys = [[impact, point(i, 0), point(i + 1, 0)]]
                } else {
                    let q = [point(i, k - 1), point(i, k), point(i + 1, k), point(i + 1, k - 1)]
                    // Some outer pieces break in two along a diagonal.
                    if k >= 2, rng.next() < 0.45 {
                        polys = rng.next() < 0.5 ? [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
                                                 : [[q[0], q[1], q[3]], [q[1], q[2], q[3]]]
                    } else {
                        polys = [q]
                    }
                }
                for p in polys {
                    let clipped = clip(p, to: rect)
                    if clipped.count >= 3, abs(area(clipped)) > 18 { out.append(clipped) }
                }
            }
        }
        return out
    }

    static func area(_ p: [CGPoint]) -> CGFloat {
        var a: CGFloat = 0
        for i in 0..<p.count {
            let j = (i + 1) % p.count
            a += p[i].x * p[j].y - p[j].x * p[i].y
        }
        return a / 2
    }

    /// Sutherland–Hodgman against an axis-aligned rectangle.
    static func clip(_ poly: [CGPoint], to r: CGRect) -> [CGPoint] {
        typealias Edge = (inside: (CGPoint) -> Bool, cut: (CGPoint, CGPoint) -> CGPoint)
        func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
        let edges: [Edge] = [
            ({ $0.x >= r.minX }, { a, b in lerp(a, b, (r.minX - a.x) / (b.x - a.x)) }),
            ({ $0.x <= r.maxX }, { a, b in lerp(a, b, (r.maxX - a.x) / (b.x - a.x)) }),
            ({ $0.y >= r.minY }, { a, b in lerp(a, b, (r.minY - a.y) / (b.y - a.y)) }),
            ({ $0.y <= r.maxY }, { a, b in lerp(a, b, (r.maxY - a.y) / (b.y - a.y)) }),
        ]
        var out = poly
        for edge in edges {
            guard !out.isEmpty else { break }
            let input = out
            out = []
            for i in 0..<input.count {
                let cur = input[i], prev = input[(i + input.count - 1) % input.count]
                let ci = edge.inside(cur), pi = edge.inside(prev)
                if ci {
                    if !pi { out.append(edge.cut(prev, cur)) }
                    out.append(cur)
                } else if pi {
                    out.append(edge.cut(prev, cur))
                }
            }
        }
        return out
    }
}

/// SplitMix64 seeded from a string.
struct ShatterRNG {
    private var state: UInt64
    init(seed: String) {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in seed.utf8 { h = (h ^ UInt64(byte)) &* 0x100_0000_01b3 }
        state = h
    }
    mutating func next() -> Double {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
    mutating func float(_ lo: Float, _ hi: Float) -> Float { lo + (hi - lo) * Float(next()) }
}

// MARK: - Scene

@MainActor
final class CardShatterScene {
    /// Card face texture + where the card sits, in the overlay's points.
    struct Setup {
        let image: CGImage
        let cardSize: CGSize
        let center: CGPoint
        let viewSize: CGSize
        let seed: String
        let won: Bool
    }

    let view: ARView
    private let root = AnchorEntity(world: .zero)
    private let camera = PerspectiveCamera()
    private let backLight = PointLight()
    private var glow: ModelEntity?
    private var glowMaterial = UnlitMaterial()
    private var pieces: [Piece] = []
    private var sub: Cancellable?
    private var elapsed: Double = 0
    private var cameraHome: SIMD3<Float> = .zero
    /// Seconds after `begin()` at which the card bursts.
    private var burstAt: Double = 0.53
    private var running = false

    private struct Piece {
        let entity: ModelEntity
        let home: SIMD3<Float>
        let crackOffset: SIMD3<Float>
        let crackAxis: SIMD3<Float>
        let velocity: SIMD3<Float>
        let axis: SIMD3<Float>
        let spin: Float
    }

    /// World units per point, and the world's gravity for this card.
    private var unit: Float = 0.001
    private var cardWorld: SIMD2<Float> = .zero

    init?(_ s: Setup) {
        let v = ARView(frame: CGRect(origin: .zero, size: s.viewSize), cameraMode: .nonAR,
                       automaticallyConfigureSession: false)
        v.environment.background = .color(.clear)
        v.isOpaque = false
        v.backgroundColor = .clear
        v.renderOptions.formUnion([.disableMotionBlur, .disableDepthOfField, .disableCameraGrain,
                                   .disablePersonOcclusion, .disableAREnvironmentLighting])
        view = v
        guard build(s) else { return nil }
    }

    private func build(_ s: Setup) -> Bool {
        guard s.viewSize.height > 0,
              let texture = try? TextureResource.generate(from: s.image, options: .init(semantic: .color))
        else { return false }

        // Camera: 30° vertical field at distance 2 — the view's height in world units.
        let distance: Float = 2
        camera.camera.fieldOfViewInDegrees = 30
        cameraHome = [0, 0, distance]
        camera.position = cameraHome
        root.addChild(camera)
        let visibleHeight = 2 * distance * tan(Float.pi / 12)
        unit = visibleHeight / Float(s.viewSize.height)

        let w = Float(s.cardSize.width) * unit, h = Float(s.cardSize.height) * unit
        cardWorld = [w, h]
        let cx = Float(s.center.x - s.viewSize.width / 2) * unit
        let cy = Float(s.viewSize.height / 2 - s.center.y) * unit
        let center = SIMD3<Float>(cx, cy, 0)
        let thickness = w * 0.045

        // Light: warm key from the upper left, cold rim, and the furnace behind.
        let key = DirectionalLight()
        key.light.color = UIColor(red: 1, green: 0.9, blue: 0.78, alpha: 1)
        key.light.intensity = 2600
        key.look(at: center, from: center + [-1.2, 1.6, 2.2], relativeTo: nil)
        root.addChild(key)
        let rim = DirectionalLight()
        rim.light.color = UIColor(red: 0.55, green: 0.65, blue: 1, alpha: 1)
        rim.light.intensity = 900
        rim.look(at: center, from: center + [1.6, -0.4, 1.0], relativeTo: nil)
        root.addChild(rim)
        backLight.light.color = s.won ? UIColor(red: 1, green: 0.82, blue: 0.4, alpha: 1)
                                      : UIColor(red: 1, green: 0.38, blue: 0.16, alpha: 1)
        backLight.light.intensity = 0
        backLight.light.attenuationRadius = 3
        backLight.position = center + [0, 0, -thickness * 4]
        root.addChild(backLight)

        // The furnace showing through the cracks.
        glowMaterial.color = .init(tint: backLight.light.color)
        glowMaterial.blending = .transparent(opacity: .init(floatLiteral: 0))
        let plate = ModelEntity(mesh: .generatePlane(width: w * 0.9, height: h * 0.9), materials: [glowMaterial])
        plate.position = center + [0, 0, -thickness * 0.9]
        root.addChild(plate)
        glow = plate

        var face = PhysicallyBasedMaterial()
        face.baseColor = .init(tint: .white, texture: .init(texture))
        face.roughness = 0.55
        face.metallic = 0.05
        face.clearcoat = 0.35
        face.clearcoatRoughness = 0.25
        var back = PhysicallyBasedMaterial()
        back.baseColor = .init(tint: UIColor(red: 0.09, green: 0.08, blue: 0.08, alpha: 1))
        back.roughness = 0.45
        back.metallic = 0.7
        var edge = PhysicallyBasedMaterial()
        edge.baseColor = .init(tint: UIColor(red: 0.62, green: 0.46, blue: 0.24, alpha: 1))
        edge.roughness = 0.28
        edge.metallic = 1.0

        var rng = ShatterRNG(seed: s.seed + "-motion")
        let polygons = CardFracture.pieces(card: s.cardSize, seed: s.seed)
        guard !polygons.isEmpty else { return false }
        let impact = SIMD2<Float>(0, 0)
        for poly in polygons {
            // Card points → world, relative to the card centre (y up).
            let halfW = Float(s.cardSize.width / 2), halfH = Float(s.cardSize.height / 2)
            let cardW = Float(s.cardSize.width), cardH = Float(s.cardSize.height)
            var pts: [SIMD2<Float>] = []
            var uvs: [SIMD2<Float>] = []
            for q in poly {
                let px = Float(q.x), py = Float(q.y)
                pts.append(SIMD2<Float>((px - halfW) * unit, (halfH - py) * unit))
                uvs.append(SIMD2<Float>(px / cardW, 1 - py / cardH))
            }
            if signedArea(pts) < 0 { pts.reverse(); uvs.reverse() }   // counter-clockwise from the front
            let c = pts.reduce(SIMD2<Float>.zero, +) / Float(pts.count)
            guard let mesh = slab(pts.map { $0 - c }, uvs: uvs, thickness: thickness) else { continue }
            let e = ModelEntity(mesh: mesh, materials: [face, back, edge])
            let home = center + SIMD3<Float>(c.x, c.y, 0)
            e.position = home
            root.addChild(e)

            var dir: SIMD2<Float> = c - impact
            let len: Float = max(simd_length(dir), 0.0001)
            dir /= len
            let reach: Float = len / max(w, h)                // 0 at the blow, ~0.7 at the corners
            let speed: Float = visibleHeight * rng.float(0.55, 1.05) * (0.7 + reach)
            let toCamera: Float = visibleHeight * rng.float(0.25, 0.95) * (1.2 - reach)
            let ca = SIMD3<Float>(rng.float(-1, 1), rng.float(-1, 1), rng.float(-0.3, 0.3))
            let crackAxis: SIMD3<Float> = simd_normalize(ca + SIMD3<Float>(0.001, 0, 0))
            let push: Float = w * 0.012 * (0.4 + reach)
            let lift: Float = w * rng.float(-0.01, 0.02)
            let crackOffset = SIMD3<Float>(dir.x * push, dir.y * push, lift)
            let velocity = SIMD3<Float>(dir.x * speed, dir.y * speed + visibleHeight * 0.35, toCamera)
            let sa = SIMD3<Float>(rng.float(-1, 1), rng.float(-1, 1), rng.float(-1, 1))
            let spinAxis: SIMD3<Float> = simd_normalize(sa + SIMD3<Float>(0, 0.001, 0))
            let sign: Float = rng.next() < 0.5 ? -1 : 1
            let spin: Float = rng.float(4, 11) * sign
            pieces.append(Piece(entity: e, home: home, crackOffset: crackOffset, crackAxis: crackAxis,
                                velocity: velocity, axis: spinAxis, spin: spin))
        }
        gravity = -visibleHeight * 2.6
        view.scene.addAnchor(root)
        return true
    }

    private var gravity: Float = -3

    /// Start the clock: the seams open now, the card bursts `burstIn` seconds later.
    func begin(burstIn: Double) {
        guard !running else { return }
        running = true
        burstAt = burstIn
        elapsed = 0
        sub = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            let dt = event.deltaTime
            MainActor.assumeIsolated { self?.tick(dt) }
        }
    }

    func stop() {
        sub?.cancel()
        sub = nil
        running = false
    }

    private func tick(_ dt: TimeInterval) {
        elapsed += dt
        let t = elapsed
        if t < burstAt {
            // Cracking: the seams open a hair, the furnace shows through, the card trembles.
            let k = Float(t / burstAt)
            let ease = 1 - pow(1 - k, 3)
            let amp: Float = cardWorld.x * 0.006 * k
            let tremble = SIMD3<Float>(Float(sin(t * 83)) * amp, Float(cos(t * 71)) * amp, 0)
            for p in pieces {
                p.entity.position = p.home + p.crackOffset * ease + tremble
                p.entity.orientation = simd_quatf(angle: 0.05 * ease, axis: p.crackAxis)
            }
            setGlow(Double(0.35 + 0.5 * ease))
            backLight.light.intensity = 6000 * ease
        } else {
            // Bullet time for the first beat, then full speed.
            let r = t - burstAt
            let slow = 0.22
            let tau = Float(r < slow ? r * 0.25 : slow * 0.25 + (r - slow))
            for p in pieces {
                let start = p.home + p.crackOffset
                var pos = start + p.velocity * tau
                pos.y += 0.5 * gravity * tau * tau
                p.entity.position = pos
                p.entity.orientation = simd_quatf(angle: 0.05, axis: p.crackAxis) * simd_quatf(angle: p.spin * tau, axis: p.axis)
                // Past a second the pieces dwindle away (OpacityComponent needs iOS 18).
                let fade = Float(max(0, min(1, 1 - (r - 1.0) / 0.5)))
                p.entity.scale = SIMD3<Float>(repeating: max(0.001, fade))
            }
            // The furnace flares and dies; the camera takes the blow.
            let flare = max(0, 1 - r / 0.5)
            setGlow(flare)
            backLight.light.intensity = Float(40000 * flare)
            let shake = Float(max(0, 1 - r / 0.35))
            let jolt: Float = cardWorld.x * 0.03 * shake
            camera.position = cameraHome + SIMD3<Float>(Float(sin(r * 90)) * jolt, Float(cos(r * 77)) * jolt, 0)
            if r > 1.6 { stop() }
        }
    }

    private func setGlow(_ opacity: Double) {
        glowMaterial.blending = .transparent(opacity: .init(floatLiteral: Float(max(0, min(1, opacity)))))
        glow?.model?.materials = [glowMaterial]
    }

    private func signedArea(_ p: [SIMD2<Float>]) -> Float {
        var a: Float = 0
        for i in 0..<p.count {
            let j = (i + 1) % p.count
            a += p[i].x * p[j].y - p[j].x * p[i].y
        }
        return a / 2
    }

    /// A solid slab from a counter-clockwise polygon: face (material 0), back (1), edges (2).
    private func slab(_ pts: [SIMD2<Float>], uvs: [SIMD2<Float>], thickness: Float) -> MeshResource? {
        let n = pts.count
        let z = thickness / 2
        var pos: [SIMD3<Float>] = [], nrm: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = []
        var idx: [UInt32] = [], mats: [UInt32] = []

        // Front: fan from vertex 0.
        for i in 0..<n { pos.append([pts[i].x, pts[i].y, z]); nrm.append([0, 0, 1]); uv.append(uvs[i]) }
        for i in 1..<(n - 1) { idx += [0, UInt32(i), UInt32(i + 1)]; mats.append(0) }
        // Back: reversed.
        let b = UInt32(pos.count)
        for i in 0..<n { pos.append([pts[i].x, pts[i].y, -z]); nrm.append([0, 0, -1]); uv.append(uvs[i]) }
        for i in 1..<(n - 1) { idx += [b, b + UInt32(i + 1), b + UInt32(i)]; mats.append(1) }
        // Edges.
        for i in 0..<n {
            let a2 = pts[i], c2 = pts[(i + 1) % n]
            let d = c2 - a2
            let len = simd_length(d)
            guard len > 0.00001 else { continue }
            let out = SIMD3<Float>(d.y / len, -d.x / len, 0)
            let s = UInt32(pos.count)
            pos += [[a2.x, a2.y, z], [c2.x, c2.y, z], [c2.x, c2.y, -z], [a2.x, a2.y, -z]]
            nrm += [out, out, out, out]
            uv += [uvs[i], uvs[(i + 1) % n], uvs[(i + 1) % n], uvs[i]]
            // Outward winding: (a_f, a_b, c_b), (a_f, c_b, c_f).
            idx += [s, s + 3, s + 2, s, s + 2, s + 1]
            mats += [2, 2]
        }
        var d = MeshDescriptor(name: "shard")
        d.positions = MeshBuffers.Positions(pos)
        d.normals = MeshBuffers.Normals(nrm)
        d.textureCoordinates = MeshBuffers.TextureCoordinates(uv)
        d.primitives = .triangles(idx)
        d.materials = .perFace(mats)
        return try? MeshResource.generate(from: [d])
    }
}

// MARK: - SwiftUI

/// Hosts the scene's ARView over the duel.
struct CardShatterView: UIViewRepresentable {
    let scene: CardShatterScene
    func makeUIView(context: Context) -> ARView { scene.view }
    func updateUIView(_ uiView: ARView, context: Context) {}
}

/// Debris that the 3D pieces kick up: chips, dust and sparks from the FX set,
/// thrown from the card's centre at the burst.
struct ShatterDebris: View {
    let center: CGPoint
    let cardWidth: CGFloat
    let won: Bool
    /// Seconds since the burst.
    let t: Double

    var body: some View {
        Canvas { ctx, _ in
            var rng = ShatterRNG(seed: "debris")
            // The shock ring.
            if t < 0.5, let ring = ctx.resolveSymbol(id: "ring") {
                let k = t / 0.5
                var c = ctx
                c.opacity = 1 - k
                let d = cardWidth * (0.6 + 1.8 * k)
                c.draw(ring, in: CGRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d))
            }
            // Chips and dust.
            for i in 0..<54 {
                let isDust = i % 3 == 0
                let a = rng.next() * 2 * .pi
                let r1 = rng.next(), r2 = rng.next()
                let speed: Double = isDust ? 260 + r1 * 380 : 220 + r1 * 420
                let life: Double = isDust ? 0.5 + r2 * 0.5 : 0.7 + r2 * 0.6
                guard t < life else { continue }
                let fall: Double = isDust ? 260 * t * t : 600 * t * t
                let x: CGFloat = center.x + CGFloat(cos(a) * speed * t)
                let y: CGFloat = center.y + CGFloat(sin(a) * speed * t + fall)
                let roll = rng.next()
                let dustSize: CGFloat = cardWidth * CGFloat((0.35 + 0.4 * roll) * (0.6 + t))
                let chipSize = CGFloat(6 + 12 * roll)
                let size: CGFloat = isDust ? dustSize : chipSize
                // No dust puffs (2026-12-20, Art: "four sprite clouds look cheap"):
                // thin ember streaks along their flight instead.
                if isDust {
                    let vx = cos(a) * speed * 3.2, vy = sin(a) * speed * 3.2 + 40
                    let len: Double = 0.045 * (1 - t / life)
                    var streak = Path()
                    streak.move(to: CGPoint(x: x, y: y))
                    streak.addLine(to: CGPoint(x: x - CGFloat(vx * len), y: y - CGFloat(vy * len)))
                    var e = ctx
                    e.opacity = 1 - t / life
                    let hot = won ? DarkFantasyTheme.goldBright : DarkFantasyTheme.danger
                    e.stroke(streak, with: .color(hot), style: StrokeStyle(lineWidth: 1.6 + 1.4 * roll, lineCap: .round))
                    _ = (rng.next(), rng.next())
                    continue
                }
                guard let sym = ctx.resolveSymbol(id: "chip\(i % 4 + 1)") else { continue }
                var c = ctx
                c.opacity = (1 - t / life) * (isDust ? 0.55 : 1)
                c.translateBy(x: x, y: y)
                let r3 = rng.next(), r4 = rng.next()
                let angle: Double = r3 * 6 + t * (r4 * 10 - 5)
                c.rotate(by: .radians(angle))
                c.draw(sym, in: CGRect(x: -size / 2, y: -size / 2, width: size, height: size))
            }
            // Sparks off a winner's strike, embers off a loss.
            if t < 0.9, let sparks = ctx.resolveSymbol(id: "sparks") {
                var c = ctx
                c.opacity = 1 - t / 0.9
                let d = cardWidth * (0.9 + 0.8 * t)
                c.draw(sparks, in: CGRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d))
            }
        } symbols: {
            Image("fx-ring").resizable().tag("ring")
            Image("fx-sparks").resizable().tag("sparks")
            // One ForEach with string ids: two Int ForEach (1...3, 1...4) gave the
            // symbols duplicate ids 1–3 and crashed the finale (2026-12-20).
            ForEach(Self.debris, id: \.self) { name in
                Image("fx-\(name)").resizable().tag(name.replacingOccurrences(of: "-", with: ""))
            }
        }
        .colorMultiply(won ? DarkFantasyTheme.goldBright : .white)
        .allowsHitTesting(false)
    }
    private static let debris = ["chip-1", "chip-2", "chip-3", "chip-4"]
}
