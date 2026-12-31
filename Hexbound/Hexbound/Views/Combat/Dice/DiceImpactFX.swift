//
//  DiceImpactFX.swift
//  Hexbound
//
//  What a blow looks like when it lands on a portrait (2026-12-18, Art: "rethink
//  every effect of the fight … not only blood but ice or fire … the hits of the
//  dice should carry the physics and the force of the blow").
//
//  One blow is built the same way every time; the element only swaps the sprites:
//    1. the streak of the swing is already there when the die arrives,
//    2. everything holds for a few hundredths of a second (the hit-stop),
//    3. the element's burst springs open with white sparks over it,
//    4. the portrait recoils and the table jerks (the view model does both),
//    5. shards fly out fast and fall with weight,
//    6. a mark stays on the portrait — and a crack, after a crit,
//    7. the number comes last.
//
//  The sprites are painted (`Assets.xcassets/FX`, `scripts/fx_assets.py`); motion,
//  fade and blend are code, driven by the clock: a piece knows when the blow
//  landed and draws where it should be now.
//

import SwiftUI

// MARK: - Element

/// What a blow is made of. Follows the duel's own states: a plain hit and a bleed
/// draw blood, a burn is fire, a freeze ice, poison poison, a stun lightning. A rune
/// gives the blow its own power, so it knows four more (Art, 2026-12-30).
enum DiceStrikeElement: String, Sendable, CaseIterable {
    case blood, fire, ice, poison, bolt, shadow, arcane, stone, life

    /// The element of a rune effect or of a damage-over-time kind
    /// (`bleed`, `burn`, `freeze`, `poison`, `stun`); anything else draws blood.
    init(effect: String?) {
        switch effect {
        case "burn": self = .fire
        case "freeze": self = .ice
        case "poison": self = .poison
        case "stun": self = .bolt
        default: self = .blood
        }
    }

    init(power: DiceRunePower) {
        switch power {
        case .ember: self = .fire
        case .blood: self = .blood
        case .venom: self = .poison
        case .shadow: self = .shadow
        case .arcane: self = .arcane
        case .frost: self = .ice
        case .stone: self = .stone
        case .life: self = .life
        case .storm: self = .bolt
        }
    }

    var burstAsset: String { "fx-\(rawValue)-burst" }
    /// The burst of a crit.
    var greatAsset: String { "fx-\(rawValue)-great" }
    /// How many painted marks the element has: blood six (Art, 2026-12-19:
    /// "more varied … now it's as if there are only these"), the rest one.
    var markVariants: Int { self == .blood ? 6 : 1 }

    /// What stays on the portrait: one of the element's marks.
    func markAsset(_ variant: Int) -> String {
        markVariants > 1 ? "fx-\(rawValue)-mark-\(abs(variant) % markVariants + 1)" : "fx-\(rawValue)-mark"
    }

    /// One of the element's six shards.
    func bitAsset(_ index: Int) -> String {
        "fx-\(rawValue)-bit-\(abs(index) % 6 + 1)"
    }

    /// The mark's width, in portrait widths (the snowflake is the widest).
    var markWidth: CGFloat { self == .ice ? 0.6 : 0.5 }
}

// MARK: - One blow

/// Everything that plays over a portrait when something lands on it.
struct DiceImpactView: View {
    /// A rune's spirit stands in the middle of it: the ring, the dust and the burst are
    /// behind it, the sparks, the shards and the number in front.
    enum Layer { case behind, front }

    let layer: Layer
    let splat: DiceBattleViewModel.Splat
    /// The portrait's width: every size here is a share of it.
    let width: CGFloat
    /// The blow comes from below (your die into their portrait) or from above.
    let fromBelow: Bool
    /// How far the number may spill past the portrait's leading edge.
    var leadingRoom: CGFloat = .infinity

    private var isHit: Bool { splat.kind == .hit }
    private var isBlocked: Bool { splat.kind == .blocked }
    /// A crit and a blocked blow shake the dust out: ring and dust.
    private var isHeavy: Bool { (isHit && splat.crit) || isBlocked }

