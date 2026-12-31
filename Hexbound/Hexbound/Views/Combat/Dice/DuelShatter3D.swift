//
//  DuelShatter3D.swift
//  Hexbound
//
//  The loser's card breaking in real 3D (Art, 2026-12-20: "more realistic,
//  super realistic and volumetric — wow"). RealityKit, its own transparent
//  ARView over the duel for the length of the finale.
//
//  The card is rendered once to a texture and cut along an impact fracture
//  (rays from the point of the blow, broken by rings, clipped to the card's
//  painted outline: the frames have wings and cut corners, not a rectangle).
//  Every piece is a solid slab: the painted face in front, blackened iron
//  behind, bronze on its broken edges — so the pieces catch the light as
//  they turn. Behind the card burns an ember plate: while it cracks the seams
//  open and the light leaks through them; at the burst a hot light flares
//  from behind, the pieces fly in slow motion with their broken edges glowing,
//  a few pass right by the camera, then gravity takes them. The fire itself is
//  a shader (`DuelExplosion.metal`), drawn behind the pieces; sparks in front. No physics engine: each piece follows its own fixed path, the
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
    static func pieces(card: CGSize, outline: [CGPoint], seed: String) -> (pieces: [[CGPoint]], impact: CGPoint) {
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
                    let clipped = clip(outline, to: p)
                    if clipped.count >= 3, abs(area(clipped)) > 6 { out.append(clipped) }
                }
            }
        }
        return (out, impact)
    }

    static func area(_ p: [CGPoint]) -> CGFloat {
        var a: CGFloat = 0
        for i in 0..<p.count {
            let j = (i + 1) % p.count
            a += p[i].x * p[j].y - p[j].x * p[i].y
        }
        return a / 2
    }

    /// The outline (any shape) cut down to a convex piece: Sutherland–Hodgman.
    static func clip(_ outline: [CGPoint], to convex: [CGPoint]) -> [CGPoint] {
        let edges = area(convex) < 0 ? Array(convex.reversed()) : convex
        var out = outline
        for e in 0..<edges.count {
            guard !out.isEmpty else { break }
            let a = edges[e], b = edges[(e + 1) % edges.count]
            func side(_ q: CGPoint) -> CGFloat { (b.x - a.x) * (q.y - a.y) - (b.y - a.y) * (q.x - a.x) }
            func cut(_ p: CGPoint, _ q: CGPoint, _ sp: CGFloat, _ sq: CGFloat) -> CGPoint {
                let t = sp / (sp - sq)
                return CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t)
            }
            let input = out
            out = []
            for i in 0..<input.count {
                let cur = input[i], prev = input[(i + input.count - 1) % input.count]
                let sc = side(cur), sp = side(prev)
                if sc >= 0 {
                    if sp < 0 { out.append(cut(prev, cur, sp, sc)) }
                    out.append(cur)
                } else if sp >= 0 {
                    out.append(cut(prev, cur, sp, sc))
                }
            }
        }
        // Drop points that sit on their neighbour.
        var clean: [CGPoint] = []
        for i in 0..<out.count {
            let n = out[(i + 1) % out.count]
            if hypot(out[i].x - n.x, out[i].y - n.y) > 0.05 { clean.append(out[i]) }
        }
        return clean
    }

    /// Ear clipping for a counter-clockwise (y up) polygon of any shape.
    static func triangles(_ p: [SIMD2<Float>]) -> [(Int, Int, Int)] {
        func cross(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>) -> Float {
            (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        }
        var idx = Array(0..<p.count)
        var out: [(Int, Int, Int)] = []
        while idx.count > 3 {
            let n = idx.count
            var ear = -1, flattest = 0
            var least = Float.greatestFiniteMagnitude
            for i in 0..<n {
                let ia = idx[(i + n - 1) % n], ib = idx[i], ic = idx[(i + 1) % n]
                let a = p[ia], b = p[ib], c = p[ic]
                let turn = cross(a, b, c)
                if abs(turn) < least { least = abs(turn); flattest = i }
                guard turn > 1e-10 else { continue }
                var free = true
                for k in idx where k != ia && k != ib && k != ic {
                    let q = p[k]
                    if cross(a, b, q) > 1e-10, cross(b, c, q) > 1e-10, cross(c, a, q) > 1e-10 { free = false; break }
                }
                if free { ear = i; break }
            }
            if ear >= 0 {
                out.append((idx[(ear + n - 1) % n], idx[ear], idx[(ear + 1) % n]))
                idx.remove(at: ear)
            } else {
                idx.remove(at: flattest)   // a sliver of no area
            }
        }
        if idx.count == 3 { out.append((idx[0], idx[1], idx[2])) }
        return out
    }
}

