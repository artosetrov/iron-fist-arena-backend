import SwiftUI

// The blacksmith on the item card (Art, 2026-12-23: the UPGRADED stamp was
// "шаблонная", sat on the art and was too heavy; then "круче анимация, щас
// как-то плоско").
//
// While the server rolls, a painted hammer (`fx-forge-hammer`) swings down
// on the item from the upper left, again and again: on every blow the item
// is knocked back in depth, flashes, a spray of hot sparks flies off the
// point of impact and falls, and the metal warms a little more. The verdict
// comes with one last, heavier blow:
// - success: a gold ring and a bloom behind the item, the heat climbs the
//   metal and cools, embers rise, a gold glint runs across, then the item's
//   own +N tab drops under it;
// - protected: a cold ring and cold sparks, the tab stays;
// - failed: chips fly off and fall, the item shudders and greys, dust falls.
// Everything is read off one clock (`ItemModalCard`'s TimelineView); no
// scale on the item (particles are exempt). Reduce Motion skips all of it.

/// What the anvil is doing with the open item.
enum ItemForgePhase: Equatable {
    case idle
    case striking
    case landed(ItemUpgradeOutcome)
}

/// What comes off the item when the hammer lands.
enum ItemForgeSpray: Equatable {
    case none, hot, cold, chips
}

/// One frame of the forge, read off the clock.
struct ItemForgeLook {
    // The hammer.
    var hammerAngle: Double = 0      // degrees, 0 = on the item, negative = raised
    var hammerOpacity: Double = 0
    // The item.
    var jolt: CGFloat = 0            // pt down
    var shake: CGFloat = 0           // pt sideways
    var tilt: Double = 0             // degrees knocked back in depth
    var flash: Double = 0            // white over the art
    var heat: Double = 0             // ember over the art
    var heatBand: Double = -1        // 0…1 bottom→top front of the heat, <0 = all of it
    var glint: Double = -1           // 0…1 gold light across, <0 = none
    var ashen = false
    // Off the item.
    var spray: ItemForgeSpray = .none
    var sprayAge: Double = -1        // s since the blow, <0 = nothing in the air
    var spraySeed = 0
    var sprayStrength: Double = 1
    var ring: Double = 0
    var ringSpread: Double = 0
    var ringCold = false
    var bloom: Double = 0            // gold light behind the item
    var embersAge: Double = -1
    var dust: Double = 0
    var dustFall: Double = 0

    static let blowPeriod: Double = 0.5
    /// The first blow lands this long after STRIKING starts (the hammer starts raised).
    static let firstBlow: Double = 0.125
    /// The last blow lands this long after the verdict.
    static let finalBlow: Double = 0.1
    /// How long the verdict plays; after it the clock stops.
    static let landDuration: Double = 1.9

    /// Where the hammer's face meets the item, as a fraction of the art.
    static let impact = UnitPoint(x: 0.36, y: 0.34)

    static func striking(_ s: Double) -> ItemForgeLook {
        var look = ItemForgeLook()
        let t = s + blowPeriod - firstBlow
        let blow = Int(t / blowPeriod)
        let u = (t / blowPeriod) - Double(blow)
        look.hammerAngle = swing(u)
        look.hammerOpacity = min(1, s / 0.1)
        look.heat = 0.3 * min(1, s / 2)
        guard blow >= 1 else { return look }
        let age = u * blowPeriod
        look.jolt = CGFloat(4 * knock(age, rise: 0.04, fall: 0.2))
        look.tilt = 9 * knock(age, rise: 0.03, fall: 0.3)
        look.flash = 0.25 * max(0, 1 - age / 0.1)
        look.spray = .hot
        look.sprayAge = age
        look.spraySeed = blow
        look.sprayStrength = 1
        return look
    }

