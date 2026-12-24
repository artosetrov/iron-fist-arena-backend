//
//  DiceBattleView.swift
//  Hexbound
//
//  Dice combat — battle screen (prototype "Hexbound Dice Duel").
//  Top: the same YOU / ENEMY duel header (portraits, hit flash, HP) as the
//  interactive screen. Below, no scrolling: two lanes —
//    YOUR STRIKE   their guard die · result chip · your attack die
//    ENEMY STRIKE  their attack die · result chip · your guard die
//  then a one-line hint and AUTO / FIGHT. Tap one of your dice to spend
//  Focus (reroll 2, set a face 4) in a bottom sheet.
//
//  3D table (DICE_3D_THROW.md): unless Reduce Motion is on, the lanes are a
//  RealityKit table (DiceTable3DView) the player throws the dice onto. In a
//  duel it fills the screen, Hearthstone style (Art, 2026-12-11/14): their
//  portrait top-left, yours bottom-left, each reaching over the mat's border
//  (yours too since 2026-12-19) with HP and Focus beside it; the round ribbons
//  sit beside theirs, the hint beside yours, and AUTO / FIGHT run the width of
//  the screen under it all. The mat runs edge to edge between the two and the
//  portraits take the height it leaves. Strikes fly from the dice into the
//  portraits.
//  Boss fights use the same layout (Art, 2026-12-17: "the boss on top, the
//  hero at the bottom, like the arena"): the boss's portrait over its lair,
//  its powers and the enrage mark beside it.
//

import SwiftUI

struct DiceBattleView: View {
    @Bindable var vm: DiceBattleViewModel
    var onFinished: ((DiceBattleViewModel.Phase) -> Void)? = nil

    @Environment(GameDataCache.self) private var cache
    /// "Leave the fight?" is up.
    @State private var zoneBeforeFight: AmbientZone?
    @State private var confirmLeave = false
    /// The 3D table joins a duel a beat after the closed curtain is on screen.
    /// Built in the same frame, it held that frame for over a second: FIGHT was
    /// tapped and nothing moved (tech audit 2026-12-22). Now the curtain answers
    /// the tap, and the table is built behind it.
    @State private var tableMounted: Bool

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(vm: DiceBattleViewModel, onFinished: ((DiceBattleViewModel.Phase) -> Void)? = nil) {
        _vm = Bindable(wrappedValue: vm)
        self.onFinished = onFinished
        _tableMounted = State(initialValue: !vm.opensWithCurtain)
    }

    /// Dungeon boss fights put the boss on a stage instead of the duel
    /// header: full-body art, a long HP bar, the player as a slim strip.
    private var boss: BossInfo? {
        guard vm.opponentType == .dungeonBoss, let name = vm.defenderProfile?.name else { return nil }
        return EnemyPortraitResolver.bossInfo(for: name, cache: cache)
    }

    /// How far the lair backdrop reaches above the boss stage.
    private static let lairOverhang: CGFloat = 96

    /// The dungeon this boss lives in — frames its lair backdrop.
    private var bossDungeonId: String? {
        guard let name = vm.defenderProfile?.name else { return nil }
        return EnemyPortraitResolver.dungeonId(forBossName: name, cache: cache)
    }

    /// Boss phase 2: it rolls a second attack die this round.
    private var bossEnraged: Bool { vm.match?.roll.o.a2 != nil }

    /// HP fraction where the boss goes to phase 2, when the server says.
    private var bossPhase2: Double? {
        guard let t = vm.match?.rules.bossPhase2Hp, t > 0, t < 1 else { return nil }
        return t
    }

    /// The kill overlay holds from the KO through `.finished`, so it is
    /// still up while the battle screen pops back to the dungeon.
    private var showsKillOverlay: Bool {
        guard vm.endWon == true else { return false }
        switch vm.phase {
        case .ending, .completing, .finished: return true
        default: return false
        }
    }

