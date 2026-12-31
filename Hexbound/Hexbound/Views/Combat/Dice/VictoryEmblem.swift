//
//  VictoryEmblem.swift
//  Hexbound
//
//  A won fight's coat of arms (Art, 2026-12-26: SLAIN "is a plate I don't like",
//  "it has to be like a coat of arms": He Who Remembers, the dice, the swords,
//  the weapons, and the people below). Every won fight on the dice table ends
//  under it, an arena duel and a dungeon boss alike.
//
//  The horn sounds, two headsman's swords cross, He Who Remembers rises behind
//  them, spears with skulls fan out, and the banner with VICTORY painted on it
//  comes down (`hit`). Three pennants unroll under it with the fight's numbers,
//  the player's own two dice of this match land on the outer ones, a skull on two
//  blades is stamped over the rounds, and the townsfolk of all five
//  races cheer along the lower edge (Art, 2026-12-27; until then they knelt).
//  After a duel they carry the beaten rival in over their heads in his open coffin,
//  toss him twice and throw him out over the top (Art, 2026-12-28: "let's do
//  something fun with Victory too"): he comes down on the card after it
//  (`RivalCoffin.swift`), where he is nailed shut.
//
//  One `Canvas`, a pure function of the time. Art: `Assets.xcassets/VictoryEmblem`,
//  cut by scripts/victory_emblem_assets.py; prompts, jobs and the sound:
//  docs/08_prompts/VICTORY_EMBLEM_PROMPTS.md.
//

import SwiftUI
import UIKit

/// The fight in three numbers.
struct DuelTally: Equatable {
    var rounds: Int
    var dealt: Int
    var taken: Int

    var spoken: String {
        tr("\(rounds) \(rounds == 1 ? "round" : "rounds"). Dealt \(dealt), took \(taken).", "\(rounds) \(ruPlural(rounds, "раунд", "раунда", "раундов")). Нанесено \(dealt), получено \(taken).")
    }
}

// MARK: - The pictures

/// Everything the emblem draws, unpacked once off the main thread. What hangs is
/// cut into strips, so that it can sway without a clip per strip per frame.
struct VictoryEmblemArt: @unchecked Sendable {
    let trophy, sword, rememberer, banner, skull: CGImage
    /// The cheering townsfolk, one picture a place in `VictoryCrowd.seats`.
    let people: [CGImage]
    /// The pole with its rings, then the cloth under it.
    let pole: CGImage
    let cloth: [CGImage]
    /// Left, right, middle: the order they are drawn in.
    let pennants: [[CGImage]]
    let crows: [CGImage]
    /// Attack and guard, each: head, chest, legs.
    let dice: [[CGImage]]
    /// The beaten rival in his open coffin; nil = nobody is carried.
    let coffin: CGImage?

    /// Where the cloth begins, as a share of the banner's height (the script prints it).
    static let clothTop: CGFloat = 0.233

    /// `beaten`: the portrait of the rival the townsfolk carry, if they carry one.
    static func load(dice look: DiceLook, beaten: UIImage? = nil) async -> VictoryEmblemArt? {
        let dice = await faces(of: look)
        return await Task.detached(priority: .userInitiated) { unpack(dice: dice, beaten: beaten) }.value
    }

    /// The player's two dice, attack and guard, each: head, chest, legs. Empty when a
    /// face is missing. The emblem of a lost fight shows the same two (`DefeatEmblem`).
    static func faces(of look: DiceLook) async -> [[CGImage]] {
        let kinds: [DiceKind] = [.attack, .guardDie]
        var dice: [[CGImage]] = []
        for kind in kinds {
            // Server faces 0, 2 and 4: head, chest, legs.
            dice.append(await DiceFaceArt.pictures([0, 2, 4].map {
                DiceFaceArt.Face(kind: kind, serverFace: $0, runeAsset: nil, look: look)
            }))
        }
        return dice.allSatisfy { $0.count == 3 } ? dice : []
    }

    private nonisolated static func unpack(dice: [[CGImage]], beaten: UIImage?) -> VictoryEmblemArt? {
        guard let trophy = bitmap("victory-trophy"), let sword = bitmap("victory-sword"),
              let rememberer = bitmap("victory-rememberer"), let banner = bitmap("victory-banner"), let left = bitmap("victory-pennant-left"),
              let right = bitmap("victory-pennant-right"), let middle = bitmap("victory-pennant-middle"),
              let skull = bitmap("victory-skull"),
              let pole = slice(banner, from: 0, to: clothTop)
        else { return nil }
        return VictoryEmblemArt(
            trophy: trophy, sword: sword, rememberer: rememberer, banner: banner, skull: skull,
            people: VictoryCrowd.cut(),
            pole: pole, cloth: strips(banner, from: clothTop, count: 16),
            pennants: [left, right, middle].map { strips($0, from: 0, count: 16) },
            crows: (1...4).compactMap { bitmap("arrival-crow-\($0)") },
            dice: dice,
            coffin: beaten.flatMap(VictoryToss.coffin)
        )
    }