    /// The hold before the burst.
    private var hold: Double {
        switch splat.kind {
        case .hit: return splat.crit ? MotionConstants.strikeHitStopCrit : MotionConstants.strikeHitStop
        case .blocked: return MotionConstants.strikeHitStop
        case .status, .tick, .answer, .mend: return 0
        }
    }

    /// A status taking hold and a tick of damage are smaller than a blow.
    private var reach: CGFloat {
        switch splat.kind {
        case .hit, .blocked, .mend: return 1
        case .answer: return 0.8
        case .status: return 0.72
        case .tick: return 0.5
        }
    }

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSince(splat.started)
            ZStack {
                switch layer {
                case .behind:
                    if isHeavy {
                        ring(at: time)
                        dust(at: time, side: -1)
                        dust(at: time, side: 1)
                    }
                    if !isBlocked, splat.kind != .mend {
                        burst(at: time)
                    }
                case .front:
                    if isHit || isBlocked {
                        // The white star would hide a spirit, and a spirit is its own swing.
                        if !splat.hasSpirit { sparks(at: time) }
                        if !splat.isSpiritsBlow { slash(at: time) }
                    }
                    if splat.kind != .mend {
                        shards(at: time)
                    }
                    if splat.damage > 0 {
                        number(at: time)
                    }
                }
            }
        }
    }

    // MARK: 1 · the swing

    /// The streak is at the portrait the moment the die is; it holds through the
    /// hit-stop and is gone right after.
    private func slash(at time: Double) -> some View {
        let fade = Self.ramp(time, hold, hold + MotionConstants.strikeSlashFade)
        let slide = CGFloat(Self.ramp(time, 0, hold + MotionConstants.strikeSlashFade))
        let side = width * 1.2
        // The art runs from lower left to upper right: a blow from below as it is,
        // a blow from above flipped.
        let along: CGFloat = fromBelow ? -1 : 1
        // it starts a little short of the centre and runs through it
        let shift: CGFloat = width * (0.16 * slide - 0.04)
        let alpha: Double = time < hold + MotionConstants.strikeSlashFade ? 1 - fade : 0
        return Image(decorative: "fx-slash")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: side, height: side)
            .scaleEffect(x: 1, y: fromBelow ? 1 : -1)
            .offset(x: shift, y: along * shift)
            .opacity(alpha)
    }

    // MARK: 3 · the burst

    private func burst(at time: Double) -> some View {
        let great = isHit && splat.crit
        let side = width * (great ? 1.78 : 1.38) * reach
        let open = CGFloat(Self.easeOut(Self.ramp(time, hold, hold + MotionConstants.strikeBurstIn)))
        let settle = CGFloat(Self.ramp(time, hold + MotionConstants.strikeBurstIn, hold + MotionConstants.strikeBurstSettle))
        let thin = CGFloat(Self.ramp(time, hold + MotionConstants.strikeBurstSettle, hold + MotionConstants.strikeBurstLife))
        let scale: CGFloat = 0.3 + 0.76 * open - 0.06 * settle + 0.12 * thin
        let turn: Double = Double(12 * open + 4 * thin) - 12
        let alpha: Double = time < hold ? 0 : Double(1 - thin)
        return Image(decorative: great ? splat.element.greatAsset : splat.element.burstAsset)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: side, height: side)
            .scaleEffect(scale)
            .rotationEffect(.degrees(turn))
            .opacity(alpha)
    }

    private func sparks(at time: Double) -> some View {
        let side = width * (isHit && splat.crit ? 2.0 : 1.5)
        let start = max(0, hold - 0.01)
        let pop = CGFloat(Self.ramp(time, start, start + 0.035))
        let thin = CGFloat(Self.ramp(time, start + 0.035, start + MotionConstants.strikeSparksLife))
        let scale: CGFloat = 0.4 + 0.6 * pop + 0.35 * thin
        let alpha: Double = time < start ? 0 : Double(1 - thin)
        return Image(decorative: "fx-sparks")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: side, height: side)
            .scaleEffect(scale)
            .opacity(alpha)
            .blendMode(.screen)
    }

    private func ring(at time: Double) -> some View {
        let grow = CGFloat(Self.ramp(time, hold, hold + MotionConstants.strikeRingLife))
        let side = width * 1.7
        let scale: CGFloat = 0.3 + 1.2 * grow
        let alpha: Double = time < hold ? 0 : Double(0.9 * (1 - grow))
        return Image(decorative: "fx-ring")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: side, height: side)
            .scaleEffect(scale)
            .opacity(alpha)
    }

    private func dust(at time: Double, side: CGFloat) -> some View {
        let drift = CGFloat(Self.easeOut(Self.ramp(time, hold, hold + MotionConstants.strikeDustLife)))
        let size = width * 0.7
        let scale: CGFloat = 0.4 + 0.7 * drift
        let dx: CGFloat = side * width * 0.7 * drift
        let dy: CGFloat = width * (0.2 + 0.18 * drift)
        let alpha: Double = time < hold ? 0 : Double(0.8 * (1 - drift))
        // three painted puffs: the left one changes from blow to blow
        let leftPuff: String = splat.seed.isMultiple(of: 2) ? "fx-dust-1" : "fx-dust-3"
        return Image(decorative: side < 0 ? leftPuff : "fx-dust-2")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .scaleEffect(scale)
            .offset(x: dx, y: dy)
            .opacity(alpha)
    }

    // MARK: 5 · the shards

    /// Six shards of the element (ten with stone chips on a crit, stone only on a
    /// block, unless a rune held it), each on its own course. The courses come from the blow's seed, so a
    /// redraw never reshuffles them.
    private func shards(at time: Double) -> some View {
        var random = ForgeRandom(seed: splat.seed)
        let count: Int
        switch splat.kind {
        case .hit: count = splat.crit ? 10 : 6
        case .blocked, .answer: count = 6
        case .status: count = 4
        case .tick: count = 3
        case .mend: count = 0
        }
        let start = hold + 0.01
        let out = CGFloat(Self.easeOut(Self.ramp(time, start, start + MotionConstants.strikeShardOut)))
        let fallLinear = Self.ramp(time, start + MotionConstants.strikeShardOut,
                                   start + MotionConstants.strikeShardOut + MotionConstants.strikeShardFall)
        let fall = CGFloat(fallLinear * fallLinear)
        let far: Double = isHit && splat.crit ? 1.25 : 1
        let span: CGFloat = width * reach
        let pieces: [Shard] = (0..<count).map { index in
            let stone: Bool = (isBlocked && splat.element == .blood) || index >= 6
            // two of three go up and out, the third down
            let angle: Double = index % 3 == 0 ? random.range(0.2, 2.9) : random.range(-2.9, -0.2)
            let radius: Double = random.range(0.54, 0.96) * far
            let turns: Double = random.range(140, 420)
            let spin: Double = random.unit() < 0.5 ? -turns : turns
            let size: Double = stone ? random.range(0.11, 0.16) : random.range(0.15, 0.24)
            let asset: String = stone ? "fx-chip-\(index % 4 + 1)" : splat.element.bitAsset(index)
            return Shard(
                id: index,
                asset: asset,
                dx: CGFloat(radius * cos(angle)) * span,
                dy: CGFloat(radius * sin(angle) * 0.8) * span,
                spin: spin,
                size: CGFloat(size) * width
            )
        }
        // the same for every shard at this moment
        let scale: CGFloat = 0.4 + 0.6 * out - 0.1 * fall
        let turned: Double = Double(0.6 * out + 0.4 * fall)
        let reachOut: CGFloat = out + 0.18 * fall
        let drop: CGFloat = width * 0.46 * fall
        let alpha: Double = time < start ? 0 : Double(1 - fall)
        return ZStack {
            ForEach(pieces) { piece in
                Image(decorative: piece.asset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: piece.size, height: piece.size)
                    .scaleEffect(scale)
                    .rotationEffect(.degrees(piece.spin * turned))
                    .offset(x: piece.dx * reachOut, y: piece.dy * out + drop)
                    .opacity(alpha)
            }
        }
    }

    private struct Shard: Identifiable {
        let id: Int
        let asset: String
        let dx: CGFloat
        let dy: CGFloat
        let spin: Double
        let size: CGFloat
    }

    // MARK: 7 · the number

    /// "−47", big over the portrait (Art, 2026-12-19: "the numbers of a blow much
    /// bigger and more visible"): bone on a thick ink edge; a crit larger, in gold,
    /// with CRIT over it. It arrives after the burst has opened and outlives it.
    /// Centred on the portrait; wider than it, it spills past the leading edge only
    /// as far as `leadingRoom` and grows the other way.
    /// HP given back is green and comes at once.
    private func number(at time: Double) -> some View {
        let isMend = splat.kind == .mend
        let start = isMend ? 0 : hold + MotionConstants.strikeBurstIn * 0.75
            + (splat.hasSpirit ? MotionConstants.runeNumberLag : 0)
        let arrive = CGFloat(Self.easeOut(Self.ramp(time, start, start + MotionConstants.strikeNumberIn)))
        let leave = CGFloat(Self.ramp(time, MotionConstants.strikeNumberHold,
                                      MotionConstants.strikeNumberHold + MotionConstants.strikeNumberOut))
        // up into place, then floating off
        let rise: CGFloat = 16 * (1 - arrive) - 40 * leave
        let alpha: Double = time < start ? 0 : Double(arrive * (1 - leave))
        let crit = splat.crit
        let room = leadingRoom
        let side = width
        return VStack(spacing: -6) {
            if crit {
                DiceStrikeNumberLabel(text: tr("Crit", "Крит"), font: DarkFantasyTheme.diceStrikeCrit,
                                      fill: DarkFantasyTheme.diceForgeGoldLight,
                                      drop: DarkFantasyTheme.diceCritEmber, edge: 2.5, tracking: 3)
            }
            DiceStrikeNumberLabel(text: "\(isMend ? "+" : "−")\(splat.damage)",
                                  font: crit ? DarkFantasyTheme.diceStrikeNumberCrit : DarkFantasyTheme.diceStrikeNumber,
                                  fill: isMend ? DarkFantasyTheme.success : crit ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary,
                                  drop: isMend ? DarkFantasyTheme.bgAbyss
                                      : crit ? DarkFantasyTheme.diceCritEmber : DarkFantasyTheme.diceStrikeBottom,
                                  edge: crit ? 4 : 3.5)
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 8)
        .fixedSize()
        .alignmentGuide(.leading) { d in min((d.width - side) / 2, room) }
        .frame(width: side, alignment: .leading)
        .offset(y: rise)
        .opacity(alpha)
    }

    // MARK: Clock helpers

    /// 0 before `from`, 1 after `to`, straight in between.
    private static func ramp(_ time: Double, _ from: Double, _ to: Double) -> Double {
        guard to > from else { return time >= to ? 1 : 0 }
        return min(1, max(0, (time - from) / (to - from)))
    }

    /// Fast first, then slowing down.
    private static func easeOut(_ u: Double) -> Double {
        1 - pow(1 - u, 3)
    }
}