    var body: some View {
        // No VICTORY/DEFEAT card inside the fight: the result screen comes
        // right after and says it again — "first I lost, then a modal says I
        // lost" (Art, 2026-12-16). Boss wins keep their kill overlay.
        GeometryReader { geo in
            let compact = geo.size.height < 760
            let stageHeight = bossStageHeight(geo.size)
            ZStack(alignment: .top) {
                DarkFantasyTheme.bgPrimary.ignoresSafeArea()

                if vm.prefers3DTable {
                    duelTableScreen(geo)
                } else {
                    // Reduce Motion: flat lanes. A boss still stands on top
                    // and the hero sits at the bottom, by the controls.
                    VStack(spacing: compact ? LayoutConstants.spaceSM : LayoutConstants.spaceMS) {
                        if let boss {
                            bossHeader(boss, stageHeight: stageHeight)
                        } else {
                            duelHeader(compact: compact)
                        }
                        roundStrip
                        DiceTableView(
                            vm: vm,
                            dieSize: dieSize(geo.size, header: boss != nil
                                             ? stageHeight + Self.playerStripHeight + LayoutConstants.spaceSM
                                             : (compact ? 172 : 236)),
                            hideEndCard: true
                        )
                        if boss != nil {
                            playerStrip
                        }
                        hintLine
                        bottomBar
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.vertical, LayoutConstants.spaceSM)
                }

                // Only while the first answer is overdue: the fight opens on the
                // VS slam and dice the player can already pick up.
                if vm.showsConnecting {
                    ConnectingPillStrip(label: "Connecting · rolling the dice")
                        .padding(.top, LayoutConstants.spaceMD)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }

                // The opening on stage (Art, 2026-12-20): the curtain with both
                // hero cards parts on the table, the cards fly into the portraits.
                // The 2D lanes have no portraits to fly to: the VS slam stays.
                if vm.versusBeat {
                    if vm.prefers3DTable {
                        DuelCurtainIntro(
                            player: vm.attackerProfile,
                            enemy: vm.defenderProfile,
                            stageReady: { vm.table?.isStaged == true },
                            portraitFrame: { vm.portraitFrames[$0] },
                            onLand: { vm.portraitsLanded = true },
                            onDone: { vm.curtainOpened() }
                        )
                        .zIndex(15)
                    } else {
                        DiceVersusSlam { vm.versusBeat = false }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .allowsHitTesting(false)
                    }
                }

                if let impact = vm.impact {
                    DuelImpactLayer(impact: impact)
                        .id(impact.id)
                        .zIndex(12)
                }

                CombatVFXOverlay(vfxManager: vm.vfxManager, speedMultiplier: 1.0)
                    .allowsHitTesting(false)
                CombatFXImageOverlay(fxManager: vm.fxImageManager)
                    .allowsHitTesting(false)

                if let banner = vm.banner {
                    DiceBannerView(banner: banner) { vm.banner = nil }
                        .id(banner.id)
                        .frame(maxHeight: .infinity)
                        .allowsHitTesting(false)
                }

                if vm.sheetDie != nil {
                    DiceActionSheet(vm: vm)
                        .transition(.opacity)
                        .zIndex(10)
                }

                // The end on stage: the loser's card shatters, the banner drops,
                // then the result screen (Art, 2026-12-20).
                if let finale = vm.finale {
                    DuelFinaleOverlay(
                        finale: finale,
                        loser: finale.loser == .player ? vm.attackerProfile : vm.defenderProfile,
                        winner: finale.loser == .player ? vm.defenderProfile : vm.attackerProfile,
                        startFrame: vm.portraitFrames[finale.loser]
                    )
                    .transition(.opacity)
                    .zIndex(25)
                }

                if confirmLeave {
                    DuelLeaveConfirm(
                        onLeave: { confirmLeave = false; vm.forfeit() },
                        onStay: { confirmLeave = false }
                    )
                    .transition(.opacity)
                    .zIndex(30)
                }

                // Killing blow on a dungeon boss: it cracks with fire and
                // breaks apart, SLAIN stamps down (canvas board Б4) while the
                // match settles; the victory card follows in the dungeon.
                if let boss, showsKillOverlay {
                    BossShatterOverlay(
                        boss: boss,
                        dungeonId: bossDungeonId,
                        rounds: min(vm.round, vm.maxRounds),
                        dealt: vm.stats.dealt,
                        taken: vm.stats.taken,
                        counting: vm.phase == .completing
                    )
                    .transition(.opacity)
                    .zIndex(20)
                }
            }
            .animation(.easeOut(duration: 0.2), value: vm.sheetDie)
            // The whole screen kicks with a blow that goes through.
            .modifier(DuelScreenShake(impact: vm.impact))
            .animation(.easeOut(duration: MotionConstants.fast), value: confirmLeave)
            .animation(.easeOut(duration: 0.25), value: showsKillOverlay)
        }
        .overlayPreferenceValue(FighterAnchorKey.self) { entries in
            GeometryReader { proxy in
                Color.clear
                    .onAppear { publishAnchors(entries, proxy: proxy) }
                    .onChange(of: proxy.size.width) { _, _ in publishAnchors(entries, proxy: proxy) }
            }
            .allowsHitTesting(false)
        }
        .onAppear {
            // The fight has its own music, not the hub's (Art, 2026-12-21):
            // only the old auto-fight screen ever set it. Back to where we
            // came from when the duel goes away.
            zoneBeforeFight = AmbientManager.shared.currentZone
            AmbientManager.shared.setZone(Self.ambientZone(for: vm.opponentType))
            vm.startMatch()
        }
        .task {
            guard !tableMounted else { return }
            // Long enough for the curtain's first frame to reach the screen.
            try? await Task.sleep(for: .milliseconds(60))
            tableMounted = true
        }
        .onDisappear {
            AmbientManager.shared.setZone(zoneBeforeFight ?? .hub)
        }
        .onChange(of: phaseKey(vm.phase)) { _, _ in
            switch vm.phase {
            case .finished, .unavailable, .error: onFinished?(vm.phase)
            default: break
            }
        }
    }

    /// Die edge in points: fits two dice + chip + labels per lane in the
    /// space under the header, capped at 112 (the face tile's design size).
    private func dieSize(_ size: CGSize, header: CGFloat) -> CGFloat {
        let chrome: CGFloat = 24 + 40 + 56 + 5 * LayoutConstants.spaceMS + 2 * LayoutConstants.spaceSM
        let lane = size.height - header - chrome
        let byHeight = (lane - 104) / 2
        let byWidth = (size.width - 2 * LayoutConstants.screenPadding - LayoutConstants.spaceMD) / 2 - 24
        return max(64, min(112, byHeight, byWidth))
    }

    // MARK: - 3D table layout

    /// The mat on screen at the duel camera, height ÷ width (DiceTableScene.tilt 0.26).
    private static let duelMatAspect: CGFloat = 1.28
    /// Duel portraits: height ÷ width of the arched tile.
    static let portraitAspect: CGFloat = 1.14
    /// Each portrait reaches this far over the mat's border: theirs down over the
    /// far one, yours up over the near one (Art, 2026-12-19: "mine should climb onto
    /// the table like the opponent's").
    private static let portraitOverlap: CGFloat = 22
    /// The portraits' distance from the screen edge. The painted frame hangs
    /// ~13 pt past the tile, so 14 put it on the edge (Art, 2026-12-20: "not
    /// pressed against the left edge").
    private static let duelEdge: CGFloat = 28
    /// Portrait to the column beside it. The painted frame hangs ~13 pt past the
    /// tile, so this leaves the bar's end cap some air.
    private static let sideGap: CGFloat = 26
    /// The HP bar and its Focus row take this share of the column beside a
    /// portrait and stop short of the screen's edge (Art, 2026-12-19: "the health
    /// bars a bit shorter, so it doesn't all stick together").
    private static let barShare: CGFloat = 0.86
    private static let hintHeight: CGFloat = 44   // two lines — the hint changes with the phase, the layout doesn't
    /// AUTO / FIGHT run the width of the screen under your portrait (Art, 2026-12-19).
    /// The painted frame hangs ~13 pt under the tile: this keeps your portrait's
    /// nameplate clear of the buttons (Art, 2026-12-20: "it sticks to the buttons").
    private static let controlsGap: CGFloat = LayoutConstants.spaceLG + LayoutConstants.spaceSM
    private static var controlsBlock: CGFloat { LayoutConstants.buttonHeightLG + controlsGap }
    /// Beside your portrait: HP bar (its rails — the forged caps hang over), Focus
    /// pips, the hint.
    private static var sideColumnHeight: CGFloat {
        ForgedHPBarStyle.hero.railBox + LayoutConstants.spaceSM + 14 + 6 + hintHeight
    }
    /// Beside a boss's portrait: HP with the enrage mark, its two powers
    /// (stacked), Focus pips and the round ribbon. Claims `portraitOverlap` too,
    /// as the rival's column does: without it ROUND lay on the boss's resting
    /// dice (QA 2026-12-21, B58).
    private static var bossColumnHeight: CGFloat {
        ForgedHPBarStyle.boss.railBox + 2 * 20 + LayoutConstants.spaceXS + 14 + 30
            + 5 * LayoutConstants.spaceSM + LayoutConstants.spaceXS + portraitOverlap
    }