    nonisolated static func bitmap(_ name: String) -> CGImage? {
        guard let image = UIImage(named: name) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }.cgImage
    }

    nonisolated static func slice(_ image: CGImage, from: CGFloat, to: CGFloat) -> CGImage? {
        let h = CGFloat(image.height)
        let top = (from * h).rounded(), bottom = (to * h).rounded()
        return image.cropping(to: CGRect(x: 0, y: top, width: CGFloat(image.width), height: bottom - top))
    }

    nonisolated static func strips(_ image: CGImage, from: CGFloat, count: Int) -> [CGImage] {
        (0..<count).compactMap { i in
            slice(image, from: from + (1 - from) * CGFloat(i) / CGFloat(count),
                  to: from + (1 - from) * CGFloat(i + 1) / CGFloat(count))
        }
    }
}

// MARK: - The townsfolk

/// Who cheers along the lower edge: the people of the stands beside the duel table
/// (`DuelStands/stands-<race>`), three rows deep. After a lost fight the same seats hold
/// their heads (`DefeatEmblem`).
enum VictoryCrowd {
    struct Seat {
        let row: Int
        /// Share of the screen's width.
        let x: CGFloat
        let race: CharacterOrigin
        /// Column of the race's atlas.
        let column: Int
        /// The atlas looks right; whoever is right of the middle turns to the banner.
        let flipped: Bool
        let phase, tempo, delay: Double
    }

    /// Size, how high the waist is over the screen's edge, how dark: back to front.
    static let rows: [(size: CGFloat, lift: CGFloat, dark: CGFloat)] = [(0.95, 76, 0.5), (1.15, 32, 0.26), (1.42, -32, 0.04)]
    static let races: [CharacterOrigin] = [.human, .orc, .skeleton, .demon, .dogfolk]

    static let seats: [Seat] = {
        var list: [Seat] = []
        for (row, count) in [9, 8, 7].enumerated() {
            for k in 0..<count {
                // Seven and fifty share no divisor: nobody comes twice, neighbours differ in race.
                let i = list.count, person = i * 7 % 50
                let x = (CGFloat(k) + 0.5) / CGFloat(count) * 1.08 - 0.04
                list.append(Seat(row: row, x: x, race: races[person % 5], column: person / 5, flipped: x > 0.5,
                                 phase: Double(i) * 2.4, tempo: 0.85 + 0.05 * Double(i * 3 % 8),
                                 delay: 0.04 * Double(i * 5 % 6)))
            }
        }
        return list
    }()

    /// Dark is painted into the pictures: a filter per head per frame is dear.
    /// `mood` is their row of the stands' atlas; `darker` lays so much more night on every row.
    static func cut(_ mood: DuelStands.Mood = .roar, darker: CGFloat = 0) -> [CGImage] {
        var atlases: [CharacterOrigin: UIImage] = [:]
        for race in races { atlases[race] = UIImage(named: "stands-\(race.rawValue)") }
        return seats.compactMap { seat in
            face(atlases[seat.race], column: seat.column, mood: mood, dark: rows[seat.row].dark + darker)
        }
    }

    /// One of them out of his race's atlas, with so much night over him.
    static func face(_ atlas: UIImage?, column: Int, mood: DuelStands.Mood, dark: CGFloat) -> CGImage? {
        let size = DuelStands.cell
        let night = UIColor(DarkFantasyTheme.bgAbyss)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        format.preferredRange = .standard
        let row = CGFloat(mood.rawValue)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            atlas?.draw(at: CGPoint(x: -CGFloat(column) * size.width, y: -row * size.height))
            ctx.cgContext.setBlendMode(.sourceAtop)
            ctx.cgContext.setFillColor(night.withAlphaComponent(dark).cgColor)
            ctx.cgContext.fill(CGRect(origin: .zero, size: size))
        }.cgImage
    }
}

// MARK: - The rival in his coffin

/// The beaten rival on the crowd's hands: carried in from the left, tossed twice,
/// thrown out over the top of the screen, where the card's coffin falls from.
enum VictoryToss {
    /// In the emblem's seconds.
    static let comes = 1.5, arrives = 2.4, throwAt = 3.56
    /// Off the hands, back on them, how high (points on a phone 874 tall).
    static let tosses: [(up: Double, down: Double, height: Double)] = [(2.45, 2.85, 30), (2.88, 3.34, 58)]
    private static let gone = 4.3

    /// The picture's room round the coffin, for the lid behind it and the shadow.
    static let margin: CGFloat = 24
    static let size = CGSize(width: RivalCoffinLayout.box.width + 2 * margin, height: RivalCoffinLayout.box.height + 2 * margin)

    struct Pose { var x, y: CGFloat; var turn: Double; var scale: CGFloat }

