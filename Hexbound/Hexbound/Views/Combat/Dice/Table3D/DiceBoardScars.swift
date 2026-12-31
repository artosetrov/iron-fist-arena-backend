//
//  DiceBoardScars.swift
//  Hexbound
//
//  What a blow leaves on the board besides blood (Art, 2026-12-21: "besides
//  blood, chunks of wood and teeth could fly off … burnt marks after a strike
//  on the board").
//
//  • Scars — an element blow marks the felt where it lands: fire chars it,
//    lightning chars it and cracks out in branches, ice frosts it, poison eats
//    pits into it. Drawn once in code like `DiceBloodSplat`, but with soft
//    edges: each blot is a radial gradient, so the mask fades out instead of
//    being cut. The material is unlit and nearly matte so the soft edge shows
//    no pale square. Fire and lightning also get a hot rim that cools off.
//  • Debris — wood chips knocked off the board on every blow that lands,
//    teeth on a crit that draws blood. Plain meshes with a wood or bone
//    material; the scene throws them, bounces them and leaves them lying.
//

import RealityKit
import UIKit
import simd

@MainActor
enum DiceBoardScars {
    enum Kind: CaseIterable {
        case scorch, bolt, frost, acid

        init?(element: DiceStrikeElement) {
            switch element {
            case .fire: self = .scorch
            case .bolt: self = .bolt
            case .ice: self = .frost
            case .poison: self = .acid
            case .blood, .shadow, .arcane, .stone, .life: return nil
            }
        }
    }

    // MARK: Scars

    private nonisolated static let pixels = 256
    private static var cache: [Kind: [UnlitMaterial]] = [:]

    /// Paints every scar now (the scene calls it while the table loads).
    static func prewarm() async {
        for kind in Kind.allCases where cache[kind] == nil {
            var done: [UnlitMaterial] = []
            for seed in seeds {
                let painted = await Task.detached(priority: .userInitiated) { pictures(kind, seed: seed) }.value
                if let painted, let material = await unlit(made: painted) { done.append(material) }
                try? await Task.sleep(for: .milliseconds(16))
            }
            if cache[kind] == nil { cache[kind] = done }
        }
        if embers == nil, let painted = await Task.detached(priority: .userInitiated, operation: { emberRing() }).value,
           let ring = await unlit(made: painted), embers == nil {
            embers = steps(of: ring)
        }
    }

    private static let seeds: [UInt32] = [11, 23, 37].map { UInt32($0) &* 2_654_435_761 }

    /// Painted on the spot if `prewarm` hasn't come to this kind yet.
    static func materials(_ kind: Kind) -> [UnlitMaterial] {
        if let done = cache[kind] { return done }
        let made = seeds.compactMap { pictures(kind, seed: $0).flatMap { unlit($0) } }
        cache[kind] = made
        return made
    }

    static let plane = MeshResource.generatePlane(width: 1, depth: 1)

    /// The hot rim of a fresh burn as it cools: the same ring at falling opacity.
    /// The scene steps through them (OpacityComponent needs iOS 18; we ship 17).
    /// Painted on the spot if `prewarm` hasn't come to it yet.
    static var emberSteps: [UnlitMaterial] {
        if let embers { return embers }
        let made = emberRing().flatMap { unlit($0) }.map { steps(of: $0) } ?? []
        embers = made
        return made
    }

    private static var embers: [UnlitMaterial]?

    private static func steps(of ring: UnlitMaterial) -> [UnlitMaterial] {
        var ring = ring
        return [1, 0.82, 0.64, 0.47, 0.32, 0.19, 0.08].map { (scale: Float) -> UnlitMaterial in
            if case .transparent(let opacity) = ring.blending {
                ring.blending = .transparent(opacity: .init(scale: scale, texture: opacity.texture))
            }
            return ring
        }
    }