    /// Beside a rival's portrait: HP bar, Focus pips and the round ribbons, which
    /// stack (ROUND over YOUR THROW) when they don't fit in a row. That column ran
    /// past the portrait onto the mat and hid the rival's dice under the ribbons
    /// (QA 2026-12-21, B10). The mat starts `portraitOverlap` above the zone's foot
    /// (only the portrait is meant to reach over it), so the column claims that too.
    private static var rivalColumnHeight: CGFloat {
        ForgedHPBarStyle.foe.railBox + 14 + 2 * 30
            + 5 * LayoutConstants.spaceSM + LayoutConstants.spaceXS + portraitOverlap
    }

    /// The zone at the top of the duel: their portrait, or the column beside it
    /// when that runs taller.
    private func topZone(tall: CGFloat) -> CGFloat {
        max(tall, boss != nil ? Self.bossColumnHeight : Self.rivalColumnHeight)
    }

    /// Portrait edge for the duel: what the screen-wide mat and the controls under
    /// it leave above and below, between 84 and min(150, 36 % of the width). Each
    /// zone is the taller of its portrait and the column beside it (yours always; a
    /// boss's too); both portraits reach over the mat.
    private func duelPortraitSize(_ size: CGSize) -> CGFloat {
        let mat = (size.width + 4) * Self.duelMatAspect
        let free = size.height - mat - 2 * LayoutConstants.spaceSM - Self.controlsBlock + 2 * Self.portraitOverlap
        let top: CGFloat = boss != nil ? Self.bossColumnHeight : Self.rivalColumnHeight
        let bottom = Self.sideColumnHeight
        let height: CGFloat
        if free / 2 >= max(top, bottom) {
            height = free / 2                         // both portraits outgrow their columns
        } else if top <= bottom, free - bottom >= top {
            height = min(free - bottom, bottom)       // the column sets the bottom zone
        } else if bottom <= top, free - top >= bottom {
            height = min(free - top, top)             // the boss's column sets the top zone
        } else {
            height = min(top, bottom)                 // both columns set the zones; the mat gives way
        }
        return max(84, min(150, size.width * 0.36, (height / Self.portraitAspect).rounded(.down)))
    }

