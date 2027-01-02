//
//  RuneSpiritFX.swift
//  Hexbound
//
//  What a rune does in a fight, seen (Art, 2026-12-30: "there has to be an effect when a rune
//  strikes or a rune protects; look at what they do and make the assets"). Every rune has a
//  spirit of its own, painted (`rune-fx-<slug>`, docs/08_prompts/RUNE_FX_PROMPTS.md):
//  Headsman's axe, Venom's viper, Wall's wall.
//
//    • a striking one swells out of the die, flies in its place and bites; a shield throws
//      it off, a miss lets it past;
//    • a protecting one steps out in front of the shield just before the blow, takes it, and
//      if it has an answer (a counter, shards, ice) stays until that is given;
//    • one that fires on landing rises over its owner.
//
//  Motion, light and shards are code, driven by the clock: a spirit knows when the blow lands
//  and is drawn where it should be now. The colour is the rune's power's (`DiceRunePower`),
//  and so is the burst the blow opens in (`DiceStrikeElement`).
//

import SwiftUI
import UIKit

// MARK: - The spirits

struct RuneSpirit: Equatable {
    enum Form {
        /// Strikes: thrown end over end (axe, cleavers, scythe, hammer), point first
        /// (blade, bolt, meteor), a maw that comes at you and snaps.
        case hurled, darting, mauling
        /// Protects: stands up in front of the shield, shuts over the portrait, throbs,
        /// spins, turns over.
        case rising, closing, beating, whirling, turning
        /// Mana's moon: it only looks.
        case looking
    }

    let slug: String
    let power: DiceRunePower
    var form: Form
    /// The picture's longer side, in portrait widths.
    let span: CGFloat
    /// What is heard when it comes.
    let sound: SFX

    var picture: String { "rune-fx-\(slug)" }
    var light: Color { Color(uiColor: power.color) }
    /// What its blow opens in.
    var element: DiceStrikeElement { DiceStrikeElement(power: power) }
    var strikes: Bool { Self.striking[slug] != nil }
    var protects: Bool { Self.protecting[slug] != nil }
    /// Fires as its face lands, before anybody strikes.
    var wakes: Bool { Self.waking[slug] != nil }
    /// Only makes a blow miss: when the blow has found its man, it did nothing.
    var onlyHides: Bool { slug == "smoke" || slug == "vanish" }
    /// Its answer is the thing itself, point first.
    var answersItself: Bool { slug == "riposte" }
    /// Two cleavers, the second a beat behind the first.
    var isTwin: Bool { slug == "frenzy" }
    static let twinLag: Double = 0.14

    /// nil for what is no rune: a set's name, a weapon's trait.
    init?(_ slug: String?) {
        guard let slug, let look = Self.striking[slug] ?? Self.protecting[slug] ?? Self.waking[slug],
              let sign = DiceRuneSign(asset: "rune-any-\(slug)") else { return nil }
        self.slug = slug
        power = sign.power
        form = look.form
        span = look.span
        sound = look.sound
    }

    static func == (a: RuneSpirit, b: RuneSpirit) -> Bool { a.slug == b.slug && a.form == b.form }

    /// Everything a spirit can be heard with, for warming up.
    static let sounds: [SFX] = Array(Set([striking, protecting, waking].flatMap { $0.values.map { $0.sound } }))

    private typealias Look = (form: Form, span: CGFloat, sound: SFX)