    /// The hot rim of a fresh burn: an orange ring.
    private nonisolated static func emberRing() -> Pictures? {
        let size = CGSize(width: 128, height: 128)
        let image = renderer(size, opaque: false).image { ctx in
            let g = ctx.cgContext
            radial(g, at: CGPoint(x: 64, y: 64), radius: 62, colors: [
                (0.0, UIColor(red: 1, green: 0.55, blue: 0.12, alpha: 0)),
                (0.55, UIColor(red: 1, green: 0.5, blue: 0.1, alpha: 0)),
                (0.74, UIColor(red: 1, green: 0.62, blue: 0.2, alpha: 0.95)),
                (0.86, UIColor(red: 0.95, green: 0.3, blue: 0.05, alpha: 0.6)),
                (1.0, UIColor(red: 0.6, green: 0.1, blue: 0, alpha: 0)),
            ])
        }
        return pictures(image.cgImage)
    }

    private struct Seeded {
        var state: UInt32
        mutating func next() -> Double {
            state &+= 0x6D2B_79F5
            var t = state
            t = (t ^ (t >> 15)) &* (t | 1)
            t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
            return Double(t ^ (t >> 14)) / 4_294_967_296
        }
        mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + next() * (hi - lo) }
    }

    private nonisolated static func renderer(_ size: CGSize, opaque: Bool) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    /// A soft blot: `colors` run from the middle (0) to the edge (1).
    private nonisolated static func radial(_ g: CGContext, at c: CGPoint, radius: Double, squash: Double = 1, rot: Double = 0,
                               colors: [(Double, UIColor)]) {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let gradient = CGGradient(colorsSpace: space, colors: colors.map { $0.1.cgColor } as CFArray,
                                        locations: colors.map { CGFloat($0.0) }) else { return }
        g.saveGState()
        g.translateBy(x: c.x, y: c.y)
        g.rotate(by: rot)
        g.scaleBy(x: 1, y: squash)
        g.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: radius,
                             options: [])
        g.restoreGState()
    }

    /// A jagged line out from the middle that forks (lightning, frost needles).
    private nonisolated static func branch(_ g: CGContext, from p: CGPoint, angle: Double, length: Double, width: Double,
                               depth: Int, jag: Double, rr: inout Seeded) {
        guard length > 3, width > 0.4 else { return }
        var a = angle
        var at = p
        let steps = max(2, Int(length / 9))
        g.setLineWidth(width)
        g.setLineCap(.round)
        g.move(to: at)
        for _ in 0..<steps {
            a += rr.range(-jag, jag)
            at = CGPoint(x: at.x + cos(a) * length / Double(steps), y: at.y + sin(a) * length / Double(steps))
            g.addLine(to: at)
        }
        g.strokePath()
        guard depth > 0 else { return }
        let forks = 1 + Int(rr.next() * 2)
        for _ in 0..<forks {
            branch(g, from: CGPoint(x: p.x + (at.x - p.x) * rr.range(0.35, 0.8),
                                    y: p.y + (at.y - p.y) * rr.range(0.35, 0.8)),
                   angle: angle + rr.range(0.35, 0.9) * (rr.next() < 0.5 ? -1 : 1),
                   length: length * rr.range(0.35, 0.6), width: width * 0.62, depth: depth - 1, jag: jag, rr: &rr)
        }
    }

    /// The two drawings a scar is made of, safe on any thread.
    private struct Pictures: @unchecked Sendable {
        let color: CGImage
        let mask: CGImage
    }

    private nonisolated static func pictures(_ image: CGImage?) -> Pictures? {
        guard let image, let mask = alphaMask(image) else { return nil }
        return Pictures(color: image, mask: mask)
    }

    /// One scar: the picture is drawn with alpha, the mask is the same alpha in grey.
    private nonisolated static func pictures(_ kind: Kind, seed: UInt32) -> Pictures? {
        var rr = Seeded(state: seed)
        let size = CGSize(width: pixels, height: pixels)
        let mid = CGPoint(x: Double(pixels) / 2, y: Double(pixels) / 2)
        let image = renderer(size, opaque: false).image { ctx in
            let g = ctx.cgContext
            switch kind {
            case .scorch, .bolt:
                let soot = UIColor(red: 0.035, green: 0.025, blue: 0.02, alpha: 1)
                let char = UIColor(red: 0.13, green: 0.07, blue: 0.035, alpha: 1)
                let reach = kind == .scorch ? 1.0 : 0.62
                // The burnt ground: overlapping soft blots, black in the middle, brown at the rim.
                for i in 0..<(kind == .scorch ? 9 : 5) {
                    let a = rr.next() * .pi * 2
                    let d = i == 0 ? 0 : rr.range(8, 38) * reach
                    radial(g, at: CGPoint(x: mid.x + cos(a) * d, y: mid.y + sin(a) * d * 0.8),
                           radius: rr.range(34, 62) * reach, squash: rr.range(0.7, 1), rot: rr.next() * .pi,
                           colors: [(0, soot.withAlphaComponent(0.95)), (0.45, char.withAlphaComponent(0.8)),
                                    (1, char.withAlphaComponent(0))])
                }
                // Flecks of soot flung out.
                for _ in 0..<(kind == .scorch ? 26 : 14) {
                    let a = rr.next() * .pi * 2
                    let d = rr.range(56, 112) * reach
                    radial(g, at: CGPoint(x: mid.x + cos(a) * d, y: mid.y + sin(a) * d),
                           radius: rr.range(2.5, 7), colors: [(0, soot.withAlphaComponent(0.85)), (1, soot.withAlphaComponent(0))])
                }
                if kind == .bolt {
                    // Branches of burnt cracks out from the strike.
                    g.setStrokeColor(soot.withAlphaComponent(0.92).cgColor)
                    let arms = 4 + Int(rr.next() * 3)
                    for i in 0..<arms {
                        let a = Double(i) / Double(arms) * .pi * 2 + rr.range(-0.3, 0.3)
                        branch(g, from: mid, angle: a, length: rr.range(70, 118), width: rr.range(3.2, 5),
                               depth: 2, jag: 0.55, rr: &rr)
                    }
                }
            case .frost:
                let rime = UIColor(red: 0.82, green: 0.92, blue: 1, alpha: 1)
                let deep = UIColor(red: 0.48, green: 0.7, blue: 0.9, alpha: 1)
                radial(g, at: mid, radius: rr.range(70, 90), squash: rr.range(0.8, 1),
                       colors: [(0, rime.withAlphaComponent(0.7)), (0.5, deep.withAlphaComponent(0.42)),
                                (1, deep.withAlphaComponent(0))])
                // Needles of ice, forked like ferns.
                g.setStrokeColor(rime.withAlphaComponent(0.9).cgColor)
                let arms = 6 + Int(rr.next() * 4)
                for i in 0..<arms {
                    let a = Double(i) / Double(arms) * .pi * 2 + rr.range(-0.2, 0.2)
                    branch(g, from: mid, angle: a, length: rr.range(64, 112), width: rr.range(2.2, 3.4),
                           depth: 2, jag: 0.12, rr: &rr)
                }
                // Glints of rime.
                for _ in 0..<22 {
                    let a = rr.next() * .pi * 2
                    let d = rr.range(10, 100)
                    radial(g, at: CGPoint(x: mid.x + cos(a) * d, y: mid.y + sin(a) * d), radius: rr.range(2, 5),
                           colors: [(0, UIColor.white.withAlphaComponent(0.95)), (1, UIColor.white.withAlphaComponent(0))])
                }
            case .acid:
                let burn = UIColor(red: 0.11, green: 0.13, blue: 0.02, alpha: 1)
                let ooze = UIColor(red: 0.42, green: 0.62, blue: 0.08, alpha: 1)
                let bright = UIColor(red: 0.72, green: 0.95, blue: 0.22, alpha: 1)
                // The eaten patch, dark at the rim where the wood went black.
                for i in 0..<6 {
                    let a = rr.next() * .pi * 2
                    let d = i == 0 ? 0 : rr.range(10, 40)
                    radial(g, at: CGPoint(x: mid.x + cos(a) * d, y: mid.y + sin(a) * d * 0.8),
                           radius: rr.range(36, 58), squash: rr.range(0.65, 1), rot: rr.next() * .pi,
                           colors: [(0, ooze.withAlphaComponent(0.85)), (0.6, burn.withAlphaComponent(0.8)),
                                    (1, burn.withAlphaComponent(0))])
                }
                // Pits: a dark hole with a bright wet lip.
                for _ in 0..<18 {
                    let a = rr.next() * .pi * 2
                    let d = rr.range(0, 70)
                    let r = rr.range(4, 11)
                    let c = CGPoint(x: mid.x + cos(a) * d, y: mid.y + sin(a) * d)
                    radial(g, at: c, radius: r * 1.5,
                           colors: [(0, burn.withAlphaComponent(1)), (0.55, burn.withAlphaComponent(1)),
                                    (0.7, bright.withAlphaComponent(0.9)), (1, bright.withAlphaComponent(0))])
                }
                // Drips flung out.
                for _ in 0..<12 {
                    let a = rr.next() * .pi * 2
                    let d = rr.range(70, 112)
                    radial(g, at: CGPoint(x: mid.x + cos(a) * d, y: mid.y + sin(a) * d), radius: rr.range(3, 6),
                           colors: [(0, ooze.withAlphaComponent(0.9)), (1, ooze.withAlphaComponent(0))])
                }
            }
        }
        return pictures(image.cgImage)
    }

    /// Unlit, see-through by the picture's own alpha (no threshold: the edge stays soft).
    private static func unlit(_ pictures: Pictures) -> UnlitMaterial? {
        guard let color = try? TextureResource.generate(from: pictures.color, options: .init(semantic: .color)),
              let mask = try? TextureResource.generate(from: pictures.mask, options: .init(semantic: .raw))
        else { return nil }
        return unlit(color: color, mask: mask)
    }

    /// The same without the main thread.
    private static func unlit(made pictures: Pictures) async -> UnlitMaterial? {
        guard let color = await TextureResource.made(from: pictures.color, .color),
              let mask = await TextureResource.made(from: pictures.mask, .raw) else { return nil }
        return unlit(color: color, mask: mask)
    }

    private static func unlit(color: TextureResource, mask: TextureResource) -> UnlitMaterial {
        var material = UnlitMaterial()
        material.color = .init(tint: .white, texture: .init(color))
        material.blending = .transparent(opacity: .init(scale: 1, texture: .init(mask)))
        return material
    }

    /// The alpha channel as a grey picture (the opacity texture reads its red).
    private nonisolated static func alphaMask(_ image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = ctx.data else { return nil }
        let bytesPerRow = ctx.bytesPerRow
        guard let grey = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                   space: CGColorSpaceCreateDeviceGray(),
                                   bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let out = grey.data else { return nil }
        for y in 0..<h {
            memcpy(out.advanced(by: y * w), data.advanced(by: y * bytesPerRow), w)
        }
        return grey.makeImage()
    }

    // MARK: Debris

    /// A chip of the board: long and flat, the raw wood showing.
    static let chipMesh = MeshResource.generateBox(size: [1, 0.16, 0.3], cornerRadius: 0.04)
    /// A tooth: a stubby rounded block.
    static let toothMesh = MeshResource.generateBox(size: [0.55, 0.85, 0.5], cornerRadius: 0.2)

    static let woodMaterials: [PhysicallyBasedMaterial] = {
        // Roughness and metal are dear to set: once for all four.
        let wood = pbr(red: 0.56, green: 0.4, blue: 0.24, roughness: 0.85)
        return [wood] + [(0.43, 0.29, 0.16), (0.31, 0.2, 0.11), (0.62, 0.47, 0.3)].map { red, green, blue in
            var other = wood
            other.baseColor = .init(tint: UIColor(red: red, green: green, blue: blue, alpha: 1))
            return other
        }
    }()

    static let toothMaterials: [PhysicallyBasedMaterial] = [
        pbr(red: 0.88, green: 0.84, blue: 0.72, roughness: 0.38),
        pbr(red: 0.78, green: 0.72, blue: 0.58, roughness: 0.42),
    ]

    /// A burnt chip (fire and lightning knock out charred wood).
    static let charMaterial = pbr(red: 0.09, green: 0.06, blue: 0.045, roughness: 0.9)

    private static func pbr(red: Double, green: Double, blue: Double, roughness: Float) -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: UIColor(red: red, green: green, blue: blue, alpha: 1))
        m.roughness = .init(floatLiteral: roughness)
        m.metallic = .init(floatLiteral: 0)
        return m
    }
}
