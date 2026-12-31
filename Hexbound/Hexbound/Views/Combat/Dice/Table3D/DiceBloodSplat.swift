//
//  DiceBloodSplat.swift
//  Hexbound
//
//  Blood on the dice table (Art, 2026-12-16/17: "blood should splash onto the
//  board from the hits"). A hit sprays drops from the struck portrait back
//  across the board; every drop that lands leaves a stain and the stains stay
//  until the fight is over. A crit throws more and lands a big splat under the
//  portrait. Port of the prototype's splatterTexture / bloodSpray.
//
//  The splats are drawn once in code — ellipses in three passes (dark edge,
//  blood, wetter middle) plus a faint wet highlight — into a colour texture
//  and a grey mask the material uses for opacity.
//
//  2026-12-19 (Art: "I see the background of the blood asset … more varied
//  assets, now it's as if there are only these"): the empty texels of a stain
//  are cut out (`opacityThreshold`). Before, they were only see-through, and
//  the wet blood's highlight and the room's reflection still lit the whole
//  plane — every stain sat in a pale square. And there are more shapes: six big
//  splats and eight drops, each seed with its own number of blots, satellites
//  and streaks, placed with a little turn and stretch of their own.
//

import RealityKit
import UIKit
import simd

@MainActor
enum DiceBloodSplat {
    struct Art {
        let material: PhysicallyBasedMaterial
    }

    private static let bigSeeds: [UInt32] = [977, 1954, 2931, 3908, 4885, 5862]
    private static let dropSeeds: [UInt32] = [2452, 3065, 3678, 4291, 4904, 5517, 6130, 6743]
    private static var made: [UInt32: Art] = [:]

    /// Any of the big splats for the landing under the portrait, or of the small ones for a drop.
    static func any(big: Bool) -> Art? {
        (big ? bigSeeds : dropSeeds).randomElement().flatMap { art(seed: $0, big: big) }
    }

    /// One stain; painted on the spot if `prewarm` hasn't come to it yet.
    private static func art(seed: UInt32, big: Bool) -> Art? {
        if let done = made[seed] { return done }
        guard let painted = pictures(seed: seed, big: big), let art = upload(painted) else { return nil }
        made[seed] = art
        return art
    }