/// The card's painted outline, traced from the alpha of its render.
enum CardOutline {
    /// Pixels traced per card point.
    private static let density: CGFloat = 2

    /// In card points, origin top-left; the plain rectangle if the trace fails.
    static func trace(_ image: CGImage, card: CGSize) -> [CGPoint] {
        let fallback = [CGPoint.zero, CGPoint(x: card.width, y: 0),
                        CGPoint(x: card.width, y: card.height), CGPoint(x: 0, y: card.height)]
        let w = Int(card.width * density), h = Int(card.height * density)
        guard w > 2, h > 2 else { return fallback }
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = px.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return fallback }
        func on(_ x: Int, _ y: Int) -> Bool {
            x >= 0 && y >= 0 && x < w && y < h && px[(y * w + x) * 4 + 3] > 190
        }

        // Walk the pixel edges with the card on the right hand, from its left
        // edge at half height.
        let row = h / 2
        guard let first = (0..<w).first(where: { on($0, row) }) else { return fallback }
        let sx = first, sy = row + 1
        var x = sx, y = sy, dx = 0, dy = -1
        var ring: [CGPoint] = []
        repeat {
            ring.append(CGPoint(x: x, y: y))
            x += dx; y += dy
            func cell(_ ox: Int, _ oy: Int) -> Bool { on(x + (ox < 0 ? -1 : 0), y + (oy < 0 ? -1 : 0)) }
            let lx = dy, ly = -dx
            if cell(dx + lx, dy + ly) {
                dx = lx; dy = ly
            } else if !cell(dx - lx, dy - ly) {
                dx = -lx; dy = -ly
            }
        } while (x != sx || y != sy) && ring.count < 40_000
        guard ring.count > 40, ring.count < 40_000 else { return fallback }

        let half = ring.count / 2
        let simple = simplify(Array(ring[0...half])).dropLast() + simplify(Array(ring[half...]) + [ring[0]]).dropLast()
        let kx = card.width / CGFloat(w), ky = card.height / CGFloat(h)
        let out = simple.map { CGPoint(x: $0.x * kx, y: $0.y * ky) }
        // A trace that lost most of the card is worse than the rectangle.
        guard out.count >= 4, abs(CardFracture.area(out)) > card.width * card.height * 0.4 else { return fallback }
        return out
    }

    /// Douglas–Peucker, without recursion.
    private static func simplify(_ p: [CGPoint]) -> [CGPoint] {
        guard p.count > 2 else { return p }
        var keep = [Bool](repeating: false, count: p.count)
        keep[0] = true; keep[p.count - 1] = true
        var stack = [(0, p.count - 1)]
        while let (lo, hi) = stack.popLast() {
            guard hi - lo > 1 else { continue }
            let a = p[lo], b = p[hi]
            let vx = b.x - a.x, vy = b.y - a.y
            let len = hypot(vx, vy)
            var far: CGFloat = 0, at = lo
            for i in (lo + 1)..<hi {
                let d = len < 0.001 ? hypot(p[i].x - a.x, p[i].y - a.y)
                                    : abs((p[i].x - a.x) * vy - (p[i].y - a.y) * vx) / len
                if d > far { far = d; at = i }
            }
            if far > 1.2 {
                keep[at] = true
                stack.append((lo, at)); stack.append((at, hi))
            }
        }
        return p.indices.filter { keep[$0] }.map { p[$0] }
    }
}

/// What the loser is torn apart by: the winner's class (Art, 2026-12-23).
/// The raw value is the shader's `k`.
enum DuelElement: Int {
    case fire, poison, arcane, storm

    init(winner: CharacterClass?) {
        switch winner {
        case .rogue: self = .poison
        case .mage: self = .arcane
        case .tank: self = .storm
        case .warrior, nil: self = .fire
        }
    }

    /// The light in the seams and the back light.
    var light: Color {
        switch self {
        case .fire: DarkFantasyTheme.blastFireLight
        case .poison: DarkFantasyTheme.blastPoisonLight
        case .arcane: DarkFantasyTheme.blastArcaneLight
        case .storm: DarkFantasyTheme.blastStormLight
        }
    }

    /// The broken edges and the sparks.
    var glow: Color {
        switch self {
        case .fire: DarkFantasyTheme.blastFireGlow
        case .poison: DarkFantasyTheme.blastPoisonGlow
        case .arcane: DarkFantasyTheme.blastArcaneGlow
        case .storm: DarkFantasyTheme.blastStormGlow
        }
    }