    /// The duel: the 3D table fills the screen; their portrait and the round sit
    /// over the top on a dark fade, yours over the bottom with AUTO / FIGHT under
    /// it; the mat is framed edge to edge between them and both portraits reach
    /// over its border.
    @ViewBuilder
    private func duelTableScreen(_ geo: GeometryProxy) -> some View {
        let safe = geo.safeAreaInsets
        let edge = duelPortraitSize(geo.size)
        let tall = (edge * Self.portraitAspect).rounded()
        let upperZone = topZone(tall: tall)
        let lowerZone = max(tall, Self.sideColumnHeight)
        let lowerBlock = Self.controlsBlock + lowerZone
        let column = geo.size.width - Self.duelEdge - edge - Self.sideGap - LayoutConstants.spaceMS
        let barWidth = (column * Self.barShare).rounded()
        let insets = EdgeInsets(top: safe.top + LayoutConstants.spaceSM + upperZone - Self.portraitOverlap, leading: -2,
                                bottom: safe.bottom + LayoutConstants.spaceSM + lowerBlock - Self.portraitOverlap, trailing: -2)
        Group {
            if tableMounted {
                DiceTable3DView(vm: vm, hideEndCard: true, frameInsets: insets, fullBleed: true)
            } else {
                DarkFantasyTheme.bgAbyss
            }
        }
        .ignoresSafeArea()

        VStack(spacing: 0) {
            topShade(height: safe.top + LayoutConstants.spaceSM + upperZone + 26)
            Spacer(minLength: 0)
            // The near end of the mat, mirrored: darkest under the controls.
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 0.42),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.98), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: safe.bottom + LayoutConstants.spaceSM + lowerBlock + 26)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)

        VStack(spacing: 0) {
            enemyRow(edge: edge, barWidth: barWidth)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.leading, Self.duelEdge)
                .padding(.trailing, LayoutConstants.spaceMS)
            Spacer(minLength: 0)
            playerRow(edge: edge, zone: lowerZone, barWidth: barWidth)
                .padding(.leading, Self.duelEdge)
                .padding(.trailing, LayoutConstants.spaceMS)
            duelControls
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, Self.controlsGap)
                .padding(.bottom, LayoutConstants.spaceSM)
        }
    }

    /// The dark fade over the far end of the mat, behind their portrait. A boss
    /// stands in its own corner of the dungeon there instead (Art, 2026-12-16),
    /// darkened enough to read its column and faded out over the mat.
    @ViewBuilder
    private func topShade(height: CGFloat) -> some View {
        if let boss {
            BossLairBackdrop(dungeonId: bossDungeonId, bossIndex: boss.id,
                             embers: bossEnraged ? DarkFantasyTheme.danger : DarkFantasyTheme.diceForgeGoldLight)
                .frame(height: height)
                .overlay(
                    LinearGradient(
                        stops: [
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.6), location: 0),
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.35), location: 0.45),
                            .init(color: DarkFantasyTheme.bgAbyss.opacity(0.85), location: 0.85),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.8),
                            .init(color: .clear, location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                }
                .clipped()
        } else {
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.98), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 0.58),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: height)
        }
    }

    /// Their portrait; beside it HP, Focus and the round. A boss's HP carries
    /// the mark where it enrages, with its two powers under it. The bar and the
    /// Focus row are `barWidth` wide; the powers and the ribbons take the column.
    private func enemyRow(edge: CGFloat, barWidth: CGFloat) -> some View {
        HStack(alignment: .top, spacing: Self.sideGap) {
            duelPortrait(.enemy, edge: edge)
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                if boss != nil {
                    bossHPBar
                        .frame(width: barWidth)
                    bossPowers
                } else {
                    sideHPBar(.enemy)
                        .frame(width: barWidth)
                }
                fighterName(.enemy)
                    .frame(width: barWidth, alignment: .leading)
                focusAndSeals(.enemy)
                    .frame(width: barWidth)
                duelRoundRibbons
                    .padding(.top, LayoutConstants.spaceXS)
            }
            .padding(.top, LayoutConstants.spaceSM)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The boss's HP beside its portrait: the skull-capped forged bar, its iron fang
    /// where it enrages; past it the skull roars and the frame pulses.
    private var bossHPBar: some View {
        ForgedHPBar(
            current: vm.enemyHp,
            maximum: vm.enemyMaxHp,
            style: .boss,
            effects: HPBarEffects(dice: vm.match?.o, enrageAt: bossPhase2, enraged: bossEnraged),
            hugsRails: true
        )
    }

    /// Its powers: it shows its next strike; low on HP it strikes twice.
    /// In a row when they fit beside the portrait, else stacked.
    private var bossPowers: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: LayoutConstants.spaceXS) { bossPowerChips }
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) { bossPowerChips }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Shows its next strike. \(bossEnraged ? "Enraged: strikes twice." : "Strikes twice at low health.")"))
    }

    @ViewBuilder
    private var bossPowerChips: some View {
        bossPower(icon: "eye.fill", text: "Shows Next Strike", tint: DarkFantasyTheme.rarityEpic, active: false)
        bossPower(icon: "flame.fill", text: enrageText, tint: DarkFantasyTheme.danger, active: bossEnraged)
    }

    /// Your portrait, its top over the mat's near border like theirs over the far
    /// one; beside it, down to its foot, HP, Focus and the hint.
    private func playerRow(edge: CGFloat, zone: CGFloat, barWidth: CGFloat) -> some View {
        HStack(alignment: .top, spacing: Self.sideGap) {
            duelPortrait(.player, edge: edge)
            VStack(alignment: .leading, spacing: 0) {
                sideHPBar(.player)
                    .frame(width: barWidth)
                fighterName(.player)
                    .frame(width: barWidth, alignment: .leading)
                    .padding(.top, LayoutConstants.spaceXS)
                focusAndSeals(.player)
                    .frame(width: barWidth)
                    .padding(.top, LayoutConstants.spaceXS)
                // 16 pt, our floor; only a rune's long line shrinks, to 14 at most,
                // so it is never cut sooner than it was at 14.
                Text(vm.hint)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                    .lineLimit(2)
                    .minimumScaleFactor(0.875)
                    .frame(maxWidth: .infinity, minHeight: Self.hintHeight, maxHeight: Self.hintHeight, alignment: .topLeading)
                    .padding(.top, 6)
                    .animation(.easeInOut(duration: 0.2), value: vm.hint)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: zone)
    }

    /// AUTO and FIGHT across the screen under your portrait (Art, 2026-12-19: "the
    /// fight controls the full width of the screen").
    private var duelControls: some View {
        HStack(spacing: LayoutConstants.spaceSM + 2) {
            if vm.settlesInBackground { leaveButton }
            autoIconButton
            DiceFightButton(
                remainingFraction: vm.windowSeconds > 0 ? vm.timeRemaining / vm.windowSeconds : 0,
                isCritical: vm.phase.isDeciding && vm.timeRemaining <= 2,
                enabled: vm.phase.isDeciding,
                action: { vm.fight() }
            )
        }
    }

    /// An arched duel portrait with the strike effects over it; publishes its frame
    /// so the dice know where to fly.
    private func duelPortrait(_ side: DuelSide, edge: CGFloat) -> some View {
        let player = side == .player
        let bossHere = player ? nil : boss
        return DuelFighterCard(
            side: side,
            profile: player ? vm.attackerProfile : vm.defenderProfile,
            currentHp: player ? vm.playerHp : vm.enemyHp,
            maxHp: player ? vm.playerMaxHp : vm.enemyMaxHp,
            slideX: player ? vm.playerSlideX : vm.enemySlideX,
            flash: player ? vm.playerFlash : vm.enemyFlash,
            popups: vm.damagePopups.filter { $0.onDefender != player },
            tileSizeOverride: edge,
            nameInside: true,
            nameAside: true,
            arched: true,
            tileAspect: Self.portraitAspect,
            showsHPBar: false,
            shakeTrigger: vm.portraitShakes[side] ?? 0,
            subtitleOverride: bossHere.map { "BOSS · LV \($0.level)" }
        )
        // An enraged boss burns red around its arch.
        .shadow(color: DarkFantasyTheme.danger.opacity(bossHere != nil && bossEnraged ? 0.75 : 0), radius: 14)
        .frame(width: edge)
        // Hidden until the curtain's card lands on it (it stays laid out, so
        // the card knows where to fly).
        .opacity(vm.portraitsLanded ? 1 : 0)
        // A blow's number may spill past the tile's leading edge only as far as the
        // screen allows (the portraits sit at its edge); wider, it grows inward.
        .overlay { DiceStrikeFXOverlay(vm: vm, side: side, width: edge, leadingRoom: Self.duelEdge - 4) }
        .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
            [FighterAnchorKey.Entry(side: side, bounds: $0)]
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { vm.portraitFrames[side] = $0 }
        .zIndex(1)
    }

    /// The fighter's name and class under their HP bar (the portrait keeps
    /// only the level, on a stud, so the face shows whole).
    private func fighterName(_ side: DuelSide) -> some View {
        let player = side == .player
        let profile = player ? vm.attackerProfile : vm.defenderProfile
        let subtitle = (player ? nil : boss).map { _ in "Boss" } ?? profile?.characterClass.displayName
        return HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
            Text(profile?.name ?? "…")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(player ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textDanger)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let subtitle {
                Text(subtitle)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.leading, (player ? ForgedHPBarStyle.hero : .foe).art.window.leading - LayoutConstants.spaceXS)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
    }

    /// HP beside a duel portrait: your forged bar (the heart) or theirs (the
    /// spearhead), with what the fight is doing to that side.
    private func sideHPBar(_ side: DuelSide) -> some View {
        let player = side == .player
        return ForgedHPBar(
            current: player ? vm.playerHp : vm.enemyHp,
            maximum: player ? vm.playerMaxHp : vm.enemyMaxHp,
            style: player ? .hero : .foe,
            effects: HPBarEffects(dice: player ? vm.match?.p : vm.match?.o),
            hugsRails: true
        )
    }

    /// Focus pips under the bar's window, the side's effect seals at its far end.
    /// The seals overlay the row, so one appearing never moves the column.
    private func focusAndSeals(_ side: DuelSide) -> some View {
        let player = side == .player
        // Right under a bar, the pips start where its window does (clear of the
        // end cap); a boss's sit under its power chips, flush left.
        let indent = !player && boss != nil
            ? 0 : (player ? ForgedHPBarStyle.hero : .foe).art.window.leading - LayoutConstants.spaceXS
        return FocusPipsView(focus: player ? vm.playerFocus : vm.enemyFocus, max: vm.focusMax)
            .padding(.leading, indent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .trailing) {
                HPStatusBadges(effects: HPBarEffects(dice: player ? vm.match?.p : vm.match?.o))
            }
    }

    /// ROUND · FATIGUE · the phase, in a row when they fit beside their portrait, else stacked.
    /// When the row does not fit, YOUR THROW drops before the ribbons stack:
    /// the FLICK ribbon at your dice already says it, and a stack ran down onto
    /// the mat over the rival's resting dice (QA 2026-12-21, B10 in the Descent).
    private var duelRoundRibbons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: LayoutConstants.spaceSM) { roundRibbonList(phase: true) }
            if vm.awaitingThrow {
                HStack(spacing: LayoutConstants.spaceSM) { roundRibbonList(phase: false) }
            }
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) { roundRibbonList(phase: true) }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func roundRibbonList(phase: Bool) -> some View {
        DiceForgedRibbon(text: "ROUND \(min(vm.round, vm.maxRounds))", textColor: DarkFantasyTheme.gold)
        if let fatigue = vm.fatigueLabel {
            DiceForgedRibbon(text: "FATIGUE \(fatigue)", textColor: DarkFantasyTheme.danger)
        }
        if let next = nextStrike {
            // In YOUR MOVE's place while you decide: hung over the table it slid
            // under that ribbon (audit 2026-12-23, L1). Violet like the "shows
            // next strike" power it belongs to; the lit FIGHT says whose move it is.
            DiceForgedRibbon(text: "Next: \(next)", textColor: DarkFantasyTheme.btnPurpleBright)
        } else if phase, !phaseLabel.isEmpty {
            DiceForgedRibbon(text: phaseLabel)
        }
    }

    /// Where the boss strikes next round, while the player can still act on it.
    private var nextStrike: String? {
        guard case .decide = vm.phase, !vm.hasActed, !vm.awaitingThrow,
              let next = vm.match?.bossNext else { return nil }
        return DiceZone.of(face: next).label
    }

    /// Leave the duel (arena only): it is lost — asks first.
    private var leaveButton: some View {
        Button { confirmLeave = true } label: {
            Image("icon-losses")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG + 4, height: LayoutConstants.iconLG + 4)
        }
        .buttonStyle(.combatToggle(isActive: false, height: LayoutConstants.buttonHeightLG))
        .frame(width: LayoutConstants.buttonHeightLG)
        .disabled(!vm.canForfeit)
        .opacity(vm.canForfeit ? 1 : 0.45)
        .accessibilityLabel("Leave the fight")
        .accessibilityHint("Counts as a defeat")
    }

    /// AUTO as an icon: a die in a turning arrow, square beside FIGHT.
    private var autoIconButton: some View {
        Button { vm.toggleAuto() } label: {
            DiceAutoIcon(active: vm.autoMode)
        }
        .buttonStyle(.combatToggle(isActive: vm.autoMode, height: LayoutConstants.buttonHeightLG))
        .frame(width: LayoutConstants.buttonHeightLG)
        .accessibilityLabel("Auto battle")
        .accessibilityValue(vm.autoMode ? "On" : "Off")
    }

    // MARK: - Header

    private func duelHeader(compact: Bool, portrait: CGFloat? = nil, nameInside: Bool = false) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
            VStack(spacing: LayoutConstants.spaceXS) {
                DuelFighterCard(
                    side: .player,
                    profile: vm.attackerProfile,
                    currentHp: vm.playerHp,
                    maxHp: vm.playerMaxHp,
                    slideX: vm.playerSlideX,
                    flash: vm.playerFlash,
                    popups: vm.damagePopups.filter { !$0.onDefender },
                    compact: compact && portrait == nil,
                    tileSizeOverride: portrait,
                    nameInside: nameInside
                )
                .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
                    [FighterAnchorKey.Entry(side: .player, bounds: $0)]
                }
                FocusPipsView(focus: vm.playerFocus, max: vm.focusMax)
            }
            .frame(maxWidth: .infinity, alignment: .top)

            VStack(spacing: LayoutConstants.spaceXS) {
                DuelFighterCard(
                    side: .enemy,
                    profile: vm.defenderProfile,
                    currentHp: vm.enemyHp,
                    maxHp: vm.enemyMaxHp,
                    slideX: vm.enemySlideX,
                    flash: vm.enemyFlash,
                    popups: vm.damagePopups.filter { $0.onDefender },
                    compact: compact && portrait == nil,
                    tileSizeOverride: portrait,
                    nameInside: nameInside
                )
                .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
                    [FighterAnchorKey.Entry(side: .enemy, bounds: $0)]
                }
                FocusPipsView(focus: vm.enemyFocus, max: vm.focusMax)
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    // MARK: - Boss header (dungeon boss fights)

    static let playerStripHeight: CGFloat = 56

    /// Stage height for the boss: whatever the dice can spare at their
    /// target size, between a small-phone floor and a large-phone ceiling.
    private func bossStageHeight(_ size: CGSize) -> CGFloat {
        let chrome: CGFloat = 24 + 40 + 56 + 5 * LayoutConstants.spaceMS + 2 * LayoutConstants.spaceSM
        let dice: CGFloat = 104 + 2 * 96
        let spare = size.height - chrome - dice - Self.playerStripHeight - LayoutConstants.spaceSM
        return max(130, min(240, spare))
    }

    /// Reduce Motion only: the boss, full height and facing left, over a long
    /// souls-style HP bar. The player's slim strip sits at the bottom, by the
    /// controls. Hit flash, damage popups and lunges use the same VM state as
    /// the duel header.
    private func bossHeader(_ boss: BossInfo, stageHeight: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            BossStageArt(boss: boss, mirrored: true,
                         light: bossEnraged ? DarkFantasyTheme.danger : DarkFantasyTheme.gold,
                         hitFlash: vm.enemyFlash)
                .bossIdle()
                .offset(x: vm.enemySlideX)
                .overlay(alignment: .top) {
                    ZStack {
                        ForEach(vm.damagePopups.filter { $0.onDefender }) { popup in
                            DamagePopupBubble(popup: popup)
                        }
                    }
                    .padding(.top, stageHeight * 0.2)
                    .allowsHitTesting(false)
                }
                .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
                    [FighterAnchorKey.Entry(side: .enemy, bounds: $0)]
                }

            bossNameplate(boss)
        }
        .frame(height: stageHeight)
        .frame(maxWidth: .infinity)
        // Its own corner of the dungeon behind it (Art, 2026-12-16).
        .background(alignment: .bottom) {
            // Taller than the stage so the lair runs up under the status bar.
            BossLairBackdrop(dungeonId: bossDungeonId, bossIndex: boss.id,
                             embers: bossEnraged ? DarkFantasyTheme.danger : DarkFantasyTheme.diceForgeGoldLight)
                .frame(height: stageHeight + Self.lairOverhang)
        }
    }

    private func bossNameplate(_ boss: BossInfo) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                Text(boss.name)
                    .font(DarkFantasyTheme.cardTitle)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("LV \(boss.level)")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer(minLength: LayoutConstants.spaceXS)
                Text("\(vm.enemyHp) / \(vm.enemyMaxHp)")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            ForgedHPBar(
                current: vm.enemyHp,
                maximum: vm.enemyMaxHp,
                style: .boss,
                effects: HPBarEffects(dice: vm.match?.o, enrageAt: bossPhase2, enraged: bossEnraged),
                showsNumber: false
            )

            HStack(spacing: LayoutConstants.spaceXS) {
                bossPower(icon: "eye.fill", text: "Shows Next Strike", tint: DarkFantasyTheme.rarityEpic, active: false)
                bossPower(icon: "flame.fill", text: enrageText, tint: DarkFantasyTheme.danger, active: bossEnraged)
                Spacer(minLength: 0)
                FocusPipsView(focus: vm.enemyFocus, max: vm.focusMax)
            }
        }
        .padding(.top, LayoutConstants.spaceLG)
        .background(
            LinearGradient(
                colors: [.clear, DarkFantasyTheme.bgPrimary.opacity(0.9), DarkFantasyTheme.bgPrimary],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(boss.name), level \(boss.level), \(vm.enemyHp) of \(vm.enemyMaxHp) HP. Shows its next strike. \(bossEnraged ? "Enraged: strikes twice." : "Strikes twice at low health.")"))
    }

    /// The enrage power: the threshold until it fires, then what it does.
    private var enrageText: String {
        if bossEnraged { return "ENRAGED · +1 STRIKE" }
        if let t = bossPhase2 { return "AT \(Int((t * 100).rounded()))%: +1 STRIKE" }
        return "LOW HP: +1 STRIKE"
    }

    /// A boss power, named in the header and matched by a glow on its dice.
    private func bossPower(icon: String, text: String, tint: Color, active: Bool) -> some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image(systemName: icon)
                .font(DarkFantasyTheme.badge)
                .foregroundStyle(active ? DarkFantasyTheme.textPrimary : tint)
            Text(text)
                .font(DarkFantasyTheme.badge)
                .tracking(0.6)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, LayoutConstants.spaceXS + 2)
        .padding(.vertical, 3)
        .background(Capsule().fill(tint.opacity(active ? 0.85 : 0.22)))
        .overlay(Capsule().stroke(tint.opacity(0.7), lineWidth: 1))
    }

    private var playerStrip: some View {
        let profile = vm.attackerProfile
        return HStack(spacing: LayoutConstants.spaceSM) {
            ZStack {
                DarkFantasyTheme.bgSecondary
                if let profile {
                    AvatarImageView(
                        skinKey: profile.avatar,
                        characterClass: profile.characterClass,
                        size: 44,
                        deterministicSeed: profile.id
                    )
                }
                DarkFantasyTheme.danger
                    .opacity(vm.playerFlash ? 0.35 : 0)
                    .allowsHitTesting(false)
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .stroke(DarkFantasyTheme.gold, lineWidth: 2)
            )
            .overlay(alignment: .top) {
                ZStack {
                    ForEach(vm.damagePopups.filter { !$0.onDefender }) { popup in
                        DamagePopupBubble(popup: popup)
                    }
                }
                .allowsHitTesting(false)
            }
            .offset(x: vm.playerSlideX)
            .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
                [FighterAnchorKey.Entry(side: .player, bounds: $0)]
            }

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(profile?.name ?? "You")
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let level = profile?.level {
                        Text("· Lv \(level)")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                    }
                }
                HPBarView(
                    currentHp: vm.playerHp,
                    maxHp: vm.playerMaxHp,
                    size: .compact,
                    showTextInside: true,
                    pulseOnCritical: true
                )
            }

            FocusPipsView(focus: vm.playerFocus, max: vm.focusMax)
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(height: Self.playerStripHeight)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.bgSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
    }

    private var roundStrip: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            DiceForgedRibbon(text: "ROUND \(min(vm.round, vm.maxRounds))", textColor: DarkFantasyTheme.gold)
            if let fatigue = vm.fatigueLabel {
                DiceForgedRibbon(text: "FATIGUE \(fatigue)", textColor: DarkFantasyTheme.danger)
            }
            Spacer(minLength: LayoutConstants.spaceSM)
            if !phaseLabel.isEmpty {
                DiceForgedRibbon(text: phaseLabel)
            }
        }
        .frame(height: 30)
        .allowsHitTesting(false)
    }

    private var phaseLabel: String {
        if vm.awaitingThrow { return "YOUR THROW" }
        switch vm.phase {
        case .intro: return "ROLLING…"
        case .decide: return vm.hasActed ? "LOCKED IN" : "YOUR MOVE"
        case .busy: return "CLASH"
        case .ending, .completing, .finished: return vm.endWon == true ? "Victory" : "Defeat"
        default: return ""
        }
    }

    private var hintLine: some View {
        Text(vm.hint)
            .font(DarkFantasyTheme.uiLabel)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: 36)
            .animation(.easeInOut(duration: 0.2), value: vm.hint)
    }

    private var bottomBar: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Button { vm.toggleAuto() } label: {
                Text("Auto")
                    .frame(minWidth: 72)
            }
            .buttonStyle(.combatToggle(isActive: vm.autoMode))
            .accessibilityLabel("Auto battle")
            .accessibilityValue(vm.autoMode ? "On" : "Off")

            DiceFightButton(
                remainingFraction: vm.windowSeconds > 0 ? vm.timeRemaining / vm.windowSeconds : 0,
                isCritical: vm.phase.isDeciding && vm.timeRemaining <= 2,
                enabled: vm.phase.isDeciding,
                action: { vm.fight() }
            )
        }
    }

    // MARK: - Anchors / phase

    private func publishAnchors(_ entries: [FighterAnchorKey.Entry], proxy: GeometryProxy) {
        let screen = proxy.size
        guard screen.width > 0, screen.height > 0 else { return }
        for entry in entries {
            let rect = proxy[entry.bounds]
            let p = CGPoint(x: rect.midX / screen.width, y: (rect.minY + rect.height * 0.30) / screen.height)
            switch entry.side {
            case .player: vm.playerAvatarPos = p
            case .enemy: vm.enemyAvatarPos = p
            }
        }
    }

    private func phaseKey(_ p: DiceBattleViewModel.Phase) -> String {
        switch p {
        case .intro: return "intro"
        case .decide: return "decide"
        case .busy: return "busy"
        case .ending: return "ending"
        case .completing: return "completing"
        case .finished(let id): return "finished:\(id)"
        case .unavailable: return "unavailable"
        case .error(let m): return "error:\(m)"
        }
    }
}

