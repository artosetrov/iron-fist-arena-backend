//
//  DefeatEmblem.swift
//  Hexbound
//
//  A lost fight's coat of arms (Art, 2026-12-31: "when I lose I want the same great
//  ending as when I win, only a bad one; now it is just a modal"). Every lost fight
//  on the dice table ends under it, and so does a fight the player walked out of.
//
//  It is the victory's emblem (`VictoryEmblem.swift`) on the same beats, with
//  everything that rose there coming down here. The horn runs out of breath, the two
//  headsman's swords fall points to the ground, He Who Remembers rises all the same,
//  the spears sag, and the banner with DEFEAT painted on it drops on its chain and
//  hangs crooked. Burnt pennants unroll with the same three numbers, the player's own
//  two dice fall out of the dark and split, crows come down to it, ash falls where the
//  embers went up, and the townsfolk boo and throw what they brought. Then he is laid
//  in his coffin: the world goes away, its walls come up round the screen, faces lean
//  over the rim, the lid swings over, and four nails put the light out.
//
//  One `Canvas`, a pure function of the time. Art: `Assets.xcassets/DefeatEmblem`,
//  cut by scripts/defeat_emblem_assets.py, and what the victory already has. The
//  sound is one file, mixed by scripts/sfx/defeat_knell.py, so that it cannot drift
//  from the picture. Prompts and jobs: docs/08_prompts/DEFEAT_EMBLEM_PROMPTS.md.
//

import SwiftUI
import UIKit

// MARK: - The pictures

/// Everything the emblem draws, unpacked once off the main thread.
struct DefeatEmblemArt: @unchecked Sendable {
    /// The victory's own, with night laid over them.
    let trophy, sword, rememberer, skull: CGImage
    /// The banner's rod with the top of its cloth, then the cloth under it in strips.
    let pole: CGImage
    let cloth: [CGImage]
    /// Height ÷ width of the whole banner.
    let bannerAspect: CGFloat
    /// Left, right, middle: the order they are drawn in.
    let pennants: [[CGImage]]
    /// The townsfolk in their boo, one picture a place in `VictoryCrowd.seats`.
    let people: [CGImage]
    let crows: [CGImage]
    /// Attack and guard, each: head, chest, legs.
    let dice: [[CGImage]]
    /// The coffin seen from inside, its lid, and who leans over its rim (`DefeatCoffin.leaners`).
    let walls, lid: CGImage
    let leaners: [CGImage]
    /// What the townsfolk throw, and what a tomato leaves on the eyes.
    let tomato, cabbage, bone, splat: CGImage

    /// Shares of the banner's height: where its cloth is cut into strips, and where the
    /// rod is (scripts/defeat_emblem_assets.py prints the rod).
    static let clothTop: CGFloat = 0.233
    static let rod: CGFloat = 0.138

    static func load(dice look: DiceLook) async -> DefeatEmblemArt? {
        let faces = await VictoryEmblemArt.faces(of: look)
        return await Task.detached(priority: .userInitiated) { unpack(dice: faces) }.value
    }

    private nonisolated static func unpack(dice: [[CGImage]]) -> DefeatEmblemArt? {
        guard let trophy = VictoryEmblemArt.bitmap("victory-trophy"),
              let sword = VictoryEmblemArt.bitmap("victory-sword"),
              let rememberer = VictoryEmblemArt.bitmap("victory-rememberer"),
              let skull = VictoryEmblemArt.bitmap("victory-skull"),
              let banner = VictoryEmblemArt.bitmap("defeat-banner"),
              let left = VictoryEmblemArt.bitmap("defeat-pennant-left"),
              let right = VictoryEmblemArt.bitmap("defeat-pennant-right"),
              let middle = VictoryEmblemArt.bitmap("defeat-pennant-middle"),
              let walls = VictoryEmblemArt.bitmap("defeat-coffin-inside"),
              let lid = VictoryEmblemArt.bitmap("reward-coffin-lid"),
              let tomato = VictoryEmblemArt.bitmap("crowd-tomato"),
              let cabbage = VictoryEmblemArt.bitmap("crowd-cabbage"),
              let bone = VictoryEmblemArt.bitmap("crowd-bone"),
              let splat = VictoryEmblemArt.bitmap("crowd-splat"),
              let pole = VictoryEmblemArt.slice(banner, from: 0, to: clothTop)
        else { return nil }
        let night = DarkFantasyTheme.defeatNight
        var atlases: [CharacterOrigin: UIImage] = [:]
        for race in VictoryCrowd.races { atlases[race] = UIImage(named: "stands-\(race.rawValue)") }
        let leaners: [CGImage] = DefeatCoffin.leaners.compactMap { leaner in
            VictoryCrowd.face(atlases[VictoryCrowd.races[leaner.race]], column: leaner.column, mood: .boo, dark: 0.2)
        }
        return DefeatEmblemArt(
            trophy: tinted(trophy, night, 0.5), sword: tinted(sword, night, 0.3),
            rememberer: tinted(rememberer, night, 0.34), skull: skull,
            pole: pole, cloth: VictoryEmblemArt.strips(banner, from: clothTop, count: 16),
            bannerAspect: CGFloat(banner.height) / CGFloat(max(banner.width, 1)),
            pennants: [left, right, middle].map { VictoryEmblemArt.strips($0, from: 0, count: 16) },
            people: VictoryCrowd.cut(.boo, darker: 0.08),
            crows: (1...4).compactMap { VictoryEmblemArt.bitmap("arrival-crow-\($0)") },
            dice: dice,
            walls: walls, lid: tinted(lid, DarkFantasyTheme.defeatBoards, 0.86),
            leaners: leaners,
            tomato: tomato, cabbage: cabbage, bone: bone,
            splat: tinted(splat, DarkFantasyTheme.defeatPulpDark, 0.22)
        )
    }

    /// The picture's own shape with so much of a colour laid over it: a filter per
    /// picture per frame is dear.
    private nonisolated static func tinted(_ image: CGImage, _ color: Color, _ strength: CGFloat) -> CGImage {
        let all = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        let made = UIGraphicsImageRenderer(size: all.size, format: format).image { ctx in
            UIImage(cgImage: image).draw(in: all)
            ctx.cgContext.setBlendMode(.sourceAtop)
            ctx.cgContext.setFillColor(UIColor(color).withAlphaComponent(strength).cgColor)
            ctx.cgContext.fill(all)
        }
        return made.cgImage ?? image
    }