/// A blow's number or word: the fill over a thick ink edge (eight offset copies)
/// and a coloured drop under it, so it reads over blood, fire and the portrait.
private struct DiceStrikeNumberLabel: View {
    let text: String
    let font: Font
    let fill: Color
    let drop: Color
    /// The ink edge's thickness.
    let edge: CGFloat
    var tracking: CGFloat = 0

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                glyphs
                    .foregroundStyle(DarkFantasyTheme.bgAbyss)
                    .offset(x: edge * Self.compass[index].x, y: edge * Self.compass[index].y)
            }
            glyphs
                .foregroundStyle(fill)
        }
        .compositingGroup()
        .shadow(color: drop, radius: 0, y: 4)
    }

    private var glyphs: some View {
        Text(text)
            .font(font)
            .tracking(tracking)
            .monospacedDigit()
    }

    /// The eight directions the edge is drawn in.
    private static let compass: [CGPoint] = (0..<8).map { (index: Int) -> CGPoint in
        let angle = Double(index) * Double.pi / 4
        return CGPoint(x: cos(angle), y: sin(angle))
    }
}

// MARK: - What stays

/// The marks blows have left on a portrait: stains, scorches, frost — and the
/// crack of a crit. They creep in from the portrait's sides (the view model
/// places them there), so the face and the name stay clear, and they are cut
/// to the portrait's arch, so nothing hangs in the air.
struct DiceStrikeMarksView: View {
    let marks: [DiceBattleViewModel.StrikeMark]
    /// The portrait's width.
    let width: CGFloat