    private static let striking: [String: Look] = [
        "wrath": (.mauling, 1.45, .torchIgnite),
        "blade": (.darting, 1.6, .armorClink),
        "frenzy": (.hurled, 1.45, .swingWhoosh),
        "headsman": (.hurled, 1.65, .chainRattle),
        "beast": (.mauling, 1.5, .creatureGrowl),
        "dagger": (.darting, 1.69, .armorClink),
        "bloodletting": (.mauling, 1.4, .vegSplat),
        "shadowstrike": (.darting, 1.6, .clothRustle),
        "venom": (.mauling, 1.45, .acidHiss),
        "reaper": (.hurled, 1.65, .boneCrunch),
        "spark": (.darting, 1.69, .magicSpark),
        "flame": (.darting, 1.45, .torchIgnite),
        "meteor": (.darting, 1.69, .torchIgnite),
        "ram": (.mauling, 1.5, .anvilStrike),
        "challenge": (.mauling, 1.45, .creatureGrowl),
        "earthshatter": (.hurled, 1.6, .rockCrumble),
    ]
    private static let protecting: [String: Look] = [
        "mail": (.closing, 1.45, .chainRattle),
        "endurance": (.beating, 1.35, .bodyThud),
        "bulwark": (.rising, 1.5, .armorClink),
        "oath": (.rising, 1.6, .armorClink),
        "evasion": (.whirling, 1.5, .clothRustle),
        "smoke": (.closing, 1.5, .clothRustle),
        "riposte": (.rising, 1.65, .armorClink),
        "vanish": (.closing, 1.55, .clothRustle),
        "barrier": (.closing, 1.4, .magicShimmer),
        "mirror": (.closing, 1.4, .magicShimmer),
        "frost": (.rising, 1.5, .frostCrackle),
        "stone": (.rising, 1.4, .rockCrumble),
        "thorns": (.closing, 1.6, .woodSplinter),
        "fortify": (.beating, 1.4, .anvilStrike),
        "wall": (.rising, 1.45, .rockCrumble),
        "unbreakable": (.rising, 1.45, .armorClink),
        "bastion": (.rising, 1.6, .rockCrumble),
    ]
    private static let waking: [String: Look] = [
        "mana": (.looking, 1.35, .magicShimmer),
        "flow": (.whirling, 1.5, .magicShimmer),
        "time": (.turning, 1.45, .magicShimmer),
    ]
}

/// The runes seen in one blow: the striker's, and the one on the guard that met it.
struct RunesInBlow {
    var strike: RuneSpirit?
    var guarding: RuneSpirit?
    /// The guard's rune has something to give after the blow: it waits for it.
    var answers = false

    /// The strike names the runes that shaped it; those that speak only once it has landed
    /// (Venom, Thorns, Frost…) stand in the events after it.
    init(at index: Int, in events: [DiceEvent]) {
        guard events.indices.contains(index), events[index].t == "strike" else { return }
        let blow = events[index]
        let named = (blow.runes ?? []).compactMap { RuneSpirit($0) }
        strike = named.first { $0.strikes }
        guarding = named.first { $0.protects }
        // Smoke is named even when the blow found its man through it.
        if guarding?.onlyHides == true, blow.out != "miss", blow.out != "blocked" { guarding = nil }
        for next in events.dropFirst(index + 1) {
            if next.t == "strike" || next.t == "act" { break }
            guard next.t == "rune", let spirit = RuneSpirit(next.rune) else { continue }
            if next.die == "a", next.side == blow.from, spirit.strikes {
                strike = strike ?? spirit
            } else if next.die == "d", next.side != blow.from, spirit.protects {
                guarding = guarding ?? spirit
                if guarding == spirit { answers = true }
            }
        }
    }
}

/// One rune's moment in the fight.
struct RuneMoment: Equatable, Identifiable {
    enum Role: Equatable {
        /// From the die into the portrait; window points.
        case strikes(from: CGPoint, to: CGPoint)
        case guards
        case wakes
    }

    let id = UUID()
    let spirit: RuneSpirit
    /// On the plate at the portrait's foot; nil = it has been said.
    let name: String?
    /// Over whose portrait.
    let side: DuelSide
    let role: Role
    /// The server's word for the blow: hit, crit, pierce, blocked, miss.
    var outcome = "hit"
    /// The blow lands (a waking rune: it rises).
    var at: Date
    /// Until the table says so, `at` is only expected: the spirit waits at the mark.
    var hasLanded = true
    /// A protecting rune goes; nil = when its form says so.
    var leaves: Date?

    /// Seconds from the blow; before it, less than nothing. A frame's date is a little older
    /// than the word that the blow has landed: it must not put the spirit back in the air.
    func time(_ now: Date) -> Double {
        let t = now.timeIntervalSince(at)
        return hasLanded ? max(0, t) : min(t, -0.0001)
    }