    /// Where the coffin is, for a screen `w` × `h`; `unit` is the crowd's own.
    static func pose(_ t: Double, w: CGFloat, h: CGFloat, unit: CGFloat) -> Pose? {
        guard t > comes, t < gone else { return nil }
        let come = min(1, (t - comes) / (arrives - comes))
        let walk = 1 - pow(1 - come, 1.8), step = sin((t - comes) * 13)
        let away = -150 * unit
        var pose = Pose(x: away + (w / 2 - away) * CGFloat(walk), y: h * 0.838, turn: -88, scale: 0.72 * unit)
        // On many hands: it rocks as they walk.
        if come < 1 { pose.y -= CGFloat(abs(step) * 7 * (1 - come * 0.5)) * unit }
        pose.turn += step * 4 * (1 - come)
        for (i, toss) in tosses.enumerated() {
            let p = (t - toss.up) / (toss.down - toss.up)
            if p > 0, p < 1 {
                pose.y -= CGFloat(4 * p * (1 - p) * toss.height) * unit
                pose.turn += sin(p * .pi) * (i == 0 ? 7 : -9)
            }
            // Caught: the hands give a little.
            let after = (t - toss.down) / 0.2
            if after > 0, after < 1 { pose.y += CGFloat(sin(after * .pi) * 6) * unit }
        }
        let crouch = (t - throwAt + 0.18) / 0.18
        if crouch > 0, crouch < 1 { pose.y += CGFloat(sin(crouch * .pi / 2) * 12) * unit }
        if t >= throwAt {
            let p = (t - throwAt) / 0.66
            pose.y += 12 * unit + h * CGFloat(0.195 * p * p - 1.35 * p)
            // Upright by the time it is gone: so it falls on the card.
            pose.turn += 74 * (1 - pow(1 - min(1, p), 3))
            pose.scale += 0.33 * unit * CGFloat(min(1, p))
        }
        return pose
    }

    /// The crowd's own heave with every toss, 0…1.7.
    static func heave(_ t: Double) -> Double {
        func push(_ at: Double) -> Double {
            let p = (t - at + 0.12) / 0.34
            return p > 0 && p < 1 ? sin(p * .pi) : 0
        }
        return push(tosses[0].up) * 0.7 + push(tosses[1].up) + push(throwAt) * 1.7
    }

    /// With the coffin on their hands they hop less, or it would hang in the air.
    static func calm(_ t: Double) -> Double {
        let holds = min(1, max(0, (t - 2.2) / 0.3)), freed = min(1, max(0, (t - throwAt - 0.3) / 0.2))
        return 1 - 0.75 * holds * (1 - freed)
    }

    /// The coffin, its lid under it, the rival in his shroud: one picture, laid out
    /// as `RivalCoffin` lays it out.
    nonisolated static func coffin(with rival: UIImage) -> CGImage? {
        guard let box = UIImage(named: "reward-coffin-box"), let rim = UIImage(named: "reward-coffin-rim"),
              let lid = UIImage(named: "reward-coffin-lid"), let shroud = UIImage(named: "reward-coffin-shroud")
        else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        format.preferredRange = .standard
        let dead = drained(rival, format)
        let whole = CGRect(origin: .zero, size: RivalCoffinLayout.box)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: margin, y: margin)
            g.saveGState()
            g.setShadow(offset: CGSize(width: 0, height: 5), blur: 12, color: UIColor(DarkFantasyTheme.bgAbyss).cgColor)
            g.saveGState()
            g.translateBy(x: whole.midX - 9, y: whole.midY + 3)
            g.rotate(by: 0.035)
            lid.draw(in: whole.offsetBy(dx: -whole.midX, dy: -whole.midY))
            g.restoreGState()
            box.draw(in: whole)
            g.restoreGState()
            g.saveGState()
            g.addLines(between: RivalCoffinLayout.inside.map { CGPoint(x: $0.x * whole.width, y: $0.y * whole.height) })
            g.closePath()
            g.clip()
            dead.draw(in: RivalCoffinLayout.portrait)
            shroud.draw(in: RivalCoffinLayout.shroud)
            g.restoreGState()
            rim.draw(in: whole)
        }.cgImage
    }

    /// The portrait turned to face the other way, the colour gone out of it.
    private nonisolated static func drained(_ rival: UIImage, _ format: UIGraphicsImageRendererFormat) -> UIImage {
        let side = RivalCoffinLayout.portrait.size
        let square = CGRect(origin: .zero, size: side)
        let fill = max(side.width / max(rival.size.width, 1), side.height / max(rival.size.height, 1))
        let drawn = CGSize(width: rival.size.width * fill, height: rival.size.height * fill)
        let place = CGRect(x: (side.width - drawn.width) / 2, y: (side.height - drawn.height) / 2, width: drawn.width, height: drawn.height)
        return UIGraphicsImageRenderer(size: side, format: format).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: side.width, y: 0)
            g.scaleBy(x: -1, y: 1)
            rival.draw(in: place)
            g.setBlendMode(.saturation)
            g.setFillColor(UIColor(white: 0.5, alpha: 0.65).cgColor)
            g.fill(square)
            g.setBlendMode(.multiply)
            g.setFillColor(UIColor(white: 0.88, alpha: 1).cgColor)
            g.fill(square)
            // The fills painted the empty corners too: only he stays.
            rival.draw(in: place, blendMode: .destinationIn, alpha: 1)
        }
    }
}