    func thrown(_ kind: DefeatThrows.Kind) -> CGImage {
        switch kind {
        case .tomato: return tomato
        case .cabbage: return cabbage
        case .bone: return bone
        }
    }
}

// MARK: - The coffin

/// The box he is laid in, seen from inside it: the measures of `defeat-coffin-inside`.
enum DefeatCoffin {
    /// In the emblem's seconds: the world starts to go and for how long, the lid starts
    /// over, it is down, the four nails, and the dark.
    static let sink = 2.72, sinkFor = 0.56, lid = 3.3, shut = 3.5
    static let nails = [3.66, 3.82, 3.98, 4.14]
    static let end = 4.35

    /// The picture as it stands round a screen 402 × 874 once he lies in it.
    static let walls = CGSize(width: 650, height: 1156)
    /// The opening, in shares of the picture (scripts/defeat_emblem_assets.py prints it).
    static let hollow: [CGPoint] = [
        CGPoint(x: 0.3582, y: 0.1819), CGPoint(x: 0.3229, y: 0.2293), CGPoint(x: 0.2928, y: 0.2766),
        CGPoint(x: 0.2275, y: 0.324), CGPoint(x: 0.234, y: 0.3714), CGPoint(x: 0.2503, y: 0.4187),
        CGPoint(x: 0.2536, y: 0.4661), CGPoint(x: 0.2621, y: 0.5134), CGPoint(x: 0.2928, y: 0.5608),
        CGPoint(x: 0.3111, y: 0.6081), CGPoint(x: 0.3059, y: 0.6555), CGPoint(x: 0.3157, y: 0.7028),
        CGPoint(x: 0.3392, y: 0.7502), CGPoint(x: 0.3464, y: 0.7975), CGPoint(x: 0.4673, y: 0.8449),
        CGPoint(x: 0.5458, y: 0.8449), CGPoint(x: 0.651, y: 0.7975), CGPoint(x: 0.6529, y: 0.7502),
        CGPoint(x: 0.6817, y: 0.7028), CGPoint(x: 0.6935, y: 0.6555), CGPoint(x: 0.6928, y: 0.6081),
        CGPoint(x: 0.7209, y: 0.5608), CGPoint(x: 0.7314, y: 0.5134), CGPoint(x: 0.7294, y: 0.4661),
        CGPoint(x: 0.7451, y: 0.4187), CGPoint(x: 0.768, y: 0.3714), CGPoint(x: 0.7791, y: 0.324),
        CGPoint(x: 0.6935, y: 0.2766), CGPoint(x: 0.6843, y: 0.2293), CGPoint(x: 0.6379, y: 0.1819),
    ]
    /// The lid covers this much of the picture, and lets light through between its planks
    /// here (shares of its width). Its two battens let nothing through: the seams run
    /// only over these shares of its height.
    static let lidFrom = CGPoint(x: 0.2, y: 0.16), lidTo = CGPoint(x: 0.8, y: 0.865)
    static let seams: [CGFloat] = [0.215, 0.405, 0.6, 0.79]
    static let planks: [(from: CGFloat, to: CGFloat)] = [(0, 0.24), (0.33, 0.63), (0.71, 1)]
    /// Where the four nails go in, in their order.
    static let nailHeads = [
        CGPoint(x: 0.262, y: 0.37), CGPoint(x: 0.737, y: 0.37), CGPoint(x: 0.325, y: 0.73), CGPoint(x: 0.672, y: 0.73),
    ]

    /// Who leans over the rim: where on it, which of the townsfolk (his race in
    /// `VictoryCrowd.races`, his column of its atlas), how late.
    struct Leaner {
        let at: CGPoint
        let race, column: Int
        let late: Double
    }

    static let leaners = [
        Leaner(at: CGPoint(x: 0.238, y: 0.335), race: 0, column: 4, late: 0),       // the one-eyed man
        Leaner(at: CGPoint(x: 0.768, y: 0.335), race: 1, column: 4, late: 0.07),    // the orc, tongue out
        Leaner(at: CGPoint(x: 0.5, y: 0.186), race: 2, column: 3, late: 0.14),      // the undertaker, from the head end
        Leaner(at: CGPoint(x: 0.335, y: 0.745), race: 3, column: 6, late: 0.1),     // the demon
        Leaner(at: CGPoint(x: 0.662, y: 0.745), race: 4, column: 4, late: 0.17),    // the badger
        Leaner(at: CGPoint(x: 0.5, y: 0.842), race: 0, column: 8, late: 0.21),      // the bearded one, from the feet
    ]
    /// A leaner's face on a screen 402 wide.
    static let face = CGSize(width: 150, height: 168)

    /// The picture laid on a screen. The opening keeps its share of the screen, and the
    /// walls never end before the screen does.
    struct Box {
        /// One point of the drawing on this screen.
        let unit: CGFloat
        let frame: CGRect

        /// `zoom` 1 = he lies in it; more = the walls are still coming.
        init(w: CGFloat, h: CGFloat, zoom: CGFloat = 1) {
            let fits = min(w / 402, h / 874)
            unit = max(fits, w / DefeatCoffin.walls.width, h / DefeatCoffin.walls.height)
            let size = CGSize(width: DefeatCoffin.walls.width * unit * zoom, height: DefeatCoffin.walls.height * unit * zoom)
            frame = CGRect(x: (w - size.width) / 2, y: (h - size.height) / 2, width: size.width, height: size.height)
        }

        func at(_ share: CGPoint) -> CGPoint {
            CGPoint(x: frame.minX + share.x * frame.width, y: frame.minY + share.y * frame.height)
        }

        var hollow: Path {
            var path = Path()
            path.addLines(DefeatCoffin.hollow.map { at($0) })
            path.closeSubpath()
            return path
        }
    }
}

// MARK: - What the townsfolk throw

enum DefeatThrows {
    enum Kind { case tomato, cabbage, bone }

    /// When it leaves the crowd (the emblem's seconds), from where, where it lands: shares
    /// of the screen. A tomato stays on the eyes; a cabbage and a bone knock and fall away.
    struct Throw {
        let at: Double
        let kind: Kind
        let from, to: CGPoint
        let spin: Double
    }