    /// Sparks: poison drips, magic circles and floats, storm shoots out short.
    var sparkWeight: Double { [1, 1.7, -0.12, 0.8][rawValue] }
    var sparkDrag: Double { [1, 1.25, 1, 1.7][rawValue] }
    var sparkSpeed: Double { self == .storm ? 1.5 : 1 }
    var sparkCurl: Double { self == .arcane ? 3.4 : 0 }

    /// The element's own voice over `finaleBurst`.
    var sound: SFX? {
        switch self {
        case .fire: nil
        case .poison: .combatPoison
        case .arcane: .magicShimmer
        case .storm: .thunderRumble
        }
    }
}

/// What hangs in the air when the card is gone: the loser's race.
struct DuelRemains {
    let color: Color
    /// Upward speed (negative: it falls) and size, of the usual embers.
    let rise: Double
    let size: Double

    /// Skins are named `<origin>_<m|f>_<look>`; a bot without one leaves embers.
    init(avatar: String?) {
        let origin = avatar?.split(separator: "_").first.flatMap { CharacterOrigin(rawValue: String($0)) }
        let look: (Color, Double, Double)
        switch origin {
        case .human: look = (DarkFantasyTheme.goldBright, 1, 1)
        case .orc: look = (DarkFantasyTheme.hpBlood, -1.5, 1.5)          // blood drips
        case .skeleton: look = (DarkFantasyTheme.blastStormLight, 1.3, 1.9) // souls leave
        case .demon: look = (DarkFantasyTheme.glowEmber, 2, 1.1)          // hell fire climbs
        case .dogfolk: look = (DarkFantasyTheme.classWarrior, 0.55, 1.2)
        case nil: look = (DarkFantasyTheme.goldBright, 1, 1)
        }
        color = look.0
        rise = look.1
        size = look.2
    }
}