    /// One quick blow that mends a worn item (`CurrencyFlightCenter.repair`): it
    /// lands `finalBlow` after the start, like the last blow of an upgrade.
    static func mending(_ l: Double, seed: Int) -> ItemForgeLook {
        var look = ItemForgeLook()
        guard l >= finalBlow else {
            look.hammerAngle = -62 * (1 - easeIn(l / finalBlow))
            look.hammerOpacity = min(1, max(0, l / 0.04))
            return look
        }
        let a = l - finalBlow
        let r = min(1, a / 0.3)
        look.hammerAngle = -34 * easeOut(r)
        look.hammerOpacity = 1 - r
        look.spray = .hot
        look.sprayAge = a
        look.spraySeed = 11 + seed * 7
        look.sprayStrength = 0.6
        look.ring = 0.8 * max(0, 1 - a / 0.45)
        look.ringSpread = min(1, a / 0.45)
        look.bloom = max(0, 1 - a / 0.6)
        return look
    }

    static func landed(_ outcome: ItemUpgradeOutcome, _ l: Double) -> ItemForgeLook {
        var look = ItemForgeLook()
        // The last swing comes down from high, lands, recoils and goes.
        if l < finalBlow {
            look.hammerAngle = -62 * (1 - easeIn(l / finalBlow))
            look.hammerOpacity = 1
        } else {
            let r = min(1, (l - finalBlow) / 0.35)
            look.hammerAngle = -34 * easeOut(r)
            look.hammerOpacity = 1 - r
        }
        guard l >= finalBlow else { return look }
        let a = l - finalBlow
        look.jolt = CGFloat(7 * knock(a, rise: 0.04, fall: 0.28))
        look.tilt = 15 * knock(a, rise: 0.03, fall: 0.45)
        look.flash = 0.5 * max(0, 1 - a / 0.18)
        look.sprayAge = a
        look.spraySeed = 97
        switch outcome {
        case .success:
            look.spray = .hot
            look.sprayStrength = 1.6
            look.ring = max(0, 1 - a / 0.6)
            look.ringSpread = min(1, a / 0.6)
            look.bloom = a < 0.15 ? a / 0.15 : max(0, 1 - (a - 0.15) / 1.25)
            look.heatBand = min(1, max(0, (a - 0.05) / 0.65))
            look.heat = a < 0.8 ? 0.65 : 0.65 * max(0, 1 - (a - 0.8) / 0.6)
            look.embersAge = a
            if a > 0.95 && a < 1.45 { look.glint = (a - 0.95) / 0.5 }
        case .protected:
            look.spray = .cold
            look.sprayStrength = 1.2
            look.ring = max(0, 1 - a / 0.6)
            look.ringSpread = min(1, a / 0.6)
            look.ringCold = true
        case .failed, .dropped:
            look.spray = .chips
            look.sprayStrength = 1
            look.shake = CGFloat(sin(a * 58) * 6 * max(0, 1 - a / 0.5))
            look.dust = a < 0.15 ? a / 0.15 : max(0, 1 - (a - 0.15) / 0.9)
            look.dustFall = min(1, a / 1.05)
            look.ashen = true
        }
        return look
    }

    /// The hammer over one beat: recoil up, hold, come down hard.
    private static func swing(_ u: Double) -> Double {
        if u < 0.55 { return -55 * easeOut(u / 0.55) }
        if u < 0.8 { return -55 }
        return -55 * (1 - easeIn((u - 0.8) / 0.2))
    }

    /// 0 → 1 fast, then back to 0.
    private static func knock(_ age: Double, rise: Double, fall: Double) -> Double {
        if age < rise { return age / rise }
        return max(0, 1 - (age - rise) / fall)
    }

    static func easeOut(_ x: Double) -> Double { 1 - pow(1 - min(1, max(0, x)), 3) }
    static func easeIn(_ x: Double) -> Double { pow(min(1, max(0, x)), 3) }
}

// MARK: - What flies off the item

/// The hammer, sparks, chips, embers, ring and dust, drawn over the art in
/// the art's own square (`size`); sparks and chips fly past its edges.
struct ItemForgeOverlay: View {
    let look: ItemForgeLook
    let size: CGFloat

    /// The hammer is drawn this much of the art.
    private static let hammerShare: CGFloat = 0.72
    /// The hammer's striking face and the end of its handle, as fractions of the sprite.
    private static let hammerFace = CGPoint(x: 0.96, y: 0.31)
    private static let hammerGrip = UnitPoint(x: 0.12, y: 0.97)

