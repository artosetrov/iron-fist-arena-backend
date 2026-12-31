import SwiftUI

// MARK: - A boss's finale
//
// The killing blow on a dungeon boss ends as an arena duel does (Art,
// 2026-12-24: "the boss should blow up in the arena too, his card, and the same
// cheering crowd"): his card flies out of his portrait, cracks, is torn apart in
// 3D by the winner's class, and the stands go wild. `DuelFinaleOverlay` plays it;
// this file holds what is the boss's own: his card and his pit behind it. The
// victory emblem over it (`VictoryEmblem`) is the arena's too since 2026-12-26;
// before that a SLAIN stamp fell here with the numbers on tags. It replaced the flat seven
// pieces and sprite burst of 2026-12-20 (canvas board Б4).

/// What the finale needs to know about a felled boss.
struct BossFinale {
    let boss: BossInfo
    var dungeonId: String?
    /// The finale is over and the server is still settling the match.
    let counting: Bool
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
                Text(boss.name.tr)
                    .font(DarkFantasyTheme.heroFaceName)
                    .foregroundStyle(DarkFantasyTheme.heroFaceNameInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(boss.isRealBoss ? tr("Boss", "Босс") : tr("Sparring", "Спарринг"))
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.diceSheetHitText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .subtleShadow()
            .padding(.horizontal, bleed + LayoutConstants.spaceSM)
            .padding(.bottom, bleed + LayoutConstants.spaceSM + LayoutConstants.space2XS)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
    }
}

/// The boss's pit under the finale. It darkens once the emblem is due.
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