    static let all = [
        Throw(at: 1.24, kind: .tomato, from: CGPoint(x: 0.30, y: 0.92), to: CGPoint(x: 0.165, y: 0.2), spin: 5),
        Throw(at: 1.50, kind: .cabbage, from: CGPoint(x: 0.72, y: 0.93), to: CGPoint(x: 0.80, y: 0.31), spin: -4),
        Throw(at: 1.78, kind: .tomato, from: CGPoint(x: 0.64, y: 0.92), to: CGPoint(x: 0.85, y: 0.145), spin: -6),
        Throw(at: 2.04, kind: .bone, from: CGPoint(x: 0.22, y: 0.94), to: CGPoint(x: 0.30, y: 0.47), spin: 9),
        Throw(at: 2.36, kind: .tomato, from: CGPoint(x: 0.58, y: 0.93), to: CGPoint(x: 0.93, y: 0.5), spin: -5),
        Throw(at: 3.02, kind: .tomato, from: CGPoint(x: 0.66, y: 0.80), to: CGPoint(x: 0.53, y: 0.585), spin: 6),
    ]
    static let flight = 0.32

    /// Whoever throws, heaves: the crowd's own push with every throw.
    static func heave(_ t: Double) -> Double {
        var sum = 0.0
        for toss in all {
            let p = (t - toss.at + 0.14) / 0.26
            if p > 0, p < 1 { sum += sin(p * .pi) }
        }
        return sum
    }
}

// MARK: - The emblem

struct DefeatEmblem: View {
    let art: DefeatEmblemArt?
    let tally: DuelTally
    /// Seconds since the knell began (negative: not yet).
    let t: Double
    /// Reduce Motion: the arms as they hang once everything is down, and no coffin. It only fades in.
    let still: Bool
    /// He walked out of the fight.
    var forfeited = false

    /// The beats, in the sound's own seconds (`defeat_knell.caf`); the coffin's are in `DefeatCoffin`.
    static let swords = [0.58, 0.71], hit = 1.0, diceLand = [1.98, 2.15]

    private static let flight = 0.34
    /// A die splits so long after it lands.
    private static let crack = 0.26
    /// Where the clock stands under Reduce Motion: everything is down, nothing goes yet.
    private static let rest = 2.62