    var isStrike: Bool {
        if case .strikes = role { return true }
        return false
    }
    /// Drawn over the whole screen (`RuneFlightLayer`); landed, it belongs to the portrait,
    /// under the number (`RuneMomentView`). One that missed flies on.
    var isInAir: Bool { isStrike && (!hasLanded || outcome == "miss") }
}

/// The spirits of the runes in this fight, made ready before the first blow: a first draw must not
/// cost it a frame. The rim of light and the ink edge are painted in here, once. Drawn live they were
/// two blurs a spirit a frame, over a canvas as large as half the screen.
@MainActor
enum RuneSpiritArt {
    /// A spirit with its edges on.
    struct Edged {
        let image: Image
        /// The picture with the room for its edges, in shares of the spirit's longer side.
        let size: CGSize
    }

    /// The light round a spirit, then the ink round both: how far each reaches, points.
    nonisolated static let rim: CGFloat = 2.5, ink: CGFloat = 5.5
    private nonisolated static let room: CGFloat = 18

    private static var ready: [String: Edged] = [:]
    /// Whose spirits these are. A rematch opens before the old fight has left the screen.
    private static var owner: ObjectIdentifier?

    /// `width`: the portrait's.
    static func prewarm(_ spirits: [RuneSpirit], width: CGFloat, scale: CGFloat, for fight: DiceBattleViewModel) {
        let its = ObjectIdentifier(fight)
        (owner, ready) = (its, [:])
        for (slug, spirit) in Dictionary(spirits.map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first }) {
            let name = spirit.picture, light = spirit.power.color, side = width * spirit.span
            Task.detached(priority: .userInitiated) {
                guard let art = UIImage(named: name), let edged = edge(art, light: light, side: side, scale: scale) else { return }
                await keep(edged.image, size: edged.size, as: slug, for: its)
            }
        }
    }

    private static func keep(_ image: UIImage, size: CGSize, as slug: String, for fight: ObjectIdentifier) {
        if owner == fight { ready[slug] = Edged(image: Image(uiImage: image), size: size) }
    }

    static func release(by fight: DiceBattleViewModel) {
        guard owner == ObjectIdentifier(fight) else { return }
        (owner, ready) = (nil, [:])
    }

    static func edged(_ spirit: RuneSpirit) -> Edged? { ready[spirit.slug] }

    /// As fine as the painting is, and no finer than the largest of its poses can show.
    private nonisolated static func edge(_ art: UIImage, light: UIColor, side: CGFloat, scale: CGFloat) -> (image: UIImage, size: CGSize)? {
        guard let painting = art.cgImage, side > 1 else { return nil }
        let longest = CGFloat(max(painting.width, painting.height))
        let fine = min(longest / side, scale * RunePose.largest)
        let shrunk = side * fine / longest
        let w = CGFloat(painting.width) * shrunk, h = CGFloat(painting.height) * shrunk, margin = room * fine
        let whole = CGSize(width: (w + 2 * margin).rounded(.up), height: (h + 2 * margin).rounded(.up))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: whole, format: format).image { ctx in
            let g = ctx.cgContext
            g.interpolationQuality = .high
            // CoreGraphics counts a blur from end to end, SwiftUI from the middle.
            g.setShadow(offset: .zero, blur: 2 * ink * fine, color: UIColor(DarkFantasyTheme.bgAbyss).withAlphaComponent(0.95).cgColor)
            g.beginTransparencyLayer(auxiliaryInfo: nil)
            g.setShadow(offset: .zero, blur: 2 * rim * fine, color: light.withAlphaComponent(0.9).cgColor)
            art.draw(in: CGRect(x: (whole.width - w) / 2, y: (whole.height - h) / 2, width: w, height: h))
            g.endTransparencyLayer()
        }
        return (image.preparingForDisplay() ?? image, CGSize(width: whole.width / (side * fine), height: whole.height / (side * fine)))
    }
}

/// Shards a protecting rune throws back at the one who struck; window points.
struct RuneSwarm: Equatable, Identifiable {
    let id = UUID()
    let element: DiceStrikeElement
    let light: Color
    let from: CGPoint
    let to: CGPoint
    let started = Date()
}

// MARK: - Where a spirit is