// MARK: - Dice table (two lanes)

struct DiceTableView: View {
    @Bindable var vm: DiceBattleViewModel
    let dieSize: CGFloat
    /// The boss kill overlay takes over the victory beat in dungeon fights.
    var hideEndCard: Bool = false

    var body: some View {
        ZStack {
            HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                lane(mine: true)
                lane(mine: false)
            }
            .padding(.vertical, LayoutConstants.spaceSM)
            .padding(.horizontal, LayoutConstants.spaceSM)

            if !hideEndCard {
                if case .ending = vm.phase { DiceEndCard(vm: vm) }
                if case .completing = vm.phase { DiceEndCard(vm: vm) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.cardRadius
            )
        )
        .innerBorder(cornerRadius: LayoutConstants.cardRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .cornerBrackets(color: DarkFantasyTheme.gold.opacity(0.3), length: 14, thickness: 1.5)
        .compositingGroup()
    }

    @ViewBuilder
    private func lane(mine: Bool) -> some View {
        let active = vm.activeLane == (mine ? .player : .enemy)
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(mine ? "YOUR STRIKE" : "ENEMY STRIKE")
                    .font(DarkFantasyTheme.badge)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if vm.match != nil, vm.playerStrikesFirst == mine {
                    Text("1ST")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .badgeCapsule(color: DarkFantasyTheme.gold)
                }
            }
            .frame(height: 22)

            if mine {
                caption("THEIR GUARD")
                die(.od, kind: .guardDie, mine: false)
                chipRow(vm.chipP, arrowUp: true)
                die(.pa, kind: .attack, mine: true)
                caption("YOUR ATTACK")
            } else {
                HStack(spacing: LayoutConstants.spaceXS) {
                    caption("THEIR ATTACK")
                    if let next = vm.match?.bossNext {
                        Text("NEXT: \(DiceZone.of(face: next).label.uppercased())")
                            .font(DarkFantasyTheme.badge)
                            .foregroundStyle(DarkFantasyTheme.danger)
                    }
                }
                ZStack(alignment: .bottomTrailing) {
                    die(.oa, kind: .attack, mine: false)
                    if vm.face(.oa2) != nil {
                        DiceDieView(kind: .attack, face: vm.face(.oa2), runeAsset: vm.runeAsset(.oa2),
                                    size: dieSize * 0.5, tumbling: vm.tumbling.contains(.oa2),
                                    runePulse: vm.pulses[.oa2] ?? 0, faceRunes: vm.faceRunes(.oa2),
                                    look: vm.diceLook(.oa2))
                            .offset(x: dieSize * 0.32, y: dieSize * 0.1)
                            .offset(y: vm.lunging == .oa2 ? dieSize * 0.25 : 0)
                            .animation(.easeInOut(duration: 0.2), value: vm.lunging)
                    }
                }
                chipRow(vm.chipO, arrowUp: false)
                die(.pd, kind: .guardDie, mine: true)
                caption("YOUR GUARD")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LayoutConstants.spaceXS)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(DarkFantasyTheme.gold.opacity(active ? 0.06 : 0))
        )
        .animation(.easeInOut(duration: 0.2), value: active)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.badge)
            .tracking(1.5)
            .foregroundStyle(DarkFantasyTheme.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    @ViewBuilder
    private func die(_ slot: DiceBattleViewModel.Slot, kind: DiceKind, mine: Bool) -> some View {
        let m = vm.match
        let side = slot == .pa || slot == .pd ? m?.p : m?.o
        let isGuard = kind == .guardDie
        let view = DiceDieView(
            kind: kind,
            face: vm.face(slot),
            runeAsset: vm.runeAsset(slot),
            size: dieSize,
            tumbling: vm.tumbling.contains(slot),
            runePulse: vm.pulses[slot] ?? 0,
            opened: isGuard && (side?.opened ?? false),
            frozen: !isGuard && (side?.frozen ?? false),
            stunned: !isGuard && (side?.stunned ?? false),
            highlighted: mine && vm.canAct,
            faceRunes: vm.faceRunes(slot),
            look: vm.diceLook(slot)
        )
        .overlay {
            if vm.changed.contains(slot) {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                    .stroke(DarkFantasyTheme.goldBright, lineWidth: 2)
                    .padding(-5)
                    .allowsHitTesting(false)
            }
        }
        .offset(y: lungeOffset(slot))
        .animation(.easeInOut(duration: 0.2), value: vm.lunging)

        if mine {
            Button { vm.tapDie(kind) } label: { view }
                .buttonStyle(.plain)
                .disabled(!vm.phase.isDeciding)
                .accessibilityHint(Text("Spend Focus to change this die"))
        } else {
            view
        }
    }

    private func lungeOffset(_ slot: DiceBattleViewModel.Slot) -> CGFloat {
        guard vm.lunging == slot else { return 0 }
        return slot == .pa ? -dieSize * 0.35 : dieSize * 0.35
    }

    private func chipRow(_ chip: DiceBattleViewModel.Chip, arrowUp: Bool) -> some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Image(arrowUp ? "ui-arrow-up" : "ui-arrow-down")
                .resizable()
                .scaledToFit()
                .frame(width: 12, height: 12)
                .opacity(0.6)
            DiceChipView(chip: chip)
        }
        .frame(minHeight: 44)
    }
}

