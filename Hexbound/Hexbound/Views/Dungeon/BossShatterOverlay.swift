import SwiftUI

// MARK: - A boss's finale
//
// The killing blow on a dungeon boss ends as an arena duel does (Art,
// 2026-12-24: "the boss should blow up in the arena too, his card, and the same
// cheering crowd"): his card flies out of his portrait, cracks, is torn apart in
// 3D by the winner's class, and the stands go wild. `DuelFinaleOverlay` plays it;
// this file holds what is the boss's own: his card, his pit behind it, and SLAIN
// with the fight's numbers in place of the banner. It replaced the flat seven
// pieces and sprite burst of 2026-12-20 (canvas board Б4).

/// What the finale needs to know about a felled boss.
struct BossFinale {
    let boss: BossInfo
    var dungeonId: String?
    let rounds: Int
    let dealt: Int
    let taken: Int
    /// The finale is over and the server is still settling the match.
    let counting: Bool

    var spoken: String {
        "\(boss.name) slain in \(rounds) \(rounds == 1 ? "round" : "rounds"). Dealt \(dealt), took \(taken)."
    }
}

/// The boss as a card of the arena deck: the frame of his level, his pit in the
/// window, the figure standing in it.
struct BossFinaleCard: View {
    let boss: BossInfo
    var dungeonId: String?

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let tier = HeroCardTier(level: boss.level)
            let g = tier.geometry
            let bleed = w * LayoutConstants.heroFaceBleed
            let faceW = (g.windowR - g.windowL) * w + bleed * 2
            let faceH = (g.windowB - g.windowT) * h + bleed * 2
            let socket = g.socketR * 2 * w
            let socketX = (g.socketX - g.socketR) * w
            let socketY = g.socketY * h - g.socketR * w
            ZStack(alignment: .topLeading) {
                HeroCardWell(tier: tier, width: w, height: h)
                face(width: faceW, height: faceH, bleed: bleed)
                    .offset(x: g.windowL * w - bleed, y: g.windowT * h - bleed)
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: socket, height: socket)
                    .offset(x: socketX, y: socketY)
                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)
                Text("\(boss.level)")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .frame(width: socket, height: socket)
                    .offset(x: socketX, y: socketY)
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
        .aspectRatio(1 / DuelStageCard.aspect, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func face(width: CGFloat, height: CGFloat, bleed: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id)
                .frame(width: width, height: height)
            EllipticalGradient(
                colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.6)],
                center: UnitPoint(x: 0.5, y: 0.45),
                startRadiusFraction: 0.45,
                endRadiusFraction: 1
            )
            CineBoss(boss: boss)
                .frame(width: width * 0.98, height: height * 0.78)
                .padding(.bottom, height * 0.15)
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.6), location: 0.45),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.97), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height * LayoutConstants.heroFaceScrimShare)
            VStack(spacing: LayoutConstants.space2XS) {
                Text(boss.name)
                    .font(DarkFantasyTheme.heroFaceName)
                    .foregroundStyle(DarkFantasyTheme.heroFaceNameInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(boss.isRealBoss ? "Boss" : "Sparring")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.diceSheetHitText)
                    .lineLimit(1)
            }
            .subtleShadow()
            .padding(.horizontal, bleed + LayoutConstants.spaceSM)
            .padding(.bottom, bleed + LayoutConstants.spaceSM + LayoutConstants.space2XS)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
    }
}

/// The boss's pit under the finale. It darkens once SLAIN is due.
struct BossFinalePit: View {
    let boss: BossFinale
    /// 0…1.
    let dimmed: Double

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss
            BossPitBackdrop(dungeonId: boss.dungeonId, bossIndex: boss.boss.id)
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.75), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.3), location: 0.3),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.35), location: 0.6),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            DarkFantasyTheme.bgAbyss.opacity(dimmed * 0.4)
        }
    }
}

/// SLAIN slams down (`rush2-stamp-slain`), settles, and the fight's three
/// numbers come up under it.
struct BossSlainVerdict: View {
    let finale: BossFinale
    /// Seconds since the stamp hit (negative: not yet).
    let t: Double
    /// Reduce Motion: everything in its last place.
    let still: Bool
    let size: CGSize

    private static let settleAt = 0.6

    var body: some View {
        let clock = still ? 10 : t
        let stampW = min(size.width * 0.82, 340)
        let stampH = stampW * 0.427
        let slam = Cine.ramp(clock, -0.15, 0, .easeIn)
        let settle = Cine.ramp(clock, Self.settleAt, Self.settleAt + 0.5, .easeInOut)
        let puff = Cine.ramp(clock, 0, 0.6)
        let puffOpacity = Cine.pulse(clock, -0.02, 0.08, 0.6) * 0.85
        let stats = Cine.ramp(clock, Self.settleAt + 0.2, Self.settleAt + 0.55)
        let restY = size.height * 0.27
        let hitY = size.height * 0.36
        ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                CineSprite(asset: "fx-dust-3", size: 140, opacity: puffOpacity, scale: Cine.mix(0.4, 1.7, puff))
                    .position(x: size.width / 2 + stampW * 0.32 * CGFloat(side), y: hitY + 10)
            }
            Image("rush2-stamp-slain")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: stampW, height: stampH)
                .shadow(color: DarkFantasyTheme.danger.opacity(0.35), radius: 16)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 6, y: 5)
                // Slam overlay pattern (CLAUDE.md, Motion): from big to rest, then it settles smaller.
                .scaleEffect(Cine.mix(2.3, 1, slam) * Cine.mix(1, 0.82, settle))
                .rotationEffect(.degrees(Double(Cine.mix(-16, -6, slam))))
                .opacity(slam > 0 ? 1 : 0)
                .position(x: size.width / 2, y: Cine.mix(hitY, restY, settle))
            VStack(spacing: LayoutConstants.spaceMS) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForgedTag(text: "\(finale.rounds) \(finale.rounds == 1 ? "ROUND" : "ROUNDS")",
                              ink: DarkFantasyTheme.textPrimary, height: 30)
                    ForgedTag(text: "\(finale.dealt) DEALT", ink: DarkFantasyTheme.goldBright, height: 30)
                    ForgedTag(text: "\(finale.taken) TAKEN",
                              ink: finale.taken == 0 ? DarkFantasyTheme.textStatusGood : DarkFantasyTheme.diceSheetHitText,
                              height: 30)
                }
                Text("Counting the spoils…")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                    .opacity(finale.counting ? 1 : 0)
            }
            .position(x: size.width / 2, y: restY + stampH * 0.5 + 50 + Cine.mix(10, 0, stats))
            .opacity(stats)
        }
        .frame(width: size.width, height: size.height)
    }
}