private enum RuneBeat {
    /// 0 before `from`, 1 after `to`, straight in between.
    static func ramp(_ t: Double, _ from: Double, _ to: Double) -> Double {
        min(1, max(0, (t - from) / (to - from)))
    }
    /// Fast first, then slowing down.
    static func out(_ u: Double) -> Double { 1 - pow(1 - u, 3) }
    /// A little past the mark, then back to it.
    static func back(_ u: Double) -> Double {
        let v = u - 1
        return 1 + 2.7 * v * v * v + 1.7 * v * v
    }
    /// One swell and back to nothing.
    static func swell(_ t: Double, from: Double, for length: Double) -> Double {
        let u = (t - from) / length
        return u < 0 || u > 1 ? 0 : sin(Double.pi * u)
    }
    /// Dies away: the higher the rate, the sooner.
    static func fade(_ t: Double, _ rate: Double) -> Double { exp(-rate * t) }
    /// A shiver that dies away.
    static func shiver(_ t: Double, _ speed: Double, _ rate: Double) -> Double { exp(-rate * t) * sin(speed * t) }
}

private extension CGPoint {
    /// Which way `end` lies: clockwise from straight up, radians.
    func heading(to end: CGPoint) -> Double { atan2(Double(end.x - x), Double(y - end.y)) }

    /// This far along the way to `end`.
    func towards(_ end: CGPoint, _ share: Double) -> CGPoint {
        let k = CGFloat(share)
        return CGPoint(x: x + (end.x - x) * k, y: y + (end.y - y) * k)
    }

    func moved(_ dx: Double, _ dy: Double) -> CGPoint { CGPoint(x: x + CGFloat(dx), y: y + CGFloat(dy)) }
}

/// Where a spirit stands at one moment and how it looks.
struct RunePose {
    var at: CGPoint
    var wide: Double = 1
    var high: Double = 1
    /// Radians, clockwise.
    var turn: Double = 0
    var alpha: Double = 1
    var light: Double = 1

    /// The strike die's whole way: its lift, then its flight.
    static let way: Double = MotionConstants.strikeWindup + MotionConstants.strikeFlight
    /// How a hurled thing leans where it sticks.
    private static let lean: Double = 0.24
    /// The most a spirit is drawn over its own size: a maw wide open.
    static let largest: CGFloat = 1.34

    private mutating func scale(_ k: Double) {
        wide *= k
        high *= k
    }

    /// `t` seconds after the throw: it swells out of the die, then keeps the die's pace,
    /// faster and faster.
    static func flying(_ form: RuneSpirit.Form, _ t: Double, from: CGPoint, to: CGPoint) -> RunePose {
        let lift = MotionConstants.strikeWindup
        let whole = RuneBeat.ramp(t, 0, way)
        let air = RuneBeat.ramp(t, lift, way)
        let k = air * air
        let head = from.heading(to: to)
        var pose = RunePose(at: from.towards(to, k))
        var size: Double = 0.12 + 0.6 * RuneBeat.out(RuneBeat.ramp(t, 0, lift)) + 0.28 * k
        switch form {
        case .hurled:
            pose.turn = head + lean - 2 * Double.pi * (1 - whole)
        case .darting:
            let stretch = sin(Double.pi * k)
            pose.turn = head
            pose.wide = 1 - 0.1 * stretch
            pose.high = 1 + 0.16 * stretch
        default:
            size *= 0.9
            pose.turn = 0.16 * sin(whole * 20) * (1 - whole)
        }
        pose.scale(size)
        pose.alpha = RuneBeat.ramp(t, 0, 0.08)
        pose.light = 0.55 + 0.45 * k
        return pose
    }