/// VICTORY / DEFEAT over the dice table (2D lanes and 3D table).
struct DiceEndCard: View {
    @Bindable var vm: DiceBattleViewModel

    var body: some View {
        let won = vm.endWon == true
        return ZStack {
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.86))
            VStack(spacing: LayoutConstants.spaceSM) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image("dice-showcase-attack")
                        .resizable().scaledToFit()
                        .frame(width: 84, height: 84)
                        .rotationEffect(.degrees(-8))
                    Image("dice-showcase-guard")
                        .resizable().scaledToFit()
                        .frame(width: 84, height: 84)
                        .rotationEffect(.degrees(7))
                        .offset(y: 6)
                }
                Text(won ? "Victory" : "Defeat")
                    .font(DarkFantasyTheme.cinematicTitle)
                    .tracking(0.5)
                    .foregroundStyle(won ? DarkFantasyTheme.goldBright : DarkFantasyTheme.danger)
                Text("\(min(vm.round, vm.maxRounds)) rounds · dealt \(vm.stats.dealt) · took \(vm.stats.taken)")
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                if case .completing = vm.phase {
                    Text("Counting the Spoils…")
                        .font(DarkFantasyTheme.badge)
                        .tracking(2)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
            }
        }
        .transition(.opacity)
    }
}