    var body: some View {
        // A fixed square the size of the art; everything bigger than it is
        // an overlay, so the hammer's position stays in the art's own space.
        Color.clear
            .frame(width: size, height: size)
            .overlay { if look.ring > 0 { ring } }
            .overlay { if look.dust > 0 { dust } }
            .overlay { sparks }
            .overlay(alignment: .topLeading) { if look.sprayAge >= 0, look.sprayAge < 0.16 { impactStar } }
            .overlay(alignment: .topLeading) { if look.hammerOpacity > 0 { hammer } }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var sparks: some View {
        Canvas { context, canvas in
            let origin = CGPoint(x: canvas.width / 2 - size / 2, y: canvas.height / 2 - size / 2)
            let hit = CGPoint(x: origin.x + size * ItemForgeLook.impact.x,
                              y: origin.y + size * ItemForgeLook.impact.y)
            if look.embersAge >= 0 {
                ItemForgeParticles.embers(&context, origin: origin, size: size, age: look.embersAge)
            }
            guard look.sprayAge >= 0 else { return }
            switch look.spray {
            case .hot, .cold:
                ItemForgeParticles.sparks(&context, at: hit, age: look.sprayAge, seed: look.spraySeed,
                                          strength: look.sprayStrength, cold: look.spray == .cold)
            case .chips:
                ItemForgeParticles.sparks(&context, at: hit, age: look.sprayAge, seed: look.spraySeed,
                                          strength: 0.6, cold: false)
                ItemForgeParticles.chips(&context, at: hit, age: look.sprayAge, size: size)
            case .none:
                break
            }
        }
        .frame(width: size * 2.2, height: size * 2.2)
    }

    /// The white star where iron meets iron, for the first instant of a blow.
    private var impactStar: some View {
        let k = look.sprayAge / 0.16
        let d = size * (0.35 + 0.25 * k) * (0.8 + 0.2 * look.sprayStrength)
        return Image(decorative: "fx-sparks")
            .resizable()
            .interpolation(.high)
            .frame(width: d, height: d)
            .rotationEffect(.degrees(Double(look.spraySeed) * 37))
            .opacity(1 - k)
            .blendMode(.plusLighter)
            .offset(x: size * ItemForgeLook.impact.x - d / 2, y: size * ItemForgeLook.impact.y - d / 2)
    }

    private var hammer: some View {
        let side = size * Self.hammerShare
        // Put the sprite so its face sits on the point of impact at angle 0.
        let faceX = side * Self.hammerFace.x, faceY = side * Self.hammerFace.y
        let hitX = size * ItemForgeLook.impact.x, hitY = size * ItemForgeLook.impact.y
        return Image(decorative: "fx-forge-hammer")
            .resizable()
            .interpolation(.high)
            .frame(width: side, height: side)
            .rotationEffect(.degrees(look.hammerAngle), anchor: Self.hammerGrip)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 6, x: 4, y: 8)
            .offset(x: hitX - faceX, y: hitY - faceY)
            .opacity(look.hammerOpacity)
    }

    private var ring: some View {
        let d = size * (0.5 + 0.95 * look.ringSpread)
        return Image(decorative: "fx-ring")
            .resizable()
            .interpolation(.high)
            .frame(width: d, height: d)
            .colorMultiply(look.ringCold ? DarkFantasyTheme.itemCardStampMintTop : DarkFantasyTheme.goldBright)
            .opacity(look.ring)
            .blendMode(.plusLighter)
    }

    private var dust: some View {
        HStack(spacing: size * 0.18) {
            Image(decorative: "fx-dust-1").resizable().frame(width: size * 0.3, height: size * 0.3)
            Image(decorative: "fx-dust-2").resizable().frame(width: size * 0.36, height: size * 0.36)
            Image(decorative: "fx-dust-3").resizable().frame(width: size * 0.28, height: size * 0.28)
        }
        .offset(y: size * (0.2 + 0.25 * look.dustFall))
        .opacity(look.dust * 0.8)
    }
}

/// The gold light behind the item after a good blow.
struct ItemForgeBloom: View {
    let amount: Double
    let size: CGFloat