    /// `t` seconds after the blow. It sticks and shivers, or snaps; rings off a shield; goes past.
    static func landed(_ form: RuneSpirit.Form, _ outcome: String, _ t: Double,
                       from: CGPoint, to: CGPoint, centre: CGPoint, width: Double) -> RunePose {
        let head = from.heading(to: to)
        let alongX = sin(head), alongY = -cos(head)
        let isMaw = form == .mauling
        var pose = RunePose(at: to)
        if form == .hurled { pose.turn = head + lean }
        if form == .darting { pose.turn = head }
        if outcome == "blocked" {
            let u = RuneBeat.ramp(t, 0, 0.5)
            let off = RuneBeat.out(u)
            let dx: Double = 0.42 * u - 0.75 * alongX * off
            let dy: Double = 0.5 * u * u - 0.8 * alongY * off
            pose.at = to.moved(width * dx, width * dy)
            let wobble: Double = 0.3 * sin(u * 9) * (1 - u)
            pose.turn += isMaw ? wobble : u * 4.2
            let jar = 0.2 * RuneBeat.swell(t, from: 0, for: 0.1)
            pose.wide = 1 + jar
            pose.high = 1 - jar
            pose.scale((isMaw ? 0.9 : 1) - 0.22 * u)
            pose.alpha = 1 - RuneBeat.ramp(t, 0.24, 0.48)
            pose.light = 1 - u
            return pose
        }
        if outcome == "miss" {
            let u = RuneBeat.ramp(t, 0, 0.32)
            pose.at = to.moved(alongX * width * 1.2 * u, alongY * width * 1.2 * u)
            pose.alpha = 1 - u
            pose.light = 1 - u
            return pose
        }
        if isMaw {
            let k = RuneBeat.out(RuneBeat.ramp(t, 0, 0.07))
            pose.at = to.towards(centre, k)
            let snap = RuneBeat.swell(t, from: 0.07, for: 0.12)
            pose.wide = 1 + 0.06 * snap
            pose.high = 1 - 0.1 * snap
            let opening: Double = 0.9 + 0.44 * k
            let shutting: Double = 1.34 - 0.4 * RuneBeat.out(RuneBeat.ramp(t, 0.07, 0.15)) + 0.08 * RuneBeat.ramp(t, 0.15, 0.24)
            pose.scale(t < 0.07 ? opening : shutting)
            pose.turn = 0.1 * RuneBeat.shiver(t, 52, 11)
        } else {
            let sink = width * 0.07 * RuneBeat.out(RuneBeat.ramp(t, 0, 0.05))
            pose.at = to.moved(alongX * sink, alongY * sink)
            pose.turn += 0.15 * RuneBeat.shiver(t, 42, 9)
        }
        let go = RuneBeat.ramp(t, MotionConstants.runeHold, MotionConstants.runeHold + MotionConstants.runeLeave)
        pose.scale(1 + 0.12 * go)
        pose.alpha = 1 - go
        pose.light = (1 + 0.8 * RuneBeat.fade(t, 8)) * (1 - go)
        return pose
    }

    /// Over its owner's portrait, `t` seconds from the blow (before it `t` is negative).
    /// `away` points off the table: 1, down, for you, -1 for them. `leaves` counts from the blow too.
    static func guarding(_ form: RuneSpirit.Form, _ outcome: String, _ t: Double, leaves: Double?,
                         centre: CGPoint, away: Double, width: Double) -> RunePose {
        let rise = MotionConstants.runeRise
        let u = RuneBeat.ramp(t, -rise, -0.03)
        var pose = RunePose(at: centre)
        var size: Double = 1
        var drop: Double = -0.12      // off the table, in portrait widths
        pose.alpha = RuneBeat.ramp(t, -rise, 0.07 - rise)
        pose.light = 0.6 + 0.4 * RuneBeat.ramp(t, -rise, 0)
        switch form {
        case .closing:
            size = 1.45 - 0.45 * u * u
            pose.turn = 0.26 * (1 - u)
        case .beating:
            // Two throbs, a rest, and again while it stays.
            let beat = t < 0 ? t : t.truncatingRemainder(dividingBy: 0.75)
            let throb = 0.17 * RuneBeat.swell(beat, from: 0.05, for: 0.17) + 0.13 * RuneBeat.swell(beat, from: 0.3, for: 0.17)
            size = 0.35 + 0.65 * RuneBeat.back(u) + throb
        case .whirling:
            size = 0.4 + 0.6 * RuneBeat.back(u)
            pose.turn = t * 5.2
        default:
            drop += 0.8 * (1 - RuneBeat.back(u))
            pose.high = 0.86 + 0.14 * u
        }
        if t > 0 {
            drop += 0.11 * RuneBeat.fade(t, 10) * cos(34 * t)
            let jar = 0.08 * RuneBeat.fade(t, 12)
            pose.wide = 1 + jar
            pose.high *= 1 - jar
            pose.light += 1.1 * RuneBeat.fade(t, 7)
        }
        let isMiss = outcome == "miss", isBlock = outcome == "blocked"
        let start = leaves ?? (isBlock ? 0.52 : isMiss ? 0.04 : MotionConstants.runeHold)
        let go = RuneBeat.ramp(t, start, start + (isMiss ? 0.46 : MotionConstants.runeLeave))
        if isMiss {
            size *= 1 + 0.45 * go
        } else if isBlock {
            size *= 1 + 0.1 * go
        } else {
            // The blow came through: it gives way.
            drop += 0.3 * go * go
            pose.turn += 0.2 * go
        }
        pose.at = centre.moved(0, away * width * drop)
        pose.scale(size)
        pose.alpha *= 1 - go
        pose.light *= 1 - go
        return pose
    }