    /// Paints every stain off the main thread and hands them to the GPU one a
    /// frame, while the fight opens: the first blow finds them ready. All
    /// fourteen on the main thread held the table back ~130 ms (2026-12-23).
    static func prewarm() async {
        for (seed, big) in bigSeeds.map({ ($0, true) }) + dropSeeds.map({ ($0, false) }) where made[seed] == nil {
            guard let painted = await Task.detached(priority: .userInitiated, operation: { pictures(seed: seed, big: big) }).value,
                  let color = await TextureResource.made(from: painted.color, .color),
                  let mask = await TextureResource.made(from: painted.mask, .raw), made[seed] == nil else { continue }
            made[seed] = art(color: color, mask: mask)
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    static let dropMesh = MeshResource.generateSphere(radius: 1)
    static let stainMesh = MeshResource.generatePlane(width: 1, depth: 1)
    static let dropMaterial = SimpleMaterial(color: UIColor(red: 0.31, green: 0.02, blue: 0.02, alpha: 1),
                                             roughness: 0.3, isMetallic: false)

    private nonisolated static let pixels = 256

    private struct Blot {
        let x: Double, y: Double, rx: Double, ry: Double, rot: Double
    }

    /// The prototype's seeded RNG (mulberry32), so the splats match it.
    private struct Seeded {
        var state: UInt32
        mutating func next() -> Double {
            state &+= 0x6D2B_79F5
            var t = state
            t = (t ^ (t >> 15)) &* (t | 1)
            t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
            return Double(t ^ (t >> 14)) / 4_294_967_296
        }
    }

    private nonisolated static func blots(seed: UInt32, big: Bool) -> [Blot] {
        var rr = Seeded(state: seed)
        var out: [Blot] = []
        // Each seed has its own build: a fat pool or a thin one, many satellites or few.
        let core = big ? 9 + Int(rr.next() * 10) : 3 + Int(rr.next() * 6)
        let satellites = big ? 14 + Int(rr.next() * 22) : 4 + Int(rr.next() * 12)
        let streaks = big ? 2 + Int(rr.next() * 6) : Int(rr.next() * 4)
        let spread = 0.75 + rr.next() * 0.5
        // The pool: overlapping ellipses, pushed a little against the spray.
        for i in 0..<core {
            let a = rr.next() * .pi * 2
            let d = i == 0 ? 0 : rr.next() * (big ? 34 : 20) * spread
            let r = (big ? 16 : 14) + rr.next() * (big ? 22 : 16)
            out.append(Blot(x: cos(a) * d * 1.5 - (big ? 18 : 8), y: sin(a) * d * 0.7,
                            rx: r * 1.25, ry: r * (0.65 + rr.next() * 0.25), rot: (rr.next() - 0.5) * 0.6))
        }
        // Satellites thrown forward (+x is the direction of the spray).
        for _ in 0..<satellites {
            let a = (rr.next() - 0.5) * .pi * (big ? 1.4 : 1.2)
            let d = ((big ? 62 : 42) + rr.next() * (big ? 56 : 60)) * min(1, spread + 0.1)
            let size = 2 + rr.next() * (big ? 8 : 6)
            out.append(Blot(x: cos(a) * d, y: sin(a) * d, rx: size * (1 + rr.next() * 1.8), ry: size, rot: a))
        }
        // A few long streaks.
        for _ in 0..<streaks {
            let a = (rr.next() - 0.5) * 0.9
            let d = 46 + rr.next() * 50
            let size = 3 + rr.next() * 4
            out.append(Blot(x: cos(a) * d, y: sin(a) * d, rx: size * (3.5 + rr.next() * 3), ry: size, rot: a))
        }
        return out
    }

    private nonisolated static func render(_ blots: [Blot], background: UIColor, passes: [(pad: Double, color: UIColor)],
                               highlight: Bool) -> CGImage? {
        let size = CGSize(width: pixels, height: pixels)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let g = ctx.cgContext
            background.setFill()
            g.fill(CGRect(origin: .zero, size: size))
            let c = Double(pixels) / 2
            func ellipse(_ b: Blot, dx: Double = 0, dy: Double = 0, rx: Double, ry: Double, rot: Double) {
                g.saveGState()
                g.translateBy(x: c + b.x + dx, y: c + b.y + dy)
                g.rotate(by: rot)
                g.fillEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
                g.restoreGState()
            }
            for pass in passes {
                g.setFillColor(pass.color.cgColor)
                for b in blots {
                    ellipse(b, rx: max(0.5, b.rx + pass.pad), ry: max(0.5, b.ry + pass.pad), rot: b.rot)
                }
            }
            if highlight {
                g.setFillColor(UIColor(red: 1, green: 0.88, blue: 0.84, alpha: 0.14).cgColor)
                for b in blots where b.rx > 14 {
                    ellipse(b, dx: -b.rx * 0.3, dy: -b.ry * 0.35, rx: b.rx * 0.22, ry: b.ry * 0.12, rot: -0.5)
                }
            }
        }
        return image.cgImage
    }

    /// The two drawings a stain is made of (colour, opacity), safe on any thread.
    private struct Pictures: @unchecked Sendable {
        let color: CGImage
        let mask: CGImage
    }

    private nonisolated static func pictures(seed: UInt32, big: Bool) -> Pictures? {
        let shapes = blots(seed: seed, big: big)
        let ink = UIColor(red: 0.07, green: 0.004, blue: 0.004, alpha: 1)
        guard let color = render(shapes, background: ink, passes: [
            (2.6, ink),
            (0, UIColor(red: 0.29, green: 0.016, blue: 0.016, alpha: 1)),
            (-5, UIColor(red: 0.39, green: 0.031, blue: 0.031, alpha: 1)),
        ], highlight: true),
              let mask = render(shapes, background: .black, passes: [(2.6, .white)], highlight: false)
        else { return nil }
        return Pictures(color: color, mask: mask)
    }

    private static func upload(_ pictures: Pictures) -> Art? {
        guard let color = try? TextureResource.generate(from: pictures.color, options: .init(semantic: .color)),
              let mask = try? TextureResource.generate(from: pictures.mask, options: .init(semantic: .raw))
        else { return nil }
        return art(color: color, mask: mask)
    }

    private static func art(color: TextureResource, mask: TextureResource) -> Art {
        var material = bare
        material.baseColor = .init(tint: .white, texture: .init(color))
        material.blending = .transparent(opacity: .init(scale: 1, texture: .init(mask)))
        // Cut the empty texels out: see-through alone still lets the highlight and
        // the room's reflection light the whole plane (the pale squares).
        material.opacityThreshold = 0.5
        return Art(material: material)
    }

    /// What all the stains share. Roughness and metal are dear to set: once for all.
    private static let bare: PhysicallyBasedMaterial = {
        var material = PhysicallyBasedMaterial()
        material.roughness = .init(floatLiteral: 0.3)
        material.metallic = .init(floatLiteral: 0)
        return material
    }()
}