    var body: some View {
        RadialGradient(
            colors: [
                DarkFantasyTheme.itemForgeHeatCore.opacity(0.75 * amount),
                DarkFantasyTheme.itemForgeHeat.opacity(0.35 * amount),
                .clear,
            ],
            center: .center,
            startRadius: 0,
            endRadius: size * 0.75
        )
        .frame(width: size * 1.6, height: size * 1.6)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Particles drawn straight into the Canvas, all from fixed seeds: a frame
/// depends only on the time, so the same blow always looks the same.
enum ItemForgeParticles {
    private static let gravity: Double = 760

    static func sparks(_ context: inout GraphicsContext, at hit: CGPoint, age: Double, seed: Int,
                       strength: Double, cold: Bool) {
        let saved = context.blendMode
        context.blendMode = .plusLighter
        defer { context.blendMode = saved }
        let count = Int(20 * strength)
        for i in 0..<count {
            let life = 0.3 + 0.4 * rnd(seed, i * 5)
            guard age < life else { continue }
            // Off the face of the hammer: up, left, and a few down the right.
            let angle = (-175 + 205 * rnd(seed, i * 5 + 1)) * .pi / 180
            let speed = (200 + 330 * rnd(seed, i * 5 + 2)) * strength
            let vx = cos(angle) * speed, vy = sin(angle) * speed
            let x = hit.x + vx * age
            let y = hit.y + vy * age + 0.5 * gravity * age * age
            let tvx = vx, tvy = vy + gravity * age
            let len = max(6, min(26, hypot(tvx, tvy) * 0.03))
            let norm = max(1, hypot(tvx, tvy))
            var streak = Path()
            streak.move(to: CGPoint(x: x, y: y))
            streak.addLine(to: CGPoint(x: x - tvx / norm * len, y: y - tvy / norm * len))
            let k = age / life
            let color: Color = cold
                ? (k < 0.35 ? DarkFantasyTheme.itemForgeSparkWhite : DarkFantasyTheme.itemCardStampMintTop)
                : (k < 0.25 ? DarkFantasyTheme.itemForgeSparkWhite
                   : k < 0.6 ? DarkFantasyTheme.itemForgeHeatCore : DarkFantasyTheme.itemForgeHeat)
            context.stroke(streak, with: .color(color.opacity(1 - k * k)),
                           style: StrokeStyle(lineWidth: 2 + strength * 0.8, lineCap: .round))
        }
    }

    static func embers(_ context: inout GraphicsContext, origin: CGPoint, size: CGFloat, age: Double) {
        let saved = context.blendMode
        context.blendMode = .plusLighter
        defer { context.blendMode = saved }
        for i in 0..<22 {
            let start = 0.5 * rnd(31, i * 4)
            let t = age - start
            let life = 0.8 + 0.8 * rnd(31, i * 4 + 1)
            guard t > 0, t < life else { continue }
            let x0 = origin.x + size * (0.2 + 0.6 * rnd(31, i * 4 + 2))
            let y0 = origin.y + size * (0.55 + 0.35 * rnd(31, i * 4 + 3))
            let rise = (45 + 70 * rnd(37, i)) * t
            let sway = sin(t * 5 + Double(i)) * 6
            let r = 1.2 + 1.8 * rnd(41, i)
            let k = t / life
            let fade = k < 0.15 ? k / 0.15 : 1 - (k - 0.15) / 0.85
            let rect = CGRect(x: x0 + sway - r, y: y0 - rise - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect.insetBy(dx: -r, dy: -r)),
                         with: .color(DarkFantasyTheme.itemForgeHeat.opacity(0.35 * fade)))
            context.fill(Path(ellipseIn: rect),
                         with: .color(DarkFantasyTheme.itemForgeHeatCore.opacity(fade)))
        }
    }

    static func chips(_ context: inout GraphicsContext, at hit: CGPoint, age: Double, size: CGFloat) {
        let names = ["fx-chip-1", "fx-chip-2", "fx-chip-3", "fx-chip-4"]
        for i in 0..<7 {
            let life = 0.7 + 0.4 * rnd(53, i * 4)
            guard age < life else { continue }
            let angle = (-160 + 150 * rnd(53, i * 4 + 1)) * .pi / 180
            let speed = 120 + 200 * rnd(53, i * 4 + 2)
            let x = hit.x + cos(angle) * speed * age
            let y = hit.y + sin(angle) * speed * age + 0.5 * gravity * age * age
            let side = size * (0.07 + 0.06 * rnd(53, i * 4 + 3))
            var c = context
            c.opacity = 1 - pow(age / life, 2)
            c.translateBy(x: x, y: y)
            c.rotate(by: .radians(age * (6 + 8 * rnd(59, i)) * (i.isMultiple(of: 2) ? 1 : -1)))
            c.draw(c.resolve(Image(names[i % names.count])),
                   in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }

    /// 0…1 from two integers, the same every frame.
    private static func rnd(_ a: Int, _ b: Int) -> Double {
        var h = UInt64(truncatingIfNeeded: a &* 374_761_393 &+ b &* 668_265_263 &+ 1)
        h = (h ^ (h >> 13)) &* 1_274_126_177
        h ^= h >> 16
        return Double(h % 10_000) / 10_000
    }
}

// MARK: - The level tab under the art

/// The item's own +N tab — the one it wears in the bag — hanging under the
/// art after the anvil has spoken. Drops in with a clank; grey after a fail.
struct ItemForgeMark: View {
    let outcome: ItemUpgradeOutcome

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropped = false

    private static let height: CGFloat = 40

    private var level: Int { outcome.level }
    private var won: Bool { if case .success = outcome { return true } else { return false } }
    private var lost: Bool {
        switch outcome {
        case .failed, .dropped: return true
        default: return false
        }
    }

    var body: some View {
        let hot = level >= 6
        let asset = hot ? "slot-tab-level-hot" : "slot-tab-level"
        Text("+\(level)")
            .font(DarkFantasyTheme.numeralLarge)
            .monospacedDigit()
            .foregroundStyle(lost ? DarkFantasyTheme.textSecondary
                             : hot ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
            .offset(y: -1)
            .frame(width: Self.height * ItemSlotMetrics.tabAspect, height: Self.height)
            .background {
                Image(decorative: asset)
                    .resizable()
                    .interpolation(.high)
                    .saturation(lost ? 0.1 : 1)
                    .brightness(lost ? -0.15 : 0)
            }
            .shadow(color: DarkFantasyTheme.gold.opacity(won ? DarkFantasyTheme.opacityStrong : 0), radius: 10)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
            .opacity(dropped ? 1 : 0)
            .offset(y: dropped ? 0 : -22)
            .onAppear {
                if reduceMotion {
                    dropped = true
                } else {
                    withAnimation(MotionConstants.springBouncy.delay(0.45)) { dropped = true }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        switch outcome {
        case .success(let level): tr("Upgraded to plus \(level)", "Улучшено до плюс \(level)")
        case .protected(let level): tr("Upgrade failed, protected at plus \(level)", "Улучшение не удалось, защищено на плюс \(level)")
        case .dropped(let level): tr("Upgrade failed, dropped to plus \(level)", "Улучшение не удалось, упало до плюс \(level)")
        case .failed(let level): tr("Upgrade failed, stays at plus \(level)", "Улучшение не удалось, осталось плюс \(level)")
        }
    }
}

/// "+8 → +9" before and during a strike: the two tabs the item will wear.
struct ItemForgeLevelTabs: View {
    let from: Int
    let to: Int

    private static let height: CGFloat = 34

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            tab(from, dim: true)
            Image("ui-arrow-right")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2)
            tab(to, dim: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("From plus \(from) to plus \(to)")
    }

    private func tab(_ level: Int, dim: Bool) -> some View {
        let hot = level >= 6
        return Text("+\(level)")
            .font(DarkFantasyTheme.numeral)
            .monospacedDigit()
            .foregroundStyle(dim ? DarkFantasyTheme.textSecondary
                             : hot ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
            .offset(y: -1)
            .frame(width: Self.height * ItemSlotMetrics.tabAspect, height: Self.height)
            .background {
                Image(decorative: hot ? "slot-tab-level-hot" : "slot-tab-level")
                    .resizable()
                    .interpolation(.high)
                    .brightness(dim ? -0.2 : 0)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
    }
}