    /// `t` seconds after its face landed: nobody is struck, it rises over its owner and goes.
    static func waking(_ form: RuneSpirit.Form, _ t: Double, centre: CGPoint) -> RunePose {
        let go = RuneBeat.ramp(t, MotionConstants.runeWake - MotionConstants.runeLeave, MotionConstants.runeWake)
        var pose = RunePose(at: centre)
        let risen: Double = 0.35 + 0.65 * RuneBeat.back(RuneBeat.ramp(t, 0, 0.2))
        pose.scale(risen * (1 + 0.12 * go))
        switch form {
        case .whirling: pose.turn = t * 5.2
        case .turning: pose.turn = Double.pi * RuneBeat.out(RuneBeat.ramp(t, 0.12, 0.46))
        default: pose.turn = -0.5 * (1 - RuneBeat.back(RuneBeat.ramp(t, 0, 0.3)))
        }
        pose.alpha = RuneBeat.ramp(t, 0, 0.07) * (1 - go)
        pose.light = (1 + 0.9 * RuneBeat.fade(t, 6)) * (1 - go)
        return pose
    }
}

// MARK: - Drawing

@MainActor
private extension GraphicsContext {
    /// A soft round light, added to what is under it.
    func shine(_ color: Color, at p: CGPoint, radius: Double, strength: Double) {
        guard strength > 0.004, radius > 0.5 else { return }
        let r = CGFloat(radius), lit = min(1, strength)
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: color.opacity(lit), location: 0),
            Gradient.Stop(color: color.opacity(lit * 0.42), location: 0.55),
            Gradient.Stop(color: color.opacity(0), location: 1),
        ]
        var glow = self
        glow.blendMode = .plusLighter
        glow.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                  with: .radialGradient(Gradient(stops: stops), center: p, startRadius: 0, endRadius: r))
    }

    /// A spirit: its light behind it, a rim of the same light, and an ink edge, so that red
    /// stands off red.
    func paint(_ spirit: RuneSpirit, _ pose: RunePose, width: Double, isMirrored: Bool = false) {
        guard pose.alpha > 0.004 else { return }
        let side = width * Double(spirit.span)
        // A thin red blade in a red lamp is lost.
        let lamp = spirit.power == .blood ? 0.42 : 0.6
        let reach: Double = side * 0.66 * (0.8 + 0.25 * pose.light) * max(pose.wide, pose.high)
        shine(spirit.light, at: pose.at, radius: reach, strength: lamp * pose.light * pose.alpha)
        var brush = self
        brush.opacity = pose.alpha
        brush.translateBy(x: pose.at.x, y: pose.at.y)
        brush.rotate(by: .radians(pose.turn))
        brush.scaleBy(x: CGFloat(isMirrored ? -pose.wide : pose.wide), y: CGFloat(pose.high))
        if let edged = RuneSpiritArt.edged(spirit) {
            let w = Double(edged.size.width) * side, h = Double(edged.size.height) * side
            brush.draw(edged.image, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
            return
        }
        // Not made ready yet: its edges are drawn on the spot.
        let picture = resolve(Image(decorative: spirit.picture))
        let longest = Double(max(picture.size.width, picture.size.height, 1))
        let w = Double(picture.size.width) / longest * side
        let h = Double(picture.size.height) / longest * side
        brush.addFilter(.shadow(color: spirit.light.opacity(0.9), radius: RuneSpiritArt.rim))
        brush.addFilter(.shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.95), radius: RuneSpiritArt.ink))
        brush.draw(picture, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    /// A striking spirit (and Frenzy's second cleaver) `t` seconds from the blow, before it and after.
    func paint(_ moment: RuneMoment, _ t: Double, from: CGPoint, to: CGPoint, centre: CGPoint, width: Double) {
        let spirit = moment.spirit
        func pose(_ t: Double, _ start: CGPoint) -> RunePose {
            if t < 0 { return RunePose.flying(spirit.form, t + RunePose.way, from: start, to: to) }
            return RunePose.landed(spirit.form, moment.outcome, t, from: start, to: to, centre: centre, width: width)
        }
        if spirit.isTwin {
            let other = from.moved(width * 0.62, -width * 0.09)
            var second = pose(t - RuneSpirit.twinLag, other)
            second.turn = 2 * other.heading(to: to) - second.turn
            second.at = second.at.moved(width * 0.14, 0)
            paint(spirit, second, width: width * 0.9, isMirrored: true)
        }
        paint(spirit, pose(t, from), width: width)
    }

    /// Embers along the way, thinning out behind it; `t` seconds from the throw.
    func trail(_ color: Color, _ t: Double, from: CGPoint, to: CGPoint) {
        let lift = MotionConstants.strikeWindup, flight = MotionConstants.strikeFlight
        let k = RuneBeat.ramp(t, lift, lift + flight)
        let dying = 1 - RuneBeat.ramp(t, lift + flight, lift + flight + 0.25)
        guard k > 0, dying > 0 else { return }
        for i in 1...14 {
            let back = k - Double(i) * 0.03
            guard back > 0 else { break }
            let fade = 1 - Double(i) / 15
            shine(color, at: from.towards(to, back * back), radius: 30 * fade + 5, strength: 0.34 * fade * dying)
        }
        for i in 0..<16 {
            let born = Double(i) / 16
            let age = t - lift - born * flight
            guard age > 0, age < 0.45 else { continue }
            let angle = Double(i) * 2.4
            let dx: Double = cos(angle) * age * 90
            let dy: Double = sin(angle) * age * 90 + age * age * 220
            let p = from.towards(to, born * born).moved(dx, dy)
            var glint = self
            glint.blendMode = .plusLighter
            glint.opacity = 1 - age / 0.45
            glint.fill(Path(ellipseIn: CGRect(x: p.x - 1.7, y: p.y - 1.7, width: 3.4, height: 3.4)),
                       with: .color(i.isMultiple(of: 2) ? DarkFantasyTheme.forgedGlowCore : color))
        }
    }
}