    var body: some View {
        ZStack {
            ForEach(marks) { mark in
                if mark.cracked {
                    Image(decorative: "fx-crack-great")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: width * 1.5, height: width * 1.5)
                        .rotationEffect(.degrees(mark.turn))
                        .opacity(0.5)
                }
                Image(decorative: mark.element.markAsset(mark.variant))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: width * mark.element.markWidth * mark.size,
                           height: width * mark.element.markWidth * mark.size)
                    .scaleEffect(x: mark.mirrored ? -1 : 1, y: 1)   // mirroring keeps the drips running down
                    .rotationEffect(.degrees(mark.tilt))
                    .offset(x: mark.offset.width * width, y: mark.offset.height * width)
                    .opacity(0.9)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(DicePortraitArchShape())
        .animation(.easeOut(duration: MotionConstants.fast), value: marks.count)
    }
}

// MARK: - The light of a status

/// While a status lasts, its element lights the portrait: frost stays put on a
/// frozen fighter, fire and poison breathe, lightning flickers on a stunned one.
struct DiceStatusTintView: View {
    /// What the server says this fighter is under right now.
    let state: DiceSideView?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The strongest thing to show: frozen, then stunned, then the first lasting damage.
    private var element: DiceStrikeElement? {
        guard let state else { return nil }
        if state.frozen { return .ice }
        if state.stunned { return .bolt }
        if let dot = state.dots.first { return DiceStrikeElement(effect: dot.kind) }
        return nil
    }