/// The clock of the burst, shared by the pieces, the fire and the sparks.
enum DuelBlast {
    /// Seconds of motion after `r` real seconds: the first beat at full speed so
    /// the blow reads, then bullet time, then back up to speed.
    static func motion(_ r: Double) -> Double {
        let kick = 0.045, slow = 0.30, rate = 0.20, ramp = 0.18
        guard r > kick else { return r }
        let x = r - kick
        guard x > slow else { return kick + x * rate }
        let u = min(x - slow, ramp)
        return kick + slow * rate + rate * u + (1 - rate) * u * u / (2 * ramp) + max(0, x - slow - ramp)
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

// MARK: - The pieces

/// Card face texture + where the card sits, in the overlay's points.
struct ShatterSetup: @unchecked Sendable {
    let image: CGImage
    let cardSize: CGSize
    let center: CGPoint
    let viewSize: CGSize
    let seed: String
    let element: DuelElement
}

/// The card's place in the world of its view: the camera stands at `distance` and sees 30° from top to bottom.
struct ShatterSpace: Sendable {
    static let distance: Float = 2
    /// World units per point, and the view's height in them.
    let unit: Float, height: Float
    /// The card.
    let w: Float, h: Float
    let center: SIMD3<Float>
    var thickness: Float { w * 0.045 }

    init(_ s: ShatterSetup) {
        height = 2 * Self.distance * tan(Float.pi / 12)
        unit = height / Float(max(1, s.viewSize.height))
        w = Float(s.cardSize.width) * unit
        h = Float(s.cardSize.height) * unit
        center = SIMD3<Float>(Float(s.center.x - s.viewSize.width / 2) * unit, Float(s.viewSize.height / 2 - s.center.y) * unit, 0)
    }
}

/// The card cut up. All of it is arithmetic, so none of it is done on the main thread; RealityKit gets
/// the pieces from `CardShatterScene`.
struct CardCut: @unchecked Sendable {
    /// What a mesh is made of.
    struct Slab {
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = [], materials: [UInt32] = []
    }

    struct Piece {
        /// Its mesh, one of `slabs`; the splinters share eight.
        let slab: Int
        let home: SIMD3<Float>
        let crackOffset: SIMD3<Float>
        let crackAxis: SIMD3<Float>
        let velocity: SIMD3<Float>
        let axis: SIMD3<Float>
        let spin: Float
        /// Splinters: not there until the burst.
        var crumb = false
    }

    /// The render on a bronze ground: where the outline runs a hair wide of the
    /// paint, the rim is bronze and not the black of empty pixels.
    let face: CGImage
    /// The furnace that shows through the cracks.
    private(set) var plate: Slab?
    private(set) var slabs: [Slab] = []
    private(set) var pieces: [Piece] = []

    init(_ s: ShatterSetup, in space: ShatterSpace) {
        face = Self.backed(s.image)
        let unit = space.unit, w = space.w, h = space.h, center = space.center, thickness = space.thickness
        let visibleHeight = space.height
        // Card points → world, relative to the card centre (y up).
        let halfW = Float(s.cardSize.width / 2), halfH = Float(s.cardSize.height / 2)
        let cardW = Float(s.cardSize.width), cardH = Float(s.cardSize.height)

        let outline = CardOutline.trace(s.image, card: s.cardSize)
        plate = Self.flat(outline.map { p in
            SIMD2<Float>((Float(p.x) - halfW) * unit, (halfH - Float(p.y)) * unit) * 0.97
        })

        var rng = ShatterRNG(seed: s.seed + "-motion")
        let cut = CardFracture.pieces(card: s.cardSize, outline: outline, seed: s.seed)
        let polygons = cut.pieces
        guard !polygons.isEmpty else { return }
        let impact = SIMD2<Float>((Float(cut.impact.x) - halfW) * unit, (halfH - Float(cut.impact.y)) * unit)
        var passing = 0
        for poly in polygons {
            var pts: [SIMD2<Float>] = []
            var uvs: [SIMD2<Float>] = []
            for q in poly {
                let px = Float(q.x), py = Float(q.y)
                pts.append(SIMD2<Float>((px - halfW) * unit, (halfH - py) * unit))
                uvs.append(SIMD2<Float>(px / cardW, 1 - py / cardH))
            }
            if Self.signedArea(pts) < 0 { pts.reverse(); uvs.reverse() }   // counter-clockwise from the front
            let c = pts.reduce(SIMD2<Float>.zero, +) / Float(pts.count)
            guard let slab = Self.slab(pts.map { $0 - c }, uvs: uvs, thickness: thickness) else { continue }

            var dir: SIMD2<Float> = c - impact
            let len: Float = max(simd_length(dir), 0.0001)
            dir /= len
            let reach: Float = len / max(w, h)                // 0 at the blow, ~0.7 at the corners
            let speed: Float = visibleHeight * rng.float(0.55, 1.05) * (0.7 + reach)
            // A few middle pieces fly right past the camera.
            let passes = passing < 4 && reach > 0.14 && reach < 0.45 && rng.next() < 0.3
            if passes { passing += 1 }
            let toCamera: Float = visibleHeight * (passes ? rng.float(2.3, 3.0) : rng.float(0.25, 0.95) * (1.2 - reach))
            let side: Float = passes ? 0.45 : 1
            let ca = SIMD3<Float>(rng.float(-1, 1), rng.float(-1, 1), rng.float(-0.3, 0.3))
            let crackAxis: SIMD3<Float> = simd_normalize(ca + SIMD3<Float>(0.001, 0, 0))
            let push: Float = w * 0.014 * (0.4 + reach)
            let lift: Float = w * rng.float(-0.01, 0.02)
            let crackOffset = SIMD3<Float>(dir.x * push, dir.y * push, lift)
            let velocity = SIMD3<Float>(dir.x * speed * side,
                                        dir.y * speed * side + visibleHeight * (passes ? 0.1 : 0.38), toCamera)
            let sa = SIMD3<Float>(rng.float(-1, 1), rng.float(-1, 1), rng.float(-1, 1))
            let spinAxis: SIMD3<Float> = simd_normalize(sa + SIMD3<Float>(0, 0.001, 0))
            let sign: Float = rng.next() < 0.5 ? -1 : 1
            let spin: Float = rng.float(4, 11) * sign
            pieces.append(Piece(slab: slabs.count, home: center + SIMD3<Float>(c.x, c.y, 0), crackOffset: crackOffset, crackAxis: crackAxis,
                                velocity: velocity, axis: spinAxis, spin: spin))
            slabs.append(slab)
        }

        // Splinters off the seams: eight meshes, shared.
        let firstChip = slabs.count
        for _ in 0..<8 {
            let at = polygons[Int(rng.next() * Double(polygons.count))][0]
            let turn = rng.float(0, 6.28)
            var pts: [SIMD2<Float>] = [], uvs: [SIMD2<Float>] = []
            for j in 0..<3 {
                let a = turn + Float(j) * 2.1, r = rng.float(1.6, 6.5)
                let d = SIMD2<Float>(cos(a) * r, sin(a) * r)
                pts.append(d * unit)
                uvs.append(SIMD2<Float>(min(max((Float(at.x) + d.x) / cardW, 0.15), 0.85),
                                        min(max(1 - (Float(at.y) - d.y) / cardH, 0.15), 0.85)))
            }
            if let slab = Self.slab(pts, uvs: uvs, thickness: thickness * 0.45) { slabs.append(slab) }
        }
        let chips = slabs.count - firstChip
        for _ in 0..<(chips == 0 ? 0 : 48) {
            let poly = polygons[Int(rng.next() * Double(polygons.count))]
            let q = poly[Int(rng.next() * Double(poly.count))]
            let c = SIMD2<Float>((Float(q.x) - halfW) * unit, (halfH - Float(q.y)) * unit)
            let chip = firstChip + Int(rng.next() * Double(chips))
            var dir = c - impact
            dir /= max(simd_length(dir), 0.0001)
            let speed = visibleHeight * rng.float(0.5, 1.9)
            let axis = simd_normalize(SIMD3<Float>(rng.float(-1, 1), rng.float(-1, 1), rng.float(-1, 1)) + SIMD3<Float>(0, 0.001, 0))
            pieces.append(Piece(slab: chip, home: center + SIMD3<Float>(c.x, c.y, 0), crackOffset: .zero, crackAxis: [0, 1, 0],
                                velocity: SIMD3<Float>(dir.x * speed, dir.y * speed + visibleHeight * 0.38, visibleHeight * rng.float(-0.2, 1.1)),
                                axis: axis, spin: rng.float(8, 20) * (rng.next() < 0.5 ? -1 : 1), crumb: true))
        }
    }

    private static func backed(_ image: CGImage) -> CGImage {
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        ctx.setFillColor(red: 0.27, green: 0.21, blue: 0.13, alpha: 1)
        ctx.fill(rect)
        ctx.draw(image, in: rect)
        return ctx.makeImage() ?? image
    }

    private static func signedArea(_ p: [SIMD2<Float>]) -> Float {
        var a: Float = 0
        for i in 0..<p.count {
            let j = (i + 1) % p.count
            a += p[i].x * p[j].y - p[j].x * p[i].y
        }
        return a / 2
    }

    /// A flat plate facing the camera, any outline.
    private static func flat(_ outline: [SIMD2<Float>]) -> Slab? {
        let pts = signedArea(outline) < 0 ? Array(outline.reversed()) : outline
        let tris = CardFracture.triangles(pts)
        guard !tris.isEmpty else { return nil }
        return Slab(positions: pts.map { SIMD3<Float>($0.x, $0.y, 0) }, normals: pts.map { _ in SIMD3<Float>(0, 0, 1) },
                    indices: tris.flatMap { [UInt32($0.0), UInt32($0.1), UInt32($0.2)] })
    }

    /// A solid slab from a counter-clockwise polygon: face (material 0), back (1), edges (2).
    private static func slab(_ pts: [SIMD2<Float>], uvs: [SIMD2<Float>], thickness: Float) -> Slab? {
        let n = pts.count
        let tris = CardFracture.triangles(pts)
        guard !tris.isEmpty else { return nil }
        let z = thickness / 2
        var pos: [SIMD3<Float>] = [], nrm: [SIMD3<Float>] = [], uv: [SIMD2<Float>] = []
        var idx: [UInt32] = [], mats: [UInt32] = []

        // Front.
        for i in 0..<n { pos.append([pts[i].x, pts[i].y, z]); nrm.append([0, 0, 1]); uv.append(uvs[i]) }
        for t in tris { idx += [UInt32(t.0), UInt32(t.1), UInt32(t.2)]; mats.append(0) }
        // Back: reversed.
        let b = UInt32(pos.count)
        for i in 0..<n { pos.append([pts[i].x, pts[i].y, -z]); nrm.append([0, 0, -1]); uv.append(uvs[i]) }
        for t in tris { idx += [b + UInt32(t.0), b + UInt32(t.2), b + UInt32(t.1)]; mats.append(1) }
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
        return Slab(positions: pos, normals: nrm, uvs: uv, indices: idx, materials: mats)
    }
}

// MARK: - Scene

@MainActor
final class CardShatterScene {
    /// Seconds from the burst till the last piece is gone (`DuelBlast.motion` past `end`), and some.
    static let flight = 1.95
    /// The pieces' own time at which nothing is left of them.
    private static let end = 1.5

    let view: ARView
    private let root = AnchorEntity(world: .zero)
    private let camera = PerspectiveCamera()
    private let backLight = PointLight()
    private var glow: ModelEntity?
    private var glowMaterial = UnlitMaterial()
    private var pieces: [(entity: ModelEntity, flight: CardCut.Piece)] = []
    private var sub: Cancellable?
    private var cameraHome: SIMD3<Float> = .zero
    /// When the card bursts, and how long it cracks before that.
    private var burstDate = Date()
    private var crackFor: Double = 0.53
    private var center: SIMD3<Float> = .zero
    /// The broken edges: glowing when it bursts, cooling to bronze.
    private var edge = PhysicallyBasedMaterial()
    private var edgeStep = -1
    private var running = false
    private var cardWidth: Float = 0

    /// Only the view; the card comes with `build`.
    init(size: CGSize) {
        view = ARView(frame: CGRect(origin: .zero, size: size), cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(.clear)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.renderOptions.formUnion([.disableMotionBlur, .disableDepthOfField, .disableCameraGrain,
                                      .disablePersonOcclusion, .disableAREnvironmentLighting])
    }

    /// Lays the pieces in the scene, a few a frame: the last blows of the fight are still on the screen.
    /// False = there is no card to break.
    func build(_ s: ShatterSetup) async -> Bool {
        let space = ShatterSpace(s)
        let cut = await Task.detached(priority: .userInitiated) { CardCut(s, in: space) }.value
        guard !cut.pieces.isEmpty, !Task.isCancelled,
              let texture = try? TextureResource.generate(from: cut.face, options: .init(semantic: .color)) else { return false }
        await Self.nextFrame()

        camera.camera.fieldOfViewInDegrees = 30
        cameraHome = [0, 0, ShatterSpace.distance]
        camera.position = cameraHome
        root.addChild(camera)
        center = space.center
        cardWidth = space.w
        gravity = -space.height * 2.6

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
        backLight.light.color = UIColor(s.element.light)
        backLight.light.intensity = 0
        backLight.light.attenuationRadius = 3
        backLight.position = center + [0, 0, -space.thickness * 4]
        root.addChild(backLight)

        // The furnace showing through the cracks.
        glowMaterial.color = .init(tint: backLight.light.color)
        glowMaterial.blending = .transparent(opacity: .init(floatLiteral: 0))
        if let slab = cut.plate, let mesh = Self.mesh(slab) {
            let plate = ModelEntity(mesh: mesh, materials: [glowMaterial])
            plate.position = center + [0, 0, -space.thickness * 0.9]
            root.addChild(plate)
            glow = plate
        }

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
        edge.baseColor = .init(tint: UIColor(red: 0.55, green: 0.41, blue: 0.23, alpha: 1))
        edge.roughness = 0.36
        edge.metallic = 0.8
        edge.emissiveColor = .init(color: UIColor(s.element.glow))
        edge.emissiveIntensity = 0

        var since = CACurrentMediaTime()
        func rest() async {
            guard CACurrentMediaTime() - since > 0.003 else { return }
            await Self.nextFrame()
            since = CACurrentMediaTime()
        }
        var meshes: [MeshResource?] = []
        for slab in cut.slabs {
            meshes.append(Self.mesh(slab))
            await rest()
            if Task.isCancelled { return false }
        }
        for flight in cut.pieces {
            guard let mesh = meshes[flight.slab] else { continue }
            let entity = ModelEntity(mesh: mesh, materials: [face, back, edge])
            entity.position = flight.home
            entity.isEnabled = !flight.crumb
            root.addChild(entity)
            pieces.append((entity, flight))
            await rest()
            if Task.isCancelled { return false }
        }
        view.scene.addAnchor(root)
        return true
    }

    private static func nextFrame() async { try? await Task.sleep(for: .milliseconds(8)) }

    private static func mesh(_ slab: CardCut.Slab) -> MeshResource? {
        var d = MeshDescriptor(name: "shard")
        d.positions = MeshBuffers.Positions(slab.positions)
        d.normals = MeshBuffers.Normals(slab.normals)
        if !slab.uvs.isEmpty { d.textureCoordinates = MeshBuffers.TextureCoordinates(slab.uvs) }
        d.primitives = .triangles(slab.indices)
        if !slab.materials.isEmpty { d.materials = .perFace(slab.materials) }
        return try? MeshResource.generate(from: [d])
    }

    private var gravity: Float = -3

    /// Start the clock: the seams open now, the card bursts at `burst`.
    func begin(burst: Date) {
        guard !running else { return }
        running = true
        burstDate = burst
        crackFor = max(0.05, burst.timeIntervalSinceNow)
        sub = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func stop() {
        sub?.cancel()
        sub = nil
        running = false
    }

    private func tick() {
        let r = Date().timeIntervalSince(burstDate)
        if r < 0 {
            // Cracking: the seams open a hair, the furnace shows through, the card
            // trembles; in the last tenth it draws itself in before the blow.
            let k = Float(max(0, 1 + r / crackFor))
            let ease = 1 - pow(1 - k, 3)
            let inward = Float(max(0, 1 + r / 0.11))
            let held = inward * inward
            let pull: Float = 1 - 0.07 * held
            let amp: Float = cardWidth * 0.007 * k
            let tremble = SIMD3<Float>(Float(sin(r * 83)) * amp, Float(cos(r * 71)) * amp, 0)
            for (entity, p) in pieces where !p.crumb {
                entity.position = center + (p.home - center) * pull + p.crackOffset * (ease * (1 - held)) + tremble
                entity.orientation = simd_quatf(angle: 0.055 * ease * (1 - held), axis: p.crackAxis)
                entity.scale = SIMD3<Float>(repeating: pull)
            }
            setGlow(Double(0.35 + 0.6 * ease))
            setEdge(1.1 * ease)
            backLight.light.intensity = 6000 * ease + 9000 * held
        } else {
            let m = DuelBlast.motion(r)
            let tau = Float(m)
            for (entity, p) in pieces {
                var pos = p.home + p.crackOffset + p.velocity * tau
                pos.y += 0.5 * gravity * tau * tau
                // Gone once it has passed the camera.
                entity.isEnabled = pos.z < cameraHome.z - 0.1
                entity.position = pos
                entity.orientation = simd_quatf(angle: 0.055, axis: p.crackAxis) * simd_quatf(angle: p.spin * tau, axis: p.axis)
                // Then the pieces dwindle away (OpacityComponent needs iOS 18).
                let left = max(0, min(1, 1 - (tau - (p.crumb ? 0.7 : 0.95)) / 0.5))
                entity.scale = SIMD3<Float>(repeating: max(0.001, left))
            }
            // The furnace flares and dies; the camera is punched forward and shakes.
            setGlow(0)
            setEdge(1.1 * exp(-tau * 4))
            backLight.light.intensity = 34000 * exp(-tau * 4.5)
            let jolt: Float = cardWidth * 0.05 * Float(exp(-r * 6))
            camera.position = cameraHome + SIMD3<Float>(Float(sin(r * 90)) * jolt, Float(cos(r * 77)) * jolt,
                                                        -0.16 * Float(exp(-r * 9)))
            if m > Self.end {
                for (entity, _) in pieces { entity.isEnabled = false }
                stop()
            }
        }
    }

    /// The glow of the broken edges, in steps: every change re-sets the
    /// materials of all the pieces.
    private func setEdge(_ intensity: Float) {
        let step = Int((intensity * 10).rounded())
        guard step != edgeStep else { return }
        edgeStep = step
        edge.emissiveIntensity = Float(step) / 10
        for (entity, _) in pieces { entity.model?.materials[2] = edge }
    }

    private func setGlow(_ opacity: Double) {
        glowMaterial.blending = .transparent(opacity: .init(floatLiteral: Float(max(0, min(1, opacity)))))
        glow?.model?.materials = [glowMaterial]
    }
}

// MARK: - SwiftUI

/// Hosts the scene's ARView over the duel.
struct CardShatterView: UIViewRepresentable {
    let scene: CardShatterScene
    func makeUIView(context: Context) -> ARView { scene.view }
    func updateUIView(_ uiView: ARView, context: Context) {}
}

/// The fire of the burst (`DuelExplosion.metal`), behind the pieces. Drawn at
/// about two pixels to three points and scaled up: fire has no sharp edges and
/// the march is the dear part.
struct DuelBlastFire: View {
    let center: CGPoint
    let cardWidth: CGFloat
    let element: DuelElement
    /// Seconds since the burst (negative: still cracking), and how far it has cracked.
    let t: Double
    let crack: Double

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geo in
            let k = max(1, displayScale * 1.5)
            let m = t < 0 ? min(t, -0.0001) : DuelBlast.motion(t)
            Rectangle()
                .fill(.white)
                .frame(width: geo.size.width / k, height: geo.size.height / k)
                .colorEffect(Self.shader(center: center, k: k, cardWidth: cardWidth, m: m, crack: crack * crack, element: element))
                .drawingGroup()
                .scaleEffect(k, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
    }

    private static func shader(center: CGPoint, k: CGFloat, cardWidth: CGFloat, m: Double, crack: Double, element: DuelElement) -> Shader {
        ShaderLibrary.duelExplosion(.float2(center), .float(k), .float(cardWidth),
                                    .float(m), .float(crack), .float(Double(element.rawValue)))
    }

    /// The first frame that draws a shader waits for the phone to compile it: here it is compiled ahead.
    static func warmUp() async {
        guard #available(iOS 18, *) else { return }
        try? await shader(center: .zero, k: 1, cardWidth: 1, m: 0, crack: 0, element: .fire).compile(as: .colorEffect)
    }
}

/// In front of the pieces: light drawn in before the blow, then sparks with
/// drag and weight, a few big ones close to the lens, embers in the air after,
/// and the white of the blow.
struct DuelBlastSparks: View {
    let center: CGPoint
    let cardWidth: CGFloat
    let element: DuelElement
    let remains: DuelRemains
    let t: Double
    let crack: Double

    private struct Spark { let angle, speed, drag, life, width, weight, phase: Double; let near: Bool }
    private struct Ember { let x, y, size, rise, phase, delay: Double }

    private static let sparks: [Spark] = {
        var r = ShatterRNG(seed: "sparks")
        return (0..<170).map { _ in
            let s = r.next()
            let w = r.next()
            return Spark(angle: r.next() * 2 * .pi, speed: 1.2 + 6.5 * s * s, drag: 2.4 + 2.2 * r.next(),
                         life: 0.45 + 1.25 * r.next(), width: 1.0 + 1.7 * w * w, weight: 260 + 320 * r.next(),
                         phase: r.next() * 50, near: r.next() < 0.07)
        }
    }()
    private static let embers: [Ember] = {
        var r = ShatterRNG(seed: "embers")
        return (0..<42).map { _ in
            Ember(x: r.next(), y: r.next() - 0.6, size: 0.8 + 1.8 * r.next(), rise: 26 + 60 * r.next(),
                  phase: r.next() * 6.28, delay: 0.25 + 0.5 * r.next())
        }
    }()

    var body: some View {
        Canvas { ctx, size in
            let hot = element.glow
            var c = ctx
            c.blendMode = .plusLighter
            if t < 0 {
                drawIn(c, hot: hot)
            } else {
                fly(c, hot: hot)
                float(c, size: size)
                let white = t < 0.034 ? 0.9 : 0.8 * pow(max(0, 1 - (t - 0.034) / 0.16), 2)
                if white > 0 {
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(DarkFantasyTheme.forgedGlowCore.opacity(white)))
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func drawIn(_ ctx: GraphicsContext, hot: Color) {
        guard crack > 0.35 else { return }
        var r = ShatterRNG(seed: "inward")
        for _ in 0..<60 {
            let a = r.next() * 2 * Double.pi, offset = r.next(), pace = 0.7 + r.next()
            let f = ((t + 2) * pace * 1.5 + offset).truncatingRemainder(dividingBy: 1)
            let d = Double(cardWidth) * (1.25 - 1.05 * f * f)
            let len = (10 + 26 * f) * crack
            let dx = cos(a), dy = sin(a) * 1.2
            var path = Path()
            path.move(to: CGPoint(x: Double(center.x) + dx * d, y: Double(center.y) + dy * d))
            path.addLine(to: CGPoint(x: Double(center.x) + dx * (d + len), y: Double(center.y) + dy * (d + len)))
            ctx.stroke(path, with: .color(hot.opacity(0.75 * f * crack)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
    }

    private func fly(_ ctx: GraphicsContext, hot: Color) {
        let m = DuelBlast.motion(t)
        for s in Self.sparks where m < s.life {
            func at(_ u: Double) -> CGPoint {
                let drag = s.drag * element.sparkDrag
                let run = s.speed * element.sparkSpeed * Double(cardWidth) * (1 - exp(-drag * u)) / drag
                let angle = s.angle + element.sparkCurl * u * (0.6 + 0.008 * s.phase)
                return CGPoint(x: Double(center.x) + cos(angle) * run,
                               y: Double(center.y) + sin(angle) * run - 40 * u + s.weight * element.sparkWeight * u * u)
            }
            let left = 1 - m / s.life
            var path = Path()
            path.move(to: at(max(0, m - 0.035 * left - 0.012)))
            path.addLine(to: at(m))
            let flicker = 0.7 + 0.3 * sin(m * 60 + s.phase)
            let width = s.near ? s.width * 3.4 : s.width
            ctx.stroke(path, with: .color(hot.opacity((s.near ? 0.35 : 0.55) * left * flicker)),
                       style: StrokeStyle(lineWidth: width * 2.6, lineCap: .round))
            if !s.near {
                ctx.stroke(path, with: .color(DarkFantasyTheme.forgedGlowCore.opacity(left * flicker)),
                           style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
        }
    }

    private func float(_ ctx: GraphicsContext, size: CGSize) {
        for e in Self.embers {
            let a = min(1, max(0, (t - e.delay) / 0.4)) * (1 - min(1, max(0, (t - 1.7) / 0.9)))
            guard a > 0 else { continue }
            let p = CGPoint(x: e.x * size.width + sin(t * 2 + e.phase) * 12, y: Double(center.y) + e.y * 420 - e.rise * remains.rise * t)
            let r = e.size * 3.2 * remains.size
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [DarkFantasyTheme.forgedGlowCore.opacity(a * (0.6 + 0.4 * sin(t * 9 + e.phase))),
                                                             remains.color.opacity(a * 0.6), .clear]),
                                           center: p, startRadius: 0, endRadius: r))
        }
    }
}