/// What a rune has in the air, over the whole screen: the spirit with a tail of its light,
/// or the shards thrown back.
struct RuneFlightLayer: View {
    let strike: RuneMoment?
    let swarm: RuneSwarm?
    /// Portrait width.
    let width: CGFloat

    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            TimelineView(.animation) { timeline in
                Canvas { context, _ in
                    var air = context
                    air.translateBy(x: -origin.x, y: -origin.y)
                    if let strike { fly(strike, at: timeline.date, in: air) }
                    if let swarm { throwBack(swarm, timeline.date.timeIntervalSince(swarm.started), in: air) }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func fly(_ moment: RuneMoment, at now: Date, in air: GraphicsContext) {
        guard case .strikes(let from, let to) = moment.role else { return }
        let t = moment.time(now)
        air.trail(moment.spirit.light, t + RunePose.way, from: from, to: to)
        air.paint(moment, t, from: from, to: to, centre: to, width: Double(width))
    }

    /// Nine shards in a loose pack.
    private func throwBack(_ swarm: RuneSwarm, _ t: Double, in air: GraphicsContext) {
        let head = swarm.from.heading(to: swarm.to)
        let isRock = swarm.element == .stone
        let size: Double = swarm.element == .life ? 46 : 40
        for i in 0..<9 {
            let start = Double(i) * 0.016
            let k = RuneBeat.ramp(t, start, start + 0.3)
            guard k > 0, k < 1 else { continue }
            let way: Double = k * k * (1.6 - 0.6 * k)
            let lane = Double((i * 4) % 9 - 4)
            let aside: Double = lane * (5 + 9 * RuneBeat.swell(way, from: 0, for: 1))
            let p = swarm.from.towards(swarm.to, way).moved(cos(head) * aside, sin(head) * aside)
            air.shine(swarm.light, at: p, radius: 34, strength: 0.6)
            let side: Double = size * (0.8 + 0.2 * sin(Double(i) * 2.1))
            var shard = air
            shard.translateBy(x: p.x, y: p.y)
            // The shards are painted leaning to the right; rock tumbles.
            let spin: Double = isRock ? k * 7 : 0
            shard.rotate(by: .radians(head - 0.7 + spin))
            shard.draw(DuelArt.image(swarm.element.bitAsset(i)), in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }
}

/// A rune's spirit over a portrait, from the blow on (a protecting one from just before it),
/// and its name at the portrait's foot.
struct RuneMomentView: View {
    let moment: RuneMoment
    /// Portrait width.
    let width: CGFloat
    /// Another rune's plate stands at the foot: this one goes above it.
    var yields = false

    /// Room for the largest of them to swing in.
    private var room: CGFloat { width * 4.4 }

    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            TimelineView(.animation) { timeline in
                let t = moment.time(timeline.date)
                ZStack {
                    Canvas { context, size in
                        stand(t, centre: CGPoint(x: size.width / 2, y: size.height / 2), origin: origin, in: context)
                    }
                    if let name = moment.name {
                        DuelNamePlate(text: name, width: width, light: moment.spirit.light)
                            .offset(y: yields ? -31 : 0)
                            .opacity(plate(t))
                    }
                }
            }
        }
        .frame(width: room, height: room)
    }

    private func stand(_ t: Double, centre: CGPoint, origin: CGPoint, in context: GraphicsContext) {
        let w = Double(width)
        switch moment.role {
        case .strikes(let from, let to):
            guard !moment.isInAir else { return }
            let start = from.moved(-Double(origin.x), -Double(origin.y))
            let end = to.moved(-Double(origin.x), -Double(origin.y))
            // What is left of the trail lies under it: over it the dark metal went pale.
            context.trail(moment.spirit.light, t + RunePose.way, from: start, to: end)
            context.paint(moment, t, from: start, to: end, centre: centre, width: w)
        case .guards:
            guard t > -MotionConstants.runeRise else { return }
            let pose = RunePose.guarding(moment.spirit.form, moment.outcome, t,
                                         leaves: moment.leaves?.timeIntervalSince(moment.at),
                                         centre: centre, away: moment.side == .player ? 1 : -1, width: w)
            context.paint(moment.spirit, pose, width: w)
        case .wakes:
            context.paint(moment.spirit, RunePose.waking(moment.spirit.form, t, centre: centre), width: w)
        }
    }

    private func plate(_ t: Double) -> Double {
        switch moment.role {
        case .strikes: return RuneBeat.ramp(t, -0.02, 0.08) * (1 - RuneBeat.ramp(t, 0.75, 0.92))
        case .guards: return RuneBeat.ramp(t, -0.16, -0.06) * (1 - RuneBeat.ramp(t, 0.75, 0.92))
        case .wakes: return RuneBeat.ramp(t, 0.05, 0.15) * (1 - RuneBeat.ramp(t, 0.7, 0.84))
        }
    }
}

/// A name at a portrait's foot, the same place for a weapon and a rune: there it covers
/// neither the dice, on the smallest phone either, nor the head of what is named. It starts
/// at the portrait's edge and grows to the right.
struct DuelNamePlate: View {
    let text: String
    /// Portrait width.
    let width: CGFloat
    /// A rune's light under it. The letters stay bone: red and violet drown in the iron.
    var light: Color?

    var body: some View {
        DiceForgedRibbon(text: text)
            .background {
                if let light {
                    Ellipse()
                        .fill(RadialGradient(colors: [light.opacity(0.6), light.opacity(0)], center: .center, startRadius: 0, endRadius: 70))
                        .frame(height: 64)
                        .blendMode(.plusLighter)
                }
            }
            .frame(width: width * 1.15, alignment: .leading)
            .offset(y: width * 0.7)
    }
}