// MARK: - The emblem

struct VictoryEmblem: View {
    let art: VictoryEmblemArt?
    let tally: DuelTally
    /// Seconds since the horn began (negative: not yet).
    let t: Double
    /// Reduce Motion: everything in its last place, it only fades in.
    let still: Bool
    /// The fight is over on screen, the server is still settling it.
    let counting: Bool

    /// The beats, in the sound's own seconds (`victory_horn.caf`).
    static let swords = [0.58, 0.71], hit = 1.0, diceLand = [1.98, 2.15]

    private static let flight = 0.36

    var body: some View {
        let clock = still ? 4 : t
        Canvas { ctx, size in
            guard let art, t > 0 else { return }
            paint(art, ctx, size, clock)
        }
        .opacity(still ? Cine.ramp(t, 0.8, Self.hit) : 1)
        .overlay(alignment: .bottom) {
            if counting {
                Text(tr("Counting the spoils…", "Считаем добычу…"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                    .padding(.top, LayoutConstants.space2XL)
                    .padding(.bottom, LayoutConstants.space2XL)
                    .frame(maxWidth: .infinity)
                    // The crowd stands behind it.
                    .background(LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.9)],
                                               startPoint: .top, endPoint: .center))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Measures

    /// Everything hangs on the banner's pole.
    private struct Frame {
        let w, h: CGFloat
        /// The emblem's own unit: the screen's width, less on a short screen.
        var u: CGFloat { min(w, h * 0.6) }
        var mid: CGFloat { w / 2 }
        var pole: CGFloat { h * 0.372 }
        var heart: CGPoint { CGPoint(x: mid, y: h * 0.415) }
    }

    private var sway: Double { still ? 0 : 1 }

    private static func noise(_ seed: Int) -> Double {
        let q = sin(Double(seed) * 127.1 + 11.7) * 43758.5453
        return q - q.rounded(.down)
    }

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private static func out(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    /// Overshoots, then settles.
    private static func back(_ x: Double) -> Double { 1 + 2.4 * pow(x - 1, 3) + 1.4 * pow(x - 1, 2) }

    private func picture(_ image: CGImage) -> Image { Image(decorative: image, scale: 1) }

    private func aspect(_ image: CGImage) -> CGFloat { CGFloat(image.height) / CGFloat(max(image.width, 1)) }

    // MARK: Back to front

    private func paint(_ art: VictoryEmblemArt, _ base: GraphicsContext, _ size: CGSize, _ t: Double) {
        let f = Frame(w: size.width, h: size.height)
        let d = t - Self.hit
        let screen = CGRect(origin: .zero, size: size)
        base.fill(Path(screen), with: .color(DarkFantasyTheme.bgAbyss.opacity(0.55 * Self.clamp(t / 0.6))))

        var ctx = base
        if !still {
            // The horn shakes the air, the banner shakes the ground.
            let horn = Self.clamp(t / 0.2) * (1 - Self.clamp((t - 0.8) / 0.2)) * 1.8
            let push = horn + (d > 0 ? 15 * exp(-d * 5) : 0)
            ctx.translateBy(x: sin(t * 47) * push, y: cos(t * 39) * push)
        }
        let glow = Self.clamp((d + 0.1) / 0.5)
        let center = CGPoint(x: f.mid, y: f.h * 0.4)
        light(ctx, center, f.u, DarkFantasyTheme.bossCrackEdge, 0.24 * glow)
        light(ctx, center, f.u * 0.55, DarkFantasyTheme.bossCrackFire, 0.16 * glow * (1 + 0.25 * sin(t * 7) * sway))
        embers(ctx, f, t, front: false)
        crows(art, ctx, f, t)
        trophy(art, ctx, f, t)
        swords(art, ctx, f, t)
        rememberer(art, ctx, f, t)
        pennants(art, ctx, f, t)
        banner(art, ctx, f, t)
        skull(art, ctx, f, t)
        numbers(ctx, f, t)
        dice(art, ctx, f, t)

        base.fill(Path(screen), with: .radialGradient(
            Gradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.72 * Self.clamp(t / 0.6))]),
            center: CGPoint(x: f.mid, y: f.h * 0.43), startRadius: f.w * 0.5, endRadius: f.h * 0.72))
        // Over the dark of the edges: their joy has to be seen.
        people(art, ctx, f, t)
        embers(ctx, f, t, front: true)
        if d > 0, d < 0.3, !still {
            base.fill(Path(screen), with: .color(DarkFantasyTheme.bossCrackFire.opacity(0.17 * (1 - d / 0.3))))
        }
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

    private func embers(_ ctx: GraphicsContext, _ f: Frame, _ t: Double, front: Bool) {
        let d = t - Self.hit
        guard d > 0, !still else { return }
        var c = ctx
        c.blendMode = .plusLighter
        for i in 0..<(front ? 40 : 130) {
            let loops = front || i % 3 == 0
            let life = 1.1 + Self.noise(i + 2) * 1.7
            let q = loops ? (d + Self.noise(i) * life).truncatingRemainder(dividingBy: life) / life
                : d / (0.9 + Self.noise(i) * 1.3)
            guard q < 1, !loops || d > Self.noise(i) * 0.8 else { continue }
            let angle = Self.noise(i + 9) * 6.283
            let reach = loops ? 0.20 + Self.noise(i + 4) * 0.30 + 0.10 * q
                : 0.24 + Self.out(q) * (0.32 + Self.noise(i + 5) * 0.42)
            let r = f.u * CGFloat(reach)
            let x = f.mid + CGFloat(cos(angle)) * r * 1.05 + CGFloat(sin(t * 2 + Double(i)) * 6)
            let y = f.h * 0.41 + CGFloat(sin(angle)) * r * 1.15 - f.h * CGFloat(q * (loops ? 0.16 : 0.05))
            let side = CGFloat((front ? 1 : 1.25) * (1.1 + Self.noise(i + 6) * 2.6) * (1 - q * 0.6))
            let color = i % 4 == 0 ? DarkFantasyTheme.bossCrackFire : DarkFantasyTheme.bossEmberRim
            c.fill(Path(CGRect(x: x, y: y, width: side, height: side * CGFloat(1 + Self.noise(i) * 0.9))),
                   with: .color(color.opacity((1 - q) * (loops ? 0.75 : 1))))
        }
    }

    /// The horn puts them up.
    private func crows(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        guard !still, !art.crows.isEmpty else { return }
        for i in 0..<8 {
            let k = (t - 0.15 - Self.noise(i) * 0.4) / 1.5
            guard k > 0, k < 1 else { continue }
            let right = i % 2 == 1
            let from = 0.35 + Self.noise(i + 5) * 0.3
            let low = 0.42 + Self.noise(i + 2) * 0.1, high = 0.02 + Self.noise(i + 7) * 0.25
            let side = f.w * CGFloat(0.15 + Self.noise(i + 1) * 0.14 + k * 0.1)
            var c = ctx
            c.translateBy(x: f.w * CGFloat(from + ((right ? 1.3 : -0.3) - from) * k),
                          y: f.h * CGFloat(low + (high - low) * Self.out(k)))
            c.rotate(by: .radians(right ? -0.25 : 0.25))
            if !right { c.scaleBy(x: -1, y: 1) }
            c.draw(picture(art.crows[(Int(t * 13) + i) % art.crows.count]),
                   in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }

    /// Spears, skulls and rags, fanned out behind.
    private func trophy(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let k = Self.clamp((t - 0.72) / 0.34)
        guard k > 0 else { return }
        let scale = max(0.01, CGFloat(Self.back(k))), w = f.u * 1.3
        var c = ctx
        c.translateBy(x: f.mid, y: f.h * 0.44)
        c.scaleBy(x: scale, y: scale)
        c.rotate(by: .radians(0.004 * sin(t * 0.7) * sway))
        c.opacity = Self.clamp(k * 2)
        c.draw(picture(art.trophy), in: CGRect(x: -w / 2, y: -f.h * 0.49, width: w, height: w * aspect(art.trophy)))
    }

    private func swords(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let length = min(f.h * 0.8, f.u * 1.42)
        let w = length / aspect(art.sword)
        for (i, landing) in Self.swords.enumerated() {
            let k = Self.clamp((t - landing + 0.24) / 0.24)
            guard k > 0 else { continue }
            let after = t - landing
            let ring = after > 0 && !still ? exp(-after * 7) * sin(after * 34) * 0.025 : 0
            var c = ctx
            c.translateBy(x: f.heart.x, y: f.heart.y)
            c.rotate(by: .radians((i == 0 ? 1 : -1) * (0.7 + ring)))
            c.translateBy(x: 0, y: CGFloat(1 - k * k) * f.h * 0.8)
            c.opacity = Self.clamp(k * 2)
            c.draw(picture(art.sword), in: CGRect(x: -w / 2, y: -length * 0.54, width: w, height: length))
            if i == 1, after > 0, after < 0.3, !still {
                light(ctx, f.heart, f.w * 0.7, DarkFantasyTheme.bossCrackFire, 0.7 * (1 - after / 0.3))
            }
        }
    }

    /// He comes up behind the banner's pole and is cut off by it.
    private func rememberer(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let k = Self.clamp((t - 0.55) / 0.42)
        guard k > 0 else { return }
        let w = f.u * 0.72, h = w * aspect(art.rememberer)
        let foot = f.pole + f.h * 0.02
        let y = foot - h + CGFloat(1 - Self.back(k)) * h * 0.7
            + f.h * CGFloat(0.0015 * sin(t * 0.8) * sway + 0.006 * jolt(t))
        var c = ctx
        c.clip(to: Path(CGRect(x: -f.w, y: -f.h, width: f.w * 3, height: f.h + foot)))
        c.opacity = Self.clamp(k * 2.5)
        shade(c, CGPoint(x: f.mid, y: y + h * 0.5), w * 0.62, 0.8)
        c.draw(picture(art.rememberer), in: CGRect(x: f.mid - w / 2, y: y, width: w, height: h))
    }

    /// What the banner's fall leaves in everything that hangs on it.
    private func jolt(_ t: Double) -> Double {
        let d = t - Self.hit
        return d > 0 && !still ? exp(-d * 6) * sin(d * 28) : 0
    }

    // MARK: Cloth

    /// Left, right, middle: centre and width in units, height in screens, delay after the hit.
    private static let hung: [(x: CGFloat, w: CGFloat, h: CGFloat, delay: Double)] = [
        (-0.292, 0.275, 0.455, 0.16), (0.292, 0.275, 0.455, 0.24), (0, 0.345, 0.52, 0.32),
    ]

    private func pennants(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let top = f.pole + f.u * 0.02
        for (i, place) in Self.hung.enumerated() {
            let k = Self.clamp((t - Self.hit - place.delay) / 0.34)
            guard k > 0 else { continue }
            let w = f.u * place.w, h = f.h * place.h * CGFloat(max(0.03, Self.back(k)))
            let x = f.mid + f.u * place.x
            let step = h / CGFloat(max(art.pennants[i].count, 1))
            for (j, strip) in art.pennants[i].enumerated() {
                let v = Double(j) / Double(art.pennants[i].count)
                let drift = CGFloat(sin(t * 1.6 - v * 3 + Double(i) * 1.4) * 0.022 * v * sway) * w
                ctx.draw(picture(strip), in: CGRect(x: x - w / 2 + drift, y: top + step * CGFloat(j), width: w, height: step + 0.7))
            }
            // The banner over it keeps its upper half in the dark.
            let dark = CGRect(x: x - w * 0.47, y: top, width: w * 0.94, height: h * 0.6)
            ctx.fill(Path(dark), with: .linearGradient(
                Gradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.6), DarkFantasyTheme.bgAbyss.opacity(0)]),
                startPoint: CGPoint(x: x, y: dark.minY), endPoint: CGPoint(x: x, y: dark.maxY)))
        }
    }