    var body: some View {
        let clock = still ? Self.rest : t
        Canvas { ctx, size in
            guard let art, t > 0 else { return }
            paint(art, ctx, size, clock)
        }
        .opacity(still ? Cine.ramp(t, 0.8, Self.hit) : 1)
        .overlay(alignment: .bottom) {
            if forfeited {
                Text(tr("You left the fight", "Бой покинут"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                    .padding(.top, LayoutConstants.space2XL)
                    .padding(.bottom, LayoutConstants.space2XL)
                    .frame(maxWidth: .infinity)
                    // The crowd stands behind it.
                    .background(LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.9)],
                                               startPoint: .top, endPoint: .center))
                    .opacity(leaving)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The line of a fight he left: with the numbers, and gone before the coffin's walls.
    private var leaving: Double {
        let shown = Cine.ramp(t, Self.hit + 0.5, Self.hit + 0.9)
        return still ? shown : shown * (1 - Cine.ramp(t, DefeatCoffin.sink, DefeatCoffin.sink + 0.3))
    }

    // MARK: Measures

    /// Everything hangs on the banner's rod, as in `VictoryEmblem`.
    private struct Frame {
        let w, h: CGFloat
        /// The emblem's own unit: the screen's width, less on a short screen.
        var u: CGFloat { min(w, h * 0.6) }
        var mid: CGFloat { w / 2 }
        var pole: CGFloat { h * 0.372 }
        var heart: CGPoint { CGPoint(x: mid, y: h * 0.415) }
        /// One point of the drawing it was laid out on, a phone 402 wide.
        var pt: CGFloat { u / 402 }
    }

    private var sway: Double { still ? 0 : 1 }

    private static func noise(_ seed: Double) -> Double {
        let q = sin(seed * 127.1 + 11.7) * 43758.5453
        return q - q.rounded(.down)
    }

    private static func noise(_ seed: Int) -> Double { noise(Double(seed)) }
    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private static func out(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    /// Overshoots, then settles.
    private static func back(_ x: Double) -> Double { 1 + 2.4 * pow(x - 1, 3) + 1.4 * pow(x - 1, 2) }
    private static func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    private func picture(_ image: CGImage) -> Image { Image(decorative: image, scale: 1) }

    private func aspect(_ image: CGImage) -> CGFloat { CGFloat(image.height) / CGFloat(max(image.width, 1)) }

    /// What the banner's fall leaves in everything that hangs by it.
    private func jolt(_ t: Double) -> Double {
        let d = t - Self.hit
        return d > 0 && !still ? exp(-d * 6) * sin(d * 28) : 0
    }

    /// The knell shakes the air, the banner the ground, the lid and the nails the box.
    private func tremor(_ f: Frame, _ t: Double) -> CGSize {
        guard !still, GraphicsLoad.shakes else { return .zero }
        let d = t - Self.hit
        var push = Self.clamp(t / 0.25) * (1 - Self.clamp((t - 0.85) / 0.3)) * 1.5
        if d > 0 { push += 16 * exp(-d * 5) }
        if t > DefeatCoffin.shut { push += 20 * exp(-(t - DefeatCoffin.shut) * 6) }
        for nail in DefeatCoffin.nails where t > nail { push += 9 * exp(-(t - nail) * 15) }
        let reach = CGFloat(push) * f.pt
        return CGSize(width: CGFloat(sin(t * 47)) * reach, height: CGFloat(cos(t * 39)) * reach)
    }

    // MARK: Back to front

    private func paint(_ art: DefeatEmblemArt, _ base: GraphicsContext, _ size: CGSize, _ t: Double) {
        let f = Frame(w: size.width, h: size.height)
        let d = t - Self.hit
        let screen = Path(CGRect(origin: .zero, size: size))
        let abyss = DarkFantasyTheme.bgAbyss
        base.fill(screen, with: .color(abyss.opacity(0.72 * Self.clamp(t / 0.6))))

        // He is laid in it: the world goes away, the walls come up.
        let sunk = still ? 0 : Self.ease(Self.clamp((t - DefeatCoffin.sink) / DefeatCoffin.sinkFor))
        let shift = tremor(f, t)
        let box = DefeatCoffin.Box(w: f.w, h: f.h)
        // So far that the arms stand in the box's opening.
        let far = min(0.8, max(0.5, 0.72 * box.unit * 402 / f.u))
        let eye = f.h * 0.44

        var world = base
        world.translateBy(x: shift.width, y: shift.height)
        let small = 1 - (1 - far) * CGFloat(sunk)
        world.translateBy(x: f.mid, y: eye)
        world.scaleBy(x: small, y: small)
        world.translateBy(x: -f.mid, y: -eye)

        let glow = Self.clamp((d + 0.1) / 0.5)
        light(world, CGPoint(x: f.mid, y: f.h * 0.4), f.u, DarkFantasyTheme.defeatCorpseLight, 0.2 * glow)
        light(world, CGPoint(x: f.mid, y: eye), f.u * 0.5, DarkFantasyTheme.defeatBlood,
              0.12 * glow * (1 + 0.25 * sin(t * 5) * sway))
        ash(world, f, t, front: false)
        crows(art, world, f, t)
        trophy(art, world, f, t)
        swords(art, world, f, t)
        rememberer(art, world, f, t)
        pennants(art, world, f, t)
        banner(art, world, f, t)
        skull(art, world, f, t)
        numbers(world, f, t)
        dice(art, world, f, t)

        base.fill(screen, with: .radialGradient(
            Gradient(colors: [.clear, abyss.opacity(0.78 * Self.clamp(t / 0.6))]),
            center: CGPoint(x: f.mid, y: f.h * 0.43), startRadius: f.w * 0.5, endRadius: f.h * 0.72))

        // The townsfolk are nearer than the arms: they go away less.
        var near = base
        near.translateBy(x: shift.width, y: shift.height)
        let nearer = 1 - 0.1 * CGFloat(sunk)
        near.translateBy(x: f.mid, y: f.h)
        near.scaleBy(x: nearer, y: nearer)
        near.translateBy(x: -f.mid, y: -f.h)
        people(art, near, f, t)
        ash(near, f, t, front: true)
        guard !still else { return }
        if d > 0, d < 0.3 {
            base.fill(screen, with: .color(DarkFantasyTheme.defeatFlash.opacity(0.14 * (1 - d / 0.3))))
        }

        var inside = base
        inside.translateBy(x: shift.width, y: shift.height)
        coffin(art, inside, f, t, sunk)
        thrown(art, base, f, t)

        // The lid is down; the last nail, and there is nothing left to see.
        let boards = DarkFantasyTheme.defeatBoards
        let down = t - DefeatCoffin.shut
        if down > 0, down < 0.16 {
            base.fill(screen, with: .color(boards.opacity(0.5 * (1 - down / 0.16))))
        }
        let gone = Self.clamp((t - DefeatCoffin.nails[3] - 0.04) / 0.16)
        if gone > 0 { base.fill(screen, with: .color(boards.opacity(gone))) }
    }

    private func light(_ ctx: GraphicsContext, _ at: CGPoint, _ radius: CGFloat, _ color: Color, _ strength: Double) {
        guard strength > 0.004 else { return }
        var c = ctx
        c.blendMode = .plusLighter
        c.fill(Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)),
               with: .radialGradient(Gradient(colors: [color.opacity(strength), color.opacity(0)]),
                                     center: at, startRadius: 0, endRadius: radius))
    }

    private func shade(_ ctx: GraphicsContext, _ at: CGPoint, _ radius: CGFloat, _ strength: Double) {
        let ink = DarkFantasyTheme.bgAbyss
        ctx.fill(Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)),
                 with: .radialGradient(Gradient(colors: [ink.opacity(strength), ink.opacity(0)]),
                                       center: at, startRadius: radius * 0.18, endRadius: radius))
    }

    /// Ash comes down where the embers went up.
    private func ash(_ ctx: GraphicsContext, _ f: Frame, _ t: Double, front: Bool) {
        let d = t - Self.hit
        guard d > 0, !still else { return }
        for i in 0..<(front ? 26 : 80) {
            let born = Self.noise(i)
            let life = 1.7 + Self.noise(i + 2) * 1.9
            guard d >= born * 0.9 else { continue }
            let q = (d + born * life).truncatingRemainder(dividingBy: life) / life
            let drift = CGFloat(sin(t * 1.3 + Double(i)) * 9) * f.pt
            let x = f.mid + f.u * CGFloat((Self.noise(i + 9) - 0.5) * 1.3) + drift
            let y = f.h * CGFloat(0.14 + Self.noise(i + 4) * 0.5 + 0.2 * q)
            let side = CGFloat((front ? 1 : 1.3) * (1.2 + Self.noise(i + 6) * 2.4)) * f.pt
            let color = i % 5 == 0 ? DarkFantasyTheme.defeatBoneAsh : DarkFantasyTheme.defeatAsh
            ctx.fill(Path(CGRect(x: x, y: y, width: side, height: side * 0.8)),
                     with: .color(color.opacity(0.55 * (1 - q) * min(1, q * 6))))
        }
    }

    /// The knell brings them down to it.
    private func crows(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        guard !still, !art.crows.isEmpty else { return }
        for i in 0..<7 {
            let k = (t - 0.1 - Self.noise(i) * 0.55) / 1.9
            guard k > 0, k < 1 else { continue }
            let right = i % 2 == 1
            let from: Double = right ? 1.3 : -0.3
            let to = 0.34 + Self.noise(i + 5) * 0.32
            let high = 0.03 + Self.noise(i + 7) * 0.2, low = 0.5 + Self.noise(i + 2) * 0.14
            let side = f.w * CGFloat(0.13 + Self.noise(i + 1) * 0.1 + k * 0.08)
            var c = ctx
            c.translateBy(x: f.w * CGFloat(from + (to - from) * Self.out(k)),
                          y: f.h * CGFloat(high + (low - high) * k * k))
            c.rotate(by: .radians(right ? 0.3 : -0.3))
            if right { c.scaleBy(x: -1, y: 1) }
            c.opacity = Self.clamp(k * 5) * Self.clamp((1 - k) * 4)
            c.draw(picture(art.crows[(Int(t * 13) + i) % art.crows.count]),
                   in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }

    /// The spears and the skulls: they come down crooked and stay so.
    private func trophy(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let k = Self.clamp((t - 0.72) / 0.34)
        guard k > 0 else { return }
        let w = f.u * 1.3, down = Self.out(k)
        var c = ctx
        c.translateBy(x: f.mid, y: f.h * 0.44 - f.h * CGFloat((1 - down) * 0.2))
        c.rotate(by: .radians(-0.07 * down + 0.006 * sin(t * 0.7) * sway + jolt(t) * 0.01))
        c.opacity = Self.clamp(k * 2)
        c.draw(picture(art.trophy), in: CGRect(x: -w / 2, y: -f.h * 0.49, width: w, height: w * aspect(art.trophy)))
    }

    /// The headsman's swords, points to the ground: arms reversed.
    private func swords(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let length = min(f.h * 0.8, f.u * 1.42)
        let w = length / aspect(art.sword)
        for (i, landing) in Self.swords.enumerated() {
            let k = Self.clamp((t - landing + 0.24) / 0.24)
            guard k > 0 else { continue }
            let after = t - landing
            let ring = after > 0 && !still ? exp(-after * 6) * sin(after * 30) * 0.035 : 0
            let lean: Double = i == 0 ? 1 : -1
            var c = ctx
            c.translateBy(x: f.heart.x, y: f.heart.y)
            c.rotate(by: .radians(Double.pi + lean * (0.56 + ring)))
            // Turned over, down is up: they fall in from above.
            c.translateBy(x: 0, y: CGFloat(1 - k * k) * f.h * 0.8)
            c.opacity = Self.clamp(k * 2)
            c.draw(picture(art.sword), in: CGRect(x: -w / 2, y: -length * 0.54, width: w, height: length))
            if i == 1, after > 0, after < 0.25, !still {
                light(ctx, f.heart, f.w * 0.6, DarkFantasyTheme.defeatFlash, 0.3 * (1 - after / 0.25))
            }
        }
    }

    /// He rises all the same: he was paid.
    private func rememberer(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let k = Self.clamp((t - 0.55) / 0.42)
        guard k > 0 else { return }
        let w = f.u * 0.76, h = w * aspect(art.rememberer)
        let foot = f.pole + f.h * 0.02
        let breath = f.h * CGFloat(0.0015 * sin(t * 0.8) * sway + 0.006 * jolt(t))
        let y = foot - h + CGFloat(1 - Self.back(k)) * h * 0.7 + breath
        var c = ctx
        c.clip(to: Path(CGRect(x: -f.w, y: -f.h, width: f.w * 3, height: f.h + foot)))
        c.opacity = Self.clamp(k * 2.5)
        c.draw(picture(art.rememberer), in: CGRect(x: f.mid - w / 2, y: y, width: w, height: h))
    }

    // MARK: Cloth

    /// Left, right, middle: centre and width in units, height in screens, delay after the hit.
    private static let hung: [(x: CGFloat, w: CGFloat, h: CGFloat, delay: Double)] = [
        (-0.292, 0.275, 0.455, 0.16), (0.292, 0.275, 0.455, 0.24), (0, 0.345, 0.52, 0.32),
    ]

    private func pennants(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let top = f.pole + f.u * 0.02
        for (i, place) in Self.hung.enumerated() {
            let k = Self.clamp((t - Self.hit - place.delay) / 0.34)
            guard k > 0 else { continue }
            let w = f.u * place.w, h = f.h * place.h * CGFloat(max(0.03, Self.back(k)))
            let x = f.mid + f.u * place.x
            let step = h / CGFloat(max(art.pennants[i].count, 1))
            for (j, strip) in art.pennants[i].enumerated() {
                let v = Double(j) / Double(art.pennants[i].count)
                let drift = CGFloat(sin(t * 1.3 - v * 3 + Double(i) * 1.4) * 0.03 * v * sway) * w
                ctx.draw(picture(strip), in: CGRect(x: x - w / 2 + drift, y: top + step * CGFloat(j), width: w, height: step + 0.7))
            }
            // The banner over it keeps its upper half in the dark.
            let dark = CGRect(x: x - w * 0.47, y: top, width: w * 0.94, height: h * 0.6)
            ctx.fill(Path(dark), with: .linearGradient(
                Gradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.5), DarkFantasyTheme.bgAbyss.opacity(0)]),
                startPoint: CGPoint(x: x, y: dark.minY), endPoint: CGPoint(x: x, y: dark.maxY)))
        }
    }

    /// It drops on its chain, jerks, and hangs crooked.
    private func banner(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let d = t - Self.hit
        let k = Self.clamp((d + 0.24) / 0.24)
        guard k > 0 else { return }
        let w = f.u * 1.07, h = w * art.bannerAspect
        let fall = k * k, hung = max(0, d)
        let rod = h * DefeatEmblemArt.rod
        let top = DefeatEmblemArt.clothTop
        var swing = 0.01 * sin(t * 1.9) * sway
        var jerk = 0.0
        if d > 0, !still {
            swing += 0.12 * exp(-2.6 * hung) * sin(hung * 8.5)
            jerk = 9 * exp(-hung * 7) * sin(hung * 21)
        }
        var c = ctx
        c.translateBy(x: f.mid, y: f.pole - f.h * CGFloat((1 - fall) * 0.56) + CGFloat(jerk) * f.pt)
        c.rotate(by: .radians(0.03 * Self.clamp(d / 0.3) + swing - 0.1 * (1 - fall)))
        c.opacity = Self.clamp(k * 3)
        let step = h * (1 - top) / CGFloat(max(art.cloth.count, 1))
        for (j, strip) in art.cloth.enumerated() {
            let v = Double(j) / Double(art.cloth.count)
            let drift = CGFloat(sin(t * 1.8 - v * 4) * 0.009 * v * sway) * h
            c.draw(picture(strip), in: CGRect(x: -w / 2 + drift, y: h * top - rod + step * CGFloat(j), width: w, height: step + 0.7))
        }
        c.draw(picture(art.pole), in: CGRect(x: -w / 2, y: -rod, width: w, height: h * top + 0.6))
    }

    /// The townsfolk: nobody hops for joy. They rock, they shake their heads, and whoever throws, heaves.
    private func people(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let came = Self.clamp(t / 0.5)
        let dark = CGRect(x: -60, y: f.h * 0.76, width: f.w + 120, height: f.h * 0.24 + 60)
        ctx.fill(Path(dark), with: .linearGradient(
            Gradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0), DarkFantasyTheme.bgAbyss.opacity(0.85 * came)]),
            startPoint: CGPoint(x: 0, y: dark.minY), endPoint: CGPoint(x: 0, y: f.h * 0.9)))
        guard art.people.count == VictoryCrowd.seats.count else { return }
        // By the height: on a short phone their heads must stay under the numbers.
        let unit = max(f.w / 480, f.h / 852)
        let heave = still ? 0 : DefeatThrows.heave(t)
        for (seat, face) in zip(VictoryCrowd.seats, art.people) {
            let row = VictoryCrowd.rows[seat.row]
            let up = Self.clamp((t - seat.delay - 0.06 * Double(seat.row)) / 0.4)
            guard up > 0 else { continue }
            let w = DuelStands.cell.width * row.size * unit, h = DuelStands.cell.height * row.size * unit
            // Sullen under the knell, loud once the banner is down.
            let wild = (0.35 + 0.65 * Self.clamp((t - Self.hit - seat.delay) / 0.25)) * sway
            let beat = t * seat.tempo * 6.1 + seat.phase
            let rock = abs(sin(beat * 0.5)) * 5 * wild + 9 * heave * (0.4 + Self.noise(seat.phase))
            let x = f.w * seat.x + CGFloat(sin(beat) * 3.5 * wild) * unit
            let y = f.h - row.lift * unit + CGFloat(1 - Self.back(up)) * h * 1.3 - CGFloat(rock) * row.size * unit
            var c = ctx
            c.translateBy(x: x, y: y)
            c.rotate(by: .radians(sin(beat) * 0.1 * wild))
            if seat.flipped { c.scaleBy(x: -1, y: 1) }
            c.draw(picture(face), in: CGRect(x: -w / 2, y: -h, width: w, height: h))
        }
    }

    // MARK: The fight's numbers

    /// The rounds: middle of the digits in screens, their size in units, delay after the hit.
    private static let roundsY: CGFloat = 0.695, roundsSize: CGFloat = 0.135, roundsAt = 0.72

    /// The same skull on two blades over the rounds, stamped in with the number. On a
    /// short phone it stands on the number and covers the banner's torn edge, never the word.
    private func skull(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let k = Self.clamp((t - Self.hit - Self.roundsAt) / 0.2)
        guard k > 0 else { return }
        let point = f.pole + f.u * 1.07 * art.bannerAspect * (1 - DefeatEmblemArt.rod)
        let digits = f.h * Self.roundsY - f.u * Self.roundsSize * 0.42
        let gap = f.u * 0.012
        let h = min(f.u * 0.2, max(f.u * 0.155, digits - point - gap * 2))
        let w = h / aspect(art.skull)
        let at = CGPoint(x: f.mid, y: digits - gap - h / 2)
        let scale = CGFloat(1.8 - 0.8 * Self.out(k))
        shade(ctx, CGPoint(x: at.x, y: at.y + h * 0.05), h * 0.85, 0.7 * k)
        var c = ctx
        c.opacity = k
        c.translateBy(x: at.x, y: at.y)
        c.scaleBy(x: scale, y: scale)
        c.draw(picture(art.skull), in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    /// The same three numbers. What he took is the one that burns.
    private func numbers(_ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let u = f.u, d = t - Self.hit
        let side = f.h * 0.713
        let rows: [(value: Int, label: String, color: Color, x: CGFloat, y: CGFloat, size: CGFloat, room: CGFloat, at: Double)] = [
            (tally.rounds, tr(tally.rounds == 1 ? "ROUND" : "ROUNDS", ruPlural(tally.rounds, "РАУНД", "РАУНДА", "РАУНДОВ")), DarkFantasyTheme.textPrimary, 0, f.h * Self.roundsY, Self.roundsSize, 0.27, Self.roundsAt),
            (tally.dealt, tr("DEALT", "НАНЕСЕНО"), DarkFantasyTheme.defeatDealt, -0.292, side, 0.105, 0.215, 0.94),
            (tally.taken, tr("TAKEN", "ПОЛУЧЕНО"), DarkFantasyTheme.defeatTaken, 0.292, side, 0.105, 0.215, 1.06),
        ]
        for row in rows {
            let k = Self.clamp((d - row.at) / 0.2)
            guard k > 0 else { continue }
            let value = Int((Double(row.value) * Self.out(Self.clamp((d - row.at) / 0.5))).rounded())
            var c = ctx
            c.opacity = k
            c.translateBy(x: f.mid + row.x * u, y: row.y)
            let labelSize = max(LayoutConstants.textCaption, u * 0.035)
            inked(c, row.label, DarkFantasyTheme.victoryTally(labelSize), DarkFantasyTheme.gateParchment,
                  y: u * row.size * 0.5 + labelSize * 0.8, room: u * row.room, outline: 1.2)
            let scale = CGFloat(1.8 - 0.8 * Self.out(k))
            c.scaleBy(x: scale, y: scale)
            inked(c, "\(value)", DarkFantasyTheme.victoryTally(u * row.size).weight(.semibold), row.color,
                  y: 0, room: u * row.room, outline: 2)
        }
    }

    /// One line, centred, stamped round with ink; a number too long for its cloth shrinks.
    private func inked(_ ctx: GraphicsContext, _ line: String, _ font: Font, _ color: Color,
                       y: CGFloat, room: CGFloat, outline: CGFloat) {
        let face = ctx.resolve(Text(line).font(font).foregroundStyle(color))
        let ink = ctx.resolve(Text(line).font(font).foregroundStyle(DarkFantasyTheme.titleInk))
        let wide = face.measure(in: CGSize(width: 1000, height: 200)).width
        var c = ctx
        c.translateBy(x: 0, y: y)
        if wide > room { c.scaleBy(x: room / wide, y: room / wide) }
        for (dx, dy) in [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0), (0.7, 0.7), (-0.7, 0.7), (0.7, -0.7), (-0.7, -0.7), (0.0, 2.0)] {
            c.draw(ink, at: CGPoint(x: CGFloat(dx) * outline, y: CGFloat(dy) * outline))
        }
        c.draw(face, at: .zero)
    }

    // MARK: The dice

    /// The broken edge of a die, top to bottom, in widths of its picture.
    private static let fracture: [CGPoint] = [
        CGPoint(x: 0.09, y: -0.62), CGPoint(x: -0.07, y: -0.24), CGPoint(x: 0.11, y: -0.03),
        CGPoint(x: -0.06, y: 0.22), CGPoint(x: 0.08, y: 0.62),
    ]

    /// The two dice he threw all fight fall out of the dark, bounce, and split.
    private func dice(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        guard art.dice.count == 2 else { return }
        for i in 0..<2 {
            let dir: Double = i == 0 ? -1 : 1
            let q = t - Self.diceLand[i] + Self.flight
            guard q > 0 else { continue }
            var at = CGPoint(x: f.mid + CGFloat(dir) * f.u * 0.292, y: f.h * 0.598)
            var turn = SIMD3<Double>(-0.42, 0.36 * dir, -0.05 * dir)
            var scale = 1.0
            if q < Self.flight {
                let p = q / Self.flight, k = 1 - p
                let above = -60 * f.pt
                at.y = above + (at.y - above) * CGFloat(p * p)
                at.x += CGFloat(dir * k) * 34 * f.pt
                scale += k * 0.45
                turn += SIMD3<Double>(-k * 7, -k * dir * 6, k * dir * 5)
            } else if !still {
                let p = q - Self.flight
                at.y -= CGFloat(abs(sin(p * 15)) * 20 * exp(-p * 7)) * f.pt
                turn.z += exp(-p * 5) * sin(p * 13) * 0.22 * dir
            }
            let side = f.u * 0.158 * CGFloat(scale)
            let since = q - Self.flight - Self.crack
            let split = Self.out(Self.clamp(since / 0.14))
            shade(ctx, CGPoint(x: at.x, y: at.y + side * 0.18), side * 1.05, 0.8)
            if split > 0 {
                half(ctx, at, side, turn, faces: art.dice[i], front: i, sign: -1, split)
                half(ctx, at, side, turn, faces: art.dice[i], front: i, sign: 1, split)
            } else {
                EmblemDie.draw(ctx, at: at, side: side, turn: turn, faces: art.dice[i], front: i)
            }
            chips(ctx, f, at, since, die: i)
        }
    }

    /// One half of a split die: the same cube behind its side of the broken edge.
    private func half(_ ctx: GraphicsContext, _ at: CGPoint, _ side: CGFloat, _ turn: SIMD3<Double>,
                      faces: [CGImage], front: Int, sign: CGFloat, _ split: Double) {
        // The cube stands wider than its face.
        let w = side * 1.3
        let apart = CGFloat(split) * w
        let lift: CGFloat = sign > 0 ? 0.06 : -0.02
        let tilt: Double = sign > 0 ? 0.2 : -0.11
        let edge = Self.fracture.map { CGPoint(x: $0.x * w, y: $0.y * w) }
        var piece = Path()
        piece.move(to: CGPoint(x: sign * w, y: -w))
        for point in edge { piece.addLine(to: point) }
        piece.addLine(to: CGPoint(x: sign * w, y: w))
        piece.closeSubpath()
        var line = Path()
        line.addLines(edge)
        var c = ctx
        c.translateBy(x: at.x + sign * apart * 0.07, y: at.y + lift * apart)
        c.rotate(by: .radians(tilt * split))
        c.clip(to: piece)
        EmblemDie.draw(c, at: .zero, side: side, turn: turn, faces: faces, front: front)
        // Raw bone along the break, then ink.
        c.stroke(line, with: .color(DarkFantasyTheme.titleInk.opacity(0.9 * split)),
                 style: StrokeStyle(lineWidth: side * 0.066, lineJoin: .round))
    }

    private func chips(_ ctx: GraphicsContext, _ f: Frame, _ at: CGPoint, _ since: Double, die: Int) {
        guard since > 0, since < 0.7, !still else { return }
        let side = 2.4 * f.pt
        for i in 0..<7 {
            let angle = -1.57 + (Self.noise(i + die * 11) - 0.5) * 2.6
            let speed = 70 + Self.noise(i + 3 + die * 7) * 90
            let x = at.x + CGFloat(cos(angle) * speed * since) * f.pt
            let y = at.y + CGFloat(sin(angle) * speed * since + 420 * since * since) * f.pt
            ctx.fill(Path(CGRect(x: x, y: y, width: side, height: side)),
                     with: .color(DarkFantasyTheme.defeatBoneAsh.opacity(1 - since / 0.7)))
        }
    }

    // MARK: The coffin

    /// The coffin, from inside. Its walls come in from beyond the screen's edges.
    private func coffin(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double, _ sunk: Double) {
        guard sunk > 0 else { return }
        let coming = 1 - sunk
        let box = DefeatCoffin.Box(w: f.w, h: f.h, zoom: CGFloat(1 + 1.5 * coming * coming))
        let boards = DarkFantasyTheme.defeatBoards
        if t < DefeatCoffin.shut { leaners(art, ctx, box, f, t) }
        var walls = ctx
        walls.opacity = Self.clamp(sunk * 1.6)
        walls.draw(picture(art.walls), in: box.frame)
        // The far opening is brighter than the box: the walls stay in the dark.
        var around = Path(CGRect(x: -40, y: -40, width: f.w + 80, height: f.h + 80))
        around.addPath(box.hollow)
        ctx.fill(around, with: .color(boards.opacity(0.34 * sunk)), style: FillStyle(eoFill: true))
        lid(art, ctx, box, f, t)
    }

    /// Faces over the rim, heads to the middle. The walls hide the rest of them.
    private func leaners(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ box: DefeatCoffin.Box, _ f: Frame, _ t: Double) {
        guard art.leaners.count == DefeatCoffin.leaners.count else { return }
        let w = DefeatCoffin.face.width * box.unit, h = DefeatCoffin.face.height * box.unit
        for (i, leaner) in DefeatCoffin.leaners.enumerated() {
            let up = Self.clamp((t - DefeatCoffin.sink - 0.2 - leaner.late) / 0.3)
            guard up > 0 else { continue }
            let p = box.at(leaner.at)
            let angle = atan2(Double(f.h / 2 - p.y), Double(f.mid - p.x)) + Double.pi / 2
            let jeer = sin(t * 9 + Double(i) * 1.7)
            let drop = h * CGFloat((1 - Self.back(up)) * 0.9 + 0.34) - CGFloat(abs(jeer) * 4) * box.unit
            var c = ctx
            c.translateBy(x: p.x, y: p.y)
            c.rotate(by: .radians(angle + jeer * 0.05))
            c.translateBy(x: 0, y: drop)
            if p.x > f.mid + 1 { c.scaleBy(x: -1, y: 1) }
            c.draw(picture(art.leaners[i]), in: CGRect(x: -w / 2, y: -h, width: w, height: h))
        }
    }

    /// The lid swings over from the left and comes down; four nails put the light out.
    private func lid(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ box: DefeatCoffin.Box, _ f: Frame, _ t: Double) {
        let over = Self.clamp((t - DefeatCoffin.lid) / (DefeatCoffin.shut - DefeatCoffin.lid))
        guard over > 0 else { return }
        let isShut = t >= DefeatCoffin.shut
        let driven = DefeatCoffin.nails.filter { t >= $0 }.count
        // How much light is left: less with every nail.
        let left = 1 - Double(driven) / Double(DefeatCoffin.nails.count)
        let boards = DarkFantasyTheme.defeatBoards, warm = DarkFantasyTheme.defeatSeamLight
        let a = box.at(DefeatCoffin.lidFrom), b = box.at(DefeatCoffin.lidTo)
        let wide = b.x - a.x, tall = b.y - a.y
        let across = CGFloat(over * over)
        let lip = 8 * box.unit

        var c = ctx
        c.clip(to: box.hollow)
        c.fill(Path(CGRect(x: a.x, y: a.y, width: wide * (isShut ? 1 : across), height: tall)),
               with: .color(boards.opacity(isShut ? 1 : 0.5 * over * over)))
        c.draw(picture(art.lid), in: CGRect(x: a.x - lip, y: a.y, width: (wide + lip * 2) * across, height: tall))
        guard isShut else { return }

        // Light through the seams between its planks. The two battens let nothing through.
        let flicker = left * (0.75 + 0.25 * sin(t * 31) * sin(t * 13))
        let reach = 5 * box.unit
        var seams = c
        seams.blendMode = .plusLighter
        for (i, share) in DefeatCoffin.seams.enumerated() {
            let x = a.x + wide * share + CGFloat(sin(Double(i) * 5.1) * 3) * box.unit
            let strength = 0.85 * flicker * (0.7 + 0.3 * Self.noise(i + driven))
            let glow = Gradient(colors: [warm.opacity(0), warm.opacity(strength), warm.opacity(0)])
            for plank in DefeatCoffin.planks {
                let seam = CGRect(x: x - reach, y: a.y + tall * plank.from, width: reach * 2, height: tall * (plank.to - plank.from))
                seams.fill(Path(seam), with: .linearGradient(glow, startPoint: CGPoint(x: seam.minX, y: 0),
                                                             endPoint: CGPoint(x: seam.maxX, y: 0)))
            }
        }

        // The seam round the lid, the dark, and what the nails knock out of the wood.
        ctx.stroke(box.hollow, with: .color(warm.opacity(0.42 * left)), lineWidth: 2.2 * box.unit)
        ctx.fill(Path(CGRect(x: -40, y: -40, width: f.w + 80, height: f.h + 80)),
                 with: .color(boards.opacity(1 - 0.5 * left)))
        let speck = 2 * box.unit
        for (i, head) in DefeatCoffin.nailHeads.enumerated() {
            let since = t - DefeatCoffin.nails[i]
            guard since > 0 else { continue }
            let p = box.at(head)
            light(ctx, p, 46 * box.unit, warm, 0.75 * exp(-since * 16))
            let dust = Self.clamp(1 - since / 0.5) * 0.8
            guard dust > 0 else { continue }
            for j in 0..<9 {
                let angle = Self.noise(j + i * 13) * 6.283, speed = 30 + Self.noise(j + i * 5) * 60
                let x = p.x + CGFloat(cos(angle) * speed * since) * box.unit
                let y = p.y + CGFloat(sin(angle) * speed * since * 0.6 + 380 * since * since) * box.unit
                ctx.fill(Path(CGRect(x: x, y: y, width: speck, height: speck)),
                         with: .color(DarkFantasyTheme.defeatNailDust.opacity(dust)))
            }
        }
    }

    // MARK: What they throw

    /// It comes at the eyes and stays on them.
    private func thrown(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let driven = DefeatCoffin.nails.filter { t >= $0 }.count
        let left = 1 - Double(driven) / Double(DefeatCoffin.nails.count)
        // Behind the lid there is little of it to see.
        let dim = t >= DefeatCoffin.shut ? 0.3 * left : 1
        for (i, toss) in DefeatThrows.all.enumerated() {
            let p = (t - toss.at) / DefeatThrows.flight
            guard p > 0 else { continue }
            let to = CGPoint(x: f.w * toss.to.x, y: f.h * toss.to.y)
            let image = art.thrown(toss.kind)
            if p < 1 {
                let from = CGPoint(x: f.w * toss.from.x, y: f.h * toss.from.y)
                let size = 40 * f.pt * CGFloat(0.35 + 1.5 * p * p)
                let arc = CGFloat(sin(p * .pi) * 70) * f.pt
                var c = ctx
                c.translateBy(x: from.x + (to.x - from.x) * CGFloat(p), y: from.y + (to.y - from.y) * CGFloat(p) - arc)
                c.rotate(by: .radians(p * toss.spin))
                c.draw(picture(image), in: CGRect(x: -size / 2, y: -size / 2, width: size, height: size * aspect(image)))
                continue
            }
            let since = t - toss.at - DefeatThrows.flight
            if toss.kind == .tomato {
                splat(art, ctx, f, to, since, turn: Self.noise(i) * 6.283, dim: dim)
                continue
            }
            // A cabbage and a bone only knock, and fall away.
            guard since < 0.9 else { continue }
            let size = 74 * f.pt * CGFloat(1 - since * 0.3)
            let aside: Double = i % 2 == 1 ? 46 : -46
            let x = to.x + CGFloat(aside * since) * f.pt
            let y = to.y + CGFloat(-60 * since + 760 * since * since) * f.pt
            var c = ctx
            c.opacity = dim
            c.translateBy(x: x, y: y)
            c.rotate(by: .radians(toss.spin + since * toss.spin * 1.4))
            c.draw(picture(image), in: CGRect(x: -size / 2, y: -size / 2, width: size, height: size * aspect(image)))
            if since < 0.12 {
                light(ctx, to, 60 * f.pt, DarkFantasyTheme.defeatFlash, 0.25 * (1 - since / 0.12))
            }
        }
    }

    /// Where the pulp runs down from a tomato: across it in its widths, and how far.
    private static let runs: [(x: CGFloat, long: Double)] = [(-0.16, 0.7), (0.1, 1), (0.24, 0.5)]

    private func splat(_ art: DefeatEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ at: CGPoint, _ since: Double,
                       turn: Double, dim: Double) {
        let squash = 1 + 0.45 * exp(-since * 16)
        let slide = 20 * (1 - exp(-since * 0.8))
        let w = 108 * f.pt, h = w * aspect(art.splat)
        let run = 4.4 * f.pt
        var c = ctx
        c.opacity = dim * Self.clamp(1.4 - since * 0.08)
        c.translateBy(x: at.x, y: at.y + CGFloat(slide) * f.pt)
        for trail in Self.runs {
            let tall = CGFloat(slide * 2.4 * trail.long + 6) * f.pt
            c.fill(Path(CGRect(x: trail.x * w - run / 2, y: 0, width: run, height: tall)),
                   with: .color(DarkFantasyTheme.defeatPulp.opacity(0.85)))
        }
        c.rotate(by: .radians(turn))
        c.scaleBy(x: CGFloat(squash), y: CGFloat(max(0.7, 2 - squash)))
        c.draw(picture(art.splat), in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }
}