    var body: some View {
        if let element {
            if element == .ice || reduceMotion {
                light(element, strength: 1)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    light(element, strength: Self.strength(element, at: t))
                }
            }
        }
    }

    /// Fire and poison breathe slowly; lightning flickers.
    private static func strength(_ element: DiceStrikeElement, at time: Double) -> Double {
        switch element {
        case .bolt:
            let flicker = sin(time * 31) * sin(time * 17)
            return 0.55 + 0.45 * flicker
        default:
            return 0.7 + 0.3 * sin(2 * .pi * time / MotionConstants.statusTintPulse)
        }
    }

    private func light(_ element: DiceStrikeElement, strength: Double) -> some View {
        DicePortraitArchShape()
            .fill(Self.gradient(element))
            .opacity(max(0, strength))
            .blendMode(.screen)
            .allowsHitTesting(false)
    }

    private static func gradient(_ element: DiceStrikeElement) -> AnyShapeStyle {
        switch element {
        case .ice:
            return AnyShapeStyle(LinearGradient(
                colors: [DarkFantasyTheme.fxTintIce.opacity(0.34), DarkFantasyTheme.fxTintIceDeep.opacity(0.5)],
                startPoint: .top, endPoint: .bottom
            ))
        case .fire:
            return AnyShapeStyle(RadialGradient(
                colors: [DarkFantasyTheme.fxTintFire.opacity(0.6), DarkFantasyTheme.fxTintFireDeep.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.62), startRadius: 0, endRadius: 110
            ))
        case .poison:
            return AnyShapeStyle(RadialGradient(
                colors: [DarkFantasyTheme.fxTintPoison.opacity(0.45), DarkFantasyTheme.fxTintPoisonDeep.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.7), startRadius: 0, endRadius: 110
            ))
        case .bolt:
            return AnyShapeStyle(RadialGradient(
                colors: [DarkFantasyTheme.fxTintBolt.opacity(0.6), DarkFantasyTheme.fxTintBoltDeep.opacity(0)],
                center: .center, startRadius: 0, endRadius: 110
            ))
        // Runes only strike with the last four; no status lasts in them.
        case .blood, .shadow, .arcane, .stone, .life:
            return AnyShapeStyle(RadialGradient(
                colors: [DarkFantasyTheme.fxTintBlood.opacity(0.35), DarkFantasyTheme.fxTintBlood.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.75), startRadius: 0, endRadius: 100
            ))
        }
    }
}