    private func banner(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let d = t - Self.hit
        let k = Self.clamp((d + 0.22) / 0.22)
        guard k > 0 else { return }
        let w = f.u * 1.07, h = w * aspect(art.banner)
        let fall = k * k
        let scale = CGFloat(1.9 - 0.9 * fall + jolt(t) * 0.03)
        let poleY = h * 0.139
        let clothY = h * VictoryEmblemArt.clothTop - poleY
        let unrolled = d < 0 ? 0.12 : Self.back(Self.clamp(d / 0.26))
        let clothH = h * (1 - VictoryEmblemArt.clothTop) * CGFloat(max(0.03, unrolled))
        var c = ctx
        c.translateBy(x: f.mid, y: f.pole)
        c.rotate(by: .radians(-0.16 * (1 - fall) + jolt(t) * 0.012))
        c.scaleBy(x: scale, y: scale)
        c.opacity = Self.clamp(k * 2.4)
        let step = clothH / CGFloat(max(art.cloth.count, 1))
        for (j, strip) in art.cloth.enumerated() {
            let v = Double(j) / Double(art.cloth.count)
            let drift = CGFloat(sin(t * 1.8 - v * 4) * 0.006 * v * sway) * h
            c.draw(picture(strip), in: CGRect(x: -w / 2 + drift, y: clothY + step * CGFloat(j), width: w, height: step + 0.7))
        }
        c.draw(picture(art.pole), in: CGRect(x: -w / 2, y: -poleY, width: w, height: h * VictoryEmblemArt.clothTop + 0.6))

        // A light runs over the word now and then.
        let run = (d - 0.7).truncatingRemainder(dividingBy: 4.2) / 0.7
        guard !still, d > 0.7, run < 1 else { return }
        let x = -w * 0.7 + w * 1.4 * CGFloat(run)
        let all = CGRect(x: -w / 2, y: -poleY, width: w, height: h)
        var shine = c
        shine.blendMode = .plusLighter
        shine.drawLayer { layer in
            let warm = DarkFantasyTheme.bossCrackCore
            layer.fill(Path(all), with: .linearGradient(
                Gradient(colors: [warm.opacity(0), warm.opacity(0.36), warm.opacity(0)]),
                startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + w * 0.16, y: w * 0.08)))
            layer.blendMode = .destinationIn
            layer.draw(picture(art.banner), in: all)
        }
    }

    /// The townsfolk: up over the edge with the horn, and on their feet from the
    /// banner's fall until the screen goes.
    private func people(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let came = Self.clamp(t / 0.5)
        let dark = CGRect(x: -20, y: f.h * 0.76, width: f.w + 40, height: f.h * 0.24 + 20)
        ctx.fill(Path(dark), with: .linearGradient(
            Gradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0), DarkFantasyTheme.bgAbyss.opacity(0.85 * came)]),
            startPoint: CGPoint(x: 0, y: dark.minY), endPoint: CGPoint(x: 0, y: f.h * 0.9)))
        guard art.people.count == VictoryCrowd.seats.count else { return }
        // By the height: on a short phone their fists must stay under the numbers.
        let unit = max(f.w / 480, f.h / 852)
        let carries = art.coffin != nil && !still
        let calm = carries ? VictoryToss.calm(t) : 1, heave = carries ? VictoryToss.heave(t) : 0
        var isCarried = false
        for (seat, face) in zip(VictoryCrowd.seats, art.people) {
            let row = VictoryCrowd.rows[seat.row]
            // Over the back rows, behind the front one and its fists.
            if carries, seat.row == 2, !isCarried {
                isCarried = true
                coffin(art, ctx, f, t, unit)
            }
            let up = Self.clamp((t - seat.delay - 0.06 * Double(seat.row)) / 0.4)
            guard up > 0 else { continue }
            let w = DuelStands.cell.width * row.size * unit, h = DuelStands.cell.height * row.size * unit
            // Restless under the horn, wild once the banner is down.
            let wild = (0.3 + 0.7 * Self.clamp((t - Self.hit - seat.delay) / 0.25)) * sway
            let beat = t * seat.tempo * 7.4 + seat.phase
            let hop = CGFloat(abs(sin(beat)) * 15 * wild * calm + 15 * heave) * row.size * unit
            var c = ctx
            c.translateBy(x: f.w * seat.x, y: f.h - row.lift * unit + CGFloat(1 - Self.back(up)) * h * 1.3 - hop)
            c.rotate(by: .radians(sin(beat * 0.5) * 0.075 * wild * calm))
            if seat.flipped { c.scaleBy(x: -1, y: 1) }
            c.draw(picture(face), in: CGRect(x: -w / 2, y: -h, width: w, height: h))
        }
    }

    private func coffin(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double, _ unit: CGFloat) {
        guard let image = art.coffin, let pose = VictoryToss.pose(t, w: f.w, h: f.h, unit: unit) else { return }
        let size = VictoryToss.size
        var c = ctx
        c.translateBy(x: pose.x, y: pose.y)
        c.rotate(by: .degrees(pose.turn))
        c.scaleBy(x: pose.scale, y: pose.scale)
        c.draw(picture(image), in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
    }

    // MARK: The fight's numbers

    /// The rounds: middle of the digits in screens, their size in units, delay after the hit.
    private static let roundsY: CGFloat = 0.695, roundsSize: CGFloat = 0.135, roundsAt = 0.72

    /// A skull on two blades between the banner's point and the rounds, where the
    /// outer pennants have their dice (Art, 2026-12-27: "the place over the rounds
    /// is empty"). Stamped in together with the number.
    private func skull(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let k = Self.clamp((t - Self.hit - Self.roundsAt) / 0.2)
        guard k > 0 else { return }
        // On a short phone the gap is lower than the skull: it stands on the number
        // and covers the banner's point, never the word.
        let point = f.pole + f.u * 1.07 * aspect(art.banner) * 0.861
        let digits = f.h * Self.roundsY - f.u * Self.roundsSize * 0.42
        let gap = f.u * 0.012
        let h = min(f.u * 0.215, max(f.u * 0.155, digits - point - gap * 2))
        let w = h / aspect(art.skull)
        let at = CGPoint(x: f.mid, y: digits - gap - h / 2)
        let after = t - Self.hit - Self.roundsAt - 0.2
        let ring = after > 0 ? exp(-after * 9) * sin(after * 24) * 0.08 * sway : 0
        let scale = CGFloat(1.8 - 0.8 * Self.out(k) + ring)
        shade(ctx, CGPoint(x: at.x, y: at.y + h * 0.1), h * 0.85, 0.7 * k)
        var c = ctx
        c.opacity = k
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .radians(sin(t * 0.9) * 0.015 * sway))
        c.scaleBy(x: scale, y: scale)
        c.draw(picture(art.skull), in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    private func numbers(_ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        let u = f.u, d = t - Self.hit
        let side = f.h * 0.713
        let rows: [(value: Int, label: String, color: Color, x: CGFloat, y: CGFloat, size: CGFloat, room: CGFloat, at: Double)] = [
            (tally.rounds, tr(tally.rounds == 1 ? "ROUND" : "ROUNDS", ruPlural(tally.rounds, "РАУНД", "РАУНДА", "РАУНДОВ")), DarkFantasyTheme.textPrimary, 0, f.h * Self.roundsY, Self.roundsSize, 0.27, Self.roundsAt),
            (tally.dealt, tr("DEALT", "НАНЕСЕНО"), DarkFantasyTheme.goldBright, -0.292, side, 0.105, 0.215, 0.94),
            (tally.taken, tr("TAKEN", "ПОЛУЧЕНО"), DarkFantasyTheme.diceSheetHitText, 0.292, side, 0.105, 0.215, 1.06),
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

    /// The two dice the player threw all fight: attack over what he dealt, guard
    /// over what he took.
    private func dice(_ art: VictoryEmblemArt, _ ctx: GraphicsContext, _ f: Frame, _ t: Double) {
        guard art.dice.count == 2 else { return }
        let side = f.u * 0.158
        for i in 0..<2 {
            let dir: Double = i == 0 ? -1 : 1
            let q = t - Self.diceLand[i] + Self.flight
            guard q > 0 else { continue }
            let rest = CGPoint(x: f.mid + CGFloat(dir) * f.u * 0.292, y: f.h * 0.598)
            var at = rest
            var turn = SIMD3<Double>(-0.42, 0.36 * dir, -0.05 * dir)
            var scale = 1.0
            if q < Self.flight {
                let p = q / Self.flight, k = 1 - p
                at.x += CGFloat(dir * k) * f.w * 0.5
                at.y = f.h * 1.05 + (rest.y - f.h * 1.05) * CGFloat(p) - f.h * CGFloat(0.45 * p * k)
                turn += SIMD3(-k * 8, -k * dir * 7, k * dir * 3)
                scale += k * 0.8
            } else {
                let p = q - Self.flight
                scale += exp(-p * 9) * sin(p * 24) * 0.1 * sway
                turn.z += exp(-p * 6) * sin(p * 17) * 0.1 * sway
                turn.y += sin(t * 0.9 + Double(i)) * 0.05 * sway
                turn.x += sin(t * 0.7 + Double(i)) * 0.03 * sway
            }
            shade(ctx, CGPoint(x: at.x, y: at.y + side * 0.18), side * 1.05, 0.8)
            die(ctx, at, side * CGFloat(scale), turn, faces: art.dice[i], front: i == 0 ? 0 : 1)
        }
    }

    private func die(_ ctx: GraphicsContext, _ at: CGPoint, _ side: CGFloat, _ turn: SIMD3<Double>,
                     faces: [CGImage], front: Int) {
        EmblemDie.draw(ctx, at: at, side: side, turn: turn, faces: faces, front: front)
    }
}

// MARK: - A die of the fight

/// The player's die as the emblems of a won and of a lost fight show it (`VictoryEmblem`,
/// `DefeatEmblem`): a real cube seen straight on, up to three faces, each a sheared picture.
enum EmblemDie {
    /// Outward normal, the face's own right and down, and the zone on it: head,
    /// chest and legs twice each, as on the table.
    private static let sides: [(n: SIMD3<Double>, u: SIMD3<Double>, v: SIMD3<Double>, zone: Int)] = [
        (SIMD3(0, 0, 1), SIMD3(1, 0, 0), SIMD3(0, 1, 0), 2),
        (SIMD3(0, 0, -1), SIMD3(-1, 0, 0), SIMD3(0, 1, 0), 1),
        (SIMD3(1, 0, 0), SIMD3(0, 0, -1), SIMD3(0, 1, 0), 0),
        (SIMD3(-1, 0, 0), SIMD3(0, 0, 1), SIMD3(0, 1, 0), 2),
        (SIMD3(0, -1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, 1), 1),
        (SIMD3(0, 1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, -1), 0),
    ]

    private static func turned(_ p: SIMD3<Double>, _ r: SIMD3<Double>) -> SIMD3<Double> {
        let y = p.y * cos(r.x) - p.z * sin(r.x)
        var z = p.y * sin(r.x) + p.z * cos(r.x)
        let x = p.x * cos(r.y) + z * sin(r.y)
        z = -p.x * sin(r.y) + z * cos(r.y)
        return SIMD3(x * cos(r.z) - y * sin(r.z), x * sin(r.z) + y * cos(r.z), z)
    }

    /// `faces`: head, chest, legs; `front` is the one that looks at the viewer.
    static func draw(_ ctx: GraphicsContext, at: CGPoint, side: CGFloat, turn: SIMD3<Double>,
                     faces: [CGImage], front: Int) {
        let half = side / 2
        let square = CGRect(x: -half, y: -half, width: side, height: side)
        let edge = Path(square.insetBy(dx: -0.6, dy: -0.6))
        for (index, face) in sides.enumerated() {
            let n = turned(face.n, turn)
            guard n.z > 0.02 else { continue }
            let u = turned(face.u, turn), v = turned(face.v, turn)
            var c = ctx
            c.concatenate(CGAffineTransform(a: u.x, b: u.y, c: v.x, d: v.y,
                                            tx: at.x + n.x * half, ty: at.y + n.y * half))
            c.fill(edge, with: .color(DarkFantasyTheme.bgAbyss))
            c.draw(Image(decorative: faces[index == 0 ? front : face.zone], scale: 1), in: square)
            // Lit from the upper left, like all the art.
            let lit = min(1, max(0, 0.42 + 0.52 * n.z - 0.40 * n.y - 0.22 * n.x))
            c.fill(Path(square), with: .color(DarkFantasyTheme.bgAbyss.opacity(0.62 * (1 - lit))))
        }
    }
}