// MARK: - Small pieces

struct FocusPipsView: View {
    let focus: Int
    let max: Int

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            ForEach(0..<Swift.max(1, max), id: \.self) { i in
                Rectangle()
                    .fill(i < focus ? DarkFantasyTheme.goldBright : DarkFantasyTheme.borderMedium)
                    .frame(width: 9, height: 9)
                    .rotationEffect(.degrees(45))
                    .shadow(color: i < focus ? DarkFantasyTheme.gold.opacity(0.6) : .clear, radius: 3)
            }
        }
        .frame(height: 14)
        .animation(.easeOut(duration: 0.2), value: focus)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Focus \(focus) of \(max)"))
    }
}

struct DiceFightButton: View {
    let remainingFraction: Double
    let isCritical: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Fight")
                .font(DarkFantasyTheme.buttonLabel)
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.buttonHeightLG)
        }
        .buttonStyle(.primary(enabled: enabled))
        .disabled(!enabled)
        .guideAnchor(GuideAnchorID.battleFight)
        .overlay(alignment: .bottom) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(Color.black.opacity(0.25))
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(isCritical ? DarkFantasyTheme.danger : DarkFantasyTheme.gold.opacity(0.9))
                        .frame(width: geo.size.width * max(0, min(1, remainingFraction)))
                        .animation(.linear(duration: 0.1), value: remainingFraction)
                }
                .frame(height: 4)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .padding(.horizontal, LayoutConstants.spaceSM)
            .padding(.bottom, LayoutConstants.spaceXS)
            .allowsHitTesting(false)
            .opacity(enabled ? 1 : 0)
        }
        .accessibilityLabel(Text("Fight"))
    }
}

/// Short centered slam for OMEN — fades itself out.
struct DiceBannerView: View {
    let banner: DiceBattleViewModel.Banner
    let onDone: () -> Void
    @State private var shown = false

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text(banner.title)
                .font(DarkFantasyTheme.combatCallout)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            if let sub = banner.subtitle {
                Text(sub.uppercased())
                    .font(DarkFantasyTheme.badge)
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
            }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 12)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.2)) { shown = true }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.1))
                withAnimation(.easeIn(duration: 0.3)) { shown = false }
                try? await Task.sleep(for: .seconds(0.3))
                onDone()
            }
        }
    }
}

// The die sheet (reroll / set face) lives in DiceActionSheet.swift.

// The killing blow on a dungeon boss lives in BossShatterOverlay.swift.


extension DiceBattleView {
    /// Arena duels get the battle track, dungeon fights the dungeon's, bosses theirs.
    static func ambientZone(for type: InteractiveOpponentType) -> AmbientZone {
        switch type {
        case .pvp, .bot: return .arenaFight
        case .dungeonBoss: return .dungeonBoss
        case .descent: return .dungeonDeep
        case .dungeonRush: return .dungeon
        }
    }
}
