//
//  DiceBattleView.swift
//  Hexbound
//
//  Dice combat — battle screen (prototype "Hexbound Dice Duel").
//  Top: the same YOU / ENEMY duel header (portraits, hit flash, HP) as the
//  interactive screen. Below, no scrolling: two lanes —
//    YOUR STRIKE   their guard die · result chip · your attack die
//    ENEMY STRIKE  their attack die · result chip · your guard die
//  then a one-line hint and AUTO / FIGHT. Once the dice lie, the choice modal
//  (`DiceChoiceModal`) opens over them: where you strike, what you guard.
//
//  3D table (DICE_3D_THROW.md): unless Reduce Motion is on, the lanes are a
//  RealityKit table (DiceTable3DView) the player throws the dice onto. In a
//  duel it fills the screen, Hearthstone style (Art, 2026-12-11/14): their
//  portrait top-left, yours bottom-left, each reaching over the mat's border
//  (yours too since 2026-12-19) with the name, Focus crystals, statuses and the
//  HP bar beside it, top to bottom (2026-12-23); the round ribbon sits under
//  theirs, and AUTO / FIGHT run the width of the screen under it all. The mat runs edge to edge between the two and the
//  portraits take the height it leaves. Strikes fly from the dice into the
//  portraits.
//  Boss fights use the same layout (Art, 2026-12-17: "the boss on top, the
//  hero at the bottom, like the arena"): the boss's portrait over its lair,
//  its next strike and its rage among the statuses beside it.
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
    /// Makes the end of the fight ready while there is time for it.
    @State private var forge = DuelFinaleForge()

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(vm: DiceBattleViewModel, onFinished: ((DiceBattleViewModel.Phase) -> Void)? = nil) {
        _vm = Bindable(wrappedValue: vm)
        self.onFinished = onFinished
        _tableMounted = State(initialValue: !vm.opensWithCurtain)
    }

    /// Dungeon boss fights put the boss on a stage instead of the duel
    /// header: full-body art, a long HP bar, the player as a slim strip.
    private var boss: BossInfo? {
        guard vm.opponentType.isBoss, let name = vm.defenderProfile?.name else { return nil }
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

    /// A felled boss's finale: his card and his pit (`BossShatterOverlay.swift`).
    private func bossFinale(_ finale: DiceBattleViewModel.Finale) -> BossFinale? {
        guard finale.won, vm.opponentType.isBoss, let boss else { return nil }
        return BossFinale(
            boss: boss,
            dungeonId: bossDungeonId,
            counting: vm.phase == .completing
        )
    }

    private func finaleCard(of side: DuelSide) -> DuelFinaleCard? {
        guard let loser = side == .player ? vm.attackerProfile : vm.defenderProfile else { return nil }
        let isBoss = side == .enemy && vm.opponentType.isBoss && boss != nil
        return DuelFinaleCard(loser: loser, side: side, boss: isBoss ? boss : nil, dungeonId: isBoss ? bossDungeonId : nil)
    }

    /// Behind the shut curtain: what the end needs whoever falls (`DuelFinaleForge`), one thing at a time.
    /// The curtain waits for it: parted, it would show every one of these stops.
    private func readyEnd(on screen: CGSize) async {
        guard vm.match != nil, screen.width > 0 else { return }
        for side in [DuelSide.enemy, .player] {
            await PerfTrace.waitForCalmMainThread(maxWait: 0.1)
            guard !Task.isCancelled, vm.finale == nil else { return }
            if let card = finaleCard(of: side) { forge.image(of: card, on: screen, cache: cache) }
        }
        await PerfTrace.waitForCalmMainThread(maxWait: 0.1)
        guard !Task.isCancelled else { return }
        forge.prepareScene(on: screen)
        await DiceMaterials.ready()
        forge.isReady = true
        await DuelBlastFire.warmUp()
    }

    private func cutCard(on screen: CGSize) {
        guard let side = vm.falling, let card = finaleCard(of: side) else { return }
        let winner = side == .player ? vm.defenderProfile : vm.attackerProfile
        forge.pieces(of: card, at: DuelFinaleOverlay.cardCenter(on: screen), on: screen,
                     element: DuelElement(winner: winner?.characterClass), cache: cache)
    }

    var body: some View {
        #if DEBUG
        let _ = BodyCount.add("fight")
        #endif
        // No VICTORY/DEFEAT card inside the fight: the result screen comes
        // right after and says it again — "first I lost, then a modal says I
        // lost" (Art, 2026-12-16).
        GeometryReader { geo in
            let compact = geo.size.height < 760
            let stageHeight = bossStageHeight(geo.size)
            ZStack(alignment: .top) {
                DarkFantasyTheme.bgPrimary.ignoresSafeArea()

                if vm.lairDuel {
                    // A guardian with a room of her own: no table, no portraits.
                    LairDuelView(vm: vm, onUnavailable: { vm.lairDuel = false })
                } else if vm.prefers3DTable {
                    duelTableScreen(geo)
                } else {
                    // Reduce Motion: flat lanes. A boss still stands on top
                    // and the hero sits at the bottom, by the controls.
                    VStack(spacing: compact ? LayoutConstants.spaceSM : LayoutConstants.spaceMS) {
                        if let boss {
                            bossHeader(boss, stageHeight: stageHeight)
                        } else {
                            duelHeader(compact: compact)
                                .overlay(alignment: .bottomLeading) { laneCry(.player) }
                                .overlay(alignment: .bottomTrailing) { laneCry(.enemy) }
                                .zIndex(1)
                        }
                        if vm.choosing {
                            // The same choice as over the 3D table, in the lanes' place.
                            DiceChoiceModal(vm: vm)
                        } else {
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
                                    .overlay(alignment: .topLeading) { laneCry(.player) }
                            }
                            hintLine
                        }
                        bottomBar
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.vertical, LayoutConstants.spaceSM)
                    .animation(.easeOut(duration: MotionConstants.choiceFade), value: vm.choosing)
                }

                // Only while the first answer is overdue: the fight opens on the
                // VS slam and dice the player can already pick up.
                DuelPart {
                    if vm.showsConnecting {
                        ConnectingPillStrip(label: tr("Connecting · rolling the dice", "Соединяемся · кости катятся"))
                            .padding(.top, LayoutConstants.spaceMD)
                            .transition(.opacity)
                            .allowsHitTesting(false)
                    }
                }

                // The opening on stage (Art, 2026-12-20): the curtain with both
                // hero cards parts on the table, the cards fly into the portraits.
                // The 2D lanes have no portraits to fly to: the VS slam stays.
                if vm.versusBeat {
                    if vm.prefers3DTable {
                        DuelCurtainIntro(
                            player: vm.attackerProfile,
                            enemy: vm.defenderProfile,
                            race: vm.curtainRace,
                            isShut: vm.shutCurtain != nil,
                            stageReady: { vm.table?.isStaged == true && (forge.isReady || vm.match == nil || vm.lairDuel) },
                            holds: { vm.curtainHolds },
                            arrived: { vm.defenderProfile },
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

                // A live duel waits for the rival in the hall, over the shut curtain: the
                // cellar, He Who Remembers behind its wall, Ready from both (`LiveDuelHall`).
                // When the hall goes the curtain is there, and parts.
                if vm.showsHall {
                    LiveDuelHall(vm: vm)
                        .transition(.opacity)
                        .zIndex(16)
                }

                if vm.prefers3DTable, !vm.lairDuel {
                    GeometryReader { screen in
                        DuelPart {
                            Color.clear
                                .task(id: vm.match != nil) { await readyEnd(on: screen.size) }
                                .task(id: vm.falling) { cutCard(on: screen.size) }
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }

                // The rotten greens fly over the cards; a tomato stays until the next throw.
                DuelPart {
                    if let stands = vm.stands, !stands.shots.isEmpty {
                        DuelStandsShots(stands: stands, frame: { vm.portraitFrames[$0] })
                            .ignoresSafeArea()
                            .modifier(HiddenByChoice(vm: vm))
                    }
                }
                .zIndex(13)

                DuelPart {
                    if let bolt = vm.strikeBolt, !vm.lairDuel {
                        StrikeBoltLayer(bolt: bolt)
                            .id(bolt.id)
                    }
                }
                .zIndex(11)

                DuelPart {
                    let striking = vm.runeMoments.last { $0.isInAir }
                    if striking != nil || vm.runeSwarm != nil {
                        RuneFlightLayer(strike: striking, swarm: vm.runeSwarm, width: vm.portraitFrames[.enemy]?.width ?? 0)
                    }
                }
                .zIndex(11)

                DuelPart {
                    if let impact = vm.impact, !vm.lairDuel {
                        DuelImpactLayer(impact: impact)
                            .id(impact.id)
                    }
                }
                .zIndex(12)

                // A lair bleeds by itself.
                if !vm.lairDuel {
                    CombatVFXOverlay(vfxManager: vm.vfxManager, speedMultiplier: 1.0)
                        .allowsHitTesting(false)
                    CombatFXImageOverlay(fxManager: vm.fxImageManager)
                        .allowsHitTesting(false)
                }

                if let banner = vm.banner {
                    DiceBannerView(banner: banner) { vm.banner = nil }
                        .id(banner.id)
                        .frame(maxHeight: .infinity)
                        .allowsHitTesting(false)
                }

                // The end on stage: the loser's card shatters, then the result
                // screen (Art, 2026-12-20). A boss goes the same way, in his pit.
                // A win ends under the emblem (Art, 2026-12-26), a loss under its
                // own and in the coffin (Art, 2026-12-31).
                if let finale = vm.finale, !vm.lairDuel {
                    DuelFinaleOverlay(
                        finale: finale,
                        loser: finale.loser == .player ? vm.attackerProfile : vm.defenderProfile,
                        winner: finale.loser == .player ? vm.defenderProfile : vm.attackerProfile,
                        startFrame: vm.portraitFrames[finale.loser],
                        tally: DuelTally(rounds: min(vm.round, vm.maxRounds), dealt: vm.stats.dealt, taken: vm.stats.taken),
                        dice: vm.diceLook(.pa),
                        boss: bossFinale(finale),
                        stands: vm.stands,
                        carriesRival: !vm.fightsMonster,
                        lastWords: finale.lastWords,
                        forge: forge
                    )
                    .transition(.opacity)
                    .zIndex(25)
                }

                if let nest = vm.nestDrop {
                    NestDropView(nest: nest, characterClass: vm.attackerProfile?.characterClass ?? .warrior) { vm.answerNest($0) }
                        .transition(.opacity)
                        .zIndex(28)
                }

                if let bone = vm.boneDrop {
                    FingerDropView(won: bone) { vm.answerBone() }
                        .transition(.opacity)
                        .zIndex(28)
                }

                if confirmLeave {
                    DuelLeaveConfirm(
                        isUnrated: vm.isUnrated,
                        leavesShadow: vm.sitsAtFarSeat,
                        onLeave: { confirmLeave = false; vm.forfeit() },
                        onStay: { confirmLeave = false }
                    )
                    .transition(.opacity)
                    .zIndex(30)
                }
            }
            // The whole screen kicks with a blow that goes through.
            .modifier(DuelScreenShake(vm: vm))
            .animation(.easeOut(duration: MotionConstants.fast), value: confirmLeave)
            .animation(.easeOut(duration: MotionConstants.normal), value: vm.showsHall)
            // In a live duel somebody is waiting, and the server's clock runs on.
            .onChange(of: confirmLeave) { _, asking in vm.clockPaused = asking && !vm.isLive }
        }
        .overlayPreferenceValue(FighterAnchorKey.self) { entries in
            GeometryReader { proxy in
                Color.clear
                    .onAppear { publishAnchors(entries, proxy: proxy) }
                    .onChange(of: proxy.size.width) { _, _ in publishAnchors(entries, proxy: proxy) }
            }
            .allowsHitTesting(false)
        }
        .forgedDialog(tr("Focus Potion", "Зелье фокуса"), isPresented: $vm.confirmsPotion, message: vm.potionMessage, actions: [
            ForgedDialogAction(title: tr("Drink for \((vm.focusPotion?.price ?? 0).formatted()) Gold", "Выпить за \((vm.focusPotion?.price ?? 0).formatted()) золота")) { vm.drinkPotion() },
            .cancel(tr("Not Now", "Не сейчас")),
        ])
        .forgedDialog(tr("Skip the Fight", "Пропустить бой"), isPresented: $vm.confirmsSkip, message: vm.skipMessage, actions:
            (vm.canPaySkip ? [ForgedDialogAction(title: tr("Skip for \(vm.skipPrice ?? 0) Gems", "Пропустить, камней: \(vm.skipPrice ?? 0)")) { vm.skipFight() }] : [])
            + [.cancel(tr("Fight On", "Драться дальше"))]
        )
        // The round's clock waits while he decides whether to pay.
        .onChange(of: vm.confirmsSkip) { _, asking in vm.clockPaused = asking }
        .onAppear {
            // The fight has its own music, not the hub's (Art, 2026-12-21):
            // only the old auto-fight screen ever set it. Back to where we
            // came from when the duel goes away.
            // Whatever led here (his intro, his room) is over: its hush goes with it.
            AudioManager.shared.releaseSceneDucks()
            AudioManager.shared.restoreBGM(for: .ceremony)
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
            RuneSpiritArt.release(by: vm)
            DuelArt.release(by: vm)
        }
        .background {
            DuelPart {
                Color.clear.onChange(of: phaseKey(vm.phase)) { _, _ in
                    switch vm.phase {
                    case .finished, .unavailable, .error: onFinished?(vm.phase)
                    default: break
                    }
                }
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

    /// Duel portraits: height ÷ width of the arched tile.
    static let portraitAspect: CGFloat = 1.14
    /// The mat's far border slides this far under their column (its last thing there is
    /// the round's ribbon): the strip past their waiting dice is bare felt. The bar over
    /// it lies on the hall's slab, so the board starts under that.
    /// On the smallest phone the dice need every point: there the board runs under both
    /// columns, or the verdicts between the dice climb over each other.
    private static func matUnderColumn(_ height: CGFloat) -> CGFloat { height < 700 ? 50 : 40 }
    /// …and the near border this far under yours, whose name lies on a slab too.
    private static func matUnderMine(_ height: CGFloat) -> CGFloat { height < 700 ? 25 : -2 }
    /// The slabs of the two halls reach this far past the columns on them.
    private static let slabPad: CGFloat = 8
    /// Bare table left on each side of the mat (Art, 2026-12-25: "the board a bit bigger,
    /// closer to the edges"). The stands cover it and the mat's very rim.
    private static let matSide: CGFloat = 14
    /// How far a portrait may reach over the mat, as a share of the mat's height (Art,
    /// 2026-12-19: "mine should climb onto the table like the opponent's"): theirs down
    /// to your target, their guard die in its slot; yours up to the word under your die.
    private static let reachOverFar: CGFloat = 0.21
    private static let reachOverNear: CGFloat = 0.18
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
    /// The column beside a portrait, top to bottom: the name, the Focus crystals with
    /// the statuses after them, the HP bar (Art, 2026-12-25: "no gap between the energy
    /// and the health, one whole"). Fixed rows, so nothing moves when one fills.
    private static let nameHeight: CGFloat = 26
    /// Over the bar's rails: the ruby, the spearhead or the skull hangs above them.
    private static let barGap: CGFloat = 8
    private static let ribbonHeight: CGFloat = 30
    /// How far the painted frame hangs under a portrait's tile.
    private static let frameOverhang: CGFloat = 14
    /// A shout's bubble starts this far before the column, by the portrait's frame, and its tail
    /// this far from the bubble's end next to the portrait: the middle of two rows.
    private static let cryReach: CGFloat = 4
    private static let cryTail: CGFloat = 14
    /// AUTO / FIGHT run the width of the screen under your portrait (Art, 2026-12-19).
    /// The painted frame hangs ~13 pt under the tile: this keeps your portrait's
    /// nameplate clear of the buttons (Art, 2026-12-20: "it sticks to the buttons").
    private static let controlsGap: CGFloat = LayoutConstants.spaceLG + LayoutConstants.spaceSM
    private static var controlsBlock: CGFloat { LayoutConstants.buttonHeightLG + controlsGap }
    /// A boss's statuses keep a row of their own: they say where it strikes next.
    private static func columnHeight(_ style: ForgedHPBarStyle) -> CGFloat {
        nameHeight + LayoutConstants.space2XS + FocusPipsView.height
            + (style == .boss ? LayoutConstants.spaceXS + DuelStatusRow.height : 0) + barGap + style.railBox
    }
    /// Their column carries the round's ribbon under the bar.
    private static func theirColumnHeight(boss: Bool) -> CGFloat {
        columnHeight(boss ? .boss : .foe) + LayoutConstants.spaceSM + ribbonHeight
    }

    /// The mat's far and near borders, from the top and the bottom of the safe area. The
    /// columns set them, not the portraits: those reach over the mat.
    private func matTop(_ height: CGFloat) -> CGFloat {
        LayoutConstants.spaceSM + Self.theirColumnHeight(boss: boss != nil) - Self.matUnderColumn(height)
    }
    private static func matBottom(_ height: CGFloat) -> CGFloat {
        LayoutConstants.spaceSM + controlsBlock + columnHeight(.hero) - matUnderMine(height)
    }

    /// Portrait edge for the duel: as tall as the mat lets them reach over it, between
    /// 84 and min(112, 28 % of the width): 150 crowded the dice (Art, 2026-12-25: "the
    /// avatars are too big in the fight").
    private func duelPortraitSize(_ size: CGSize) -> CGFloat {
        let mat = size.height - matTop(size.height) - Self.matBottom(size.height)
        let theirs = matTop(size.height) - LayoutConstants.spaceSM - Self.frameOverhang + mat * Self.reachOverFar
        let mine = Self.columnHeight(.hero) - Self.matUnderMine(size.height) + mat * Self.reachOverNear
        return max(84, min(112, size.width * 0.28, (min(theirs, mine) / Self.portraitAspect).rounded(.down)))
    }

    /// The duel: the two halls fill the screen and the 3D table lies over them; their
    /// portrait and the round sit at the top on their hall's wall, yours at the bottom on
    /// yours with AUTO / FIGHT under it; the mat is framed edge to edge between them and both portraits reach
    /// over its border.
    @ViewBuilder
    private func duelTableScreen(_ geo: GeometryProxy) -> some View {
        let safe = geo.safeAreaInsets
        let edge = duelPortraitSize(geo.size)
        let tall = (edge * Self.portraitAspect).rounded()
        let lowerZone = max(tall, Self.columnHeight(.hero))
        let column = geo.size.width - Self.duelEdge - edge - Self.sideGap - LayoutConstants.spaceMS
        let barWidth = (column * Self.barShare).rounded()
        let insets = EdgeInsets(top: safe.top + matTop(geo.size.height), leading: Self.matSide,
                                bottom: safe.bottom + Self.matBottom(geo.size.height), trailing: Self.matSide)
        let screen = CGSize(width: geo.size.width + safe.leading + safe.trailing,
                            height: geo.size.height + safe.top + safe.bottom)
        let halls = duelHalls
        // The two halls, and the board over them (Art, 2026-12-27: "the board goes on
        // top of the background").
        Color.clear
            .overlay(alignment: .topLeading) {
                DuelPart {
                    DuelHallsView(
                        halls: halls,
                        standIns: standInHalls,
                        layout: hallLayout(screen, safe: safe, columnX: Self.duelEdge + edge + Self.sideGap),
                        seam: (insets.top + screen.height - insets.bottom) / 2,
                        winner: vm.finale.map { $0.loser == .player ? .enemy : .player },
                        foeHit: vm.enemyFlash,
                        mineHit: vm.playerFlash
                    )
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

        if tableMounted {
            DiceTable3DView(vm: vm, hideEndCard: true, frameInsets: insets, fullBleed: true, nests: duelNests)
                // The board goes with the last blow: the winner's hall is what is left.
                .opacity(vm.finale == nil ? 1 : 0)
                .animation(.easeInOut(duration: MotionConstants.duelTableFade).delay(MotionConstants.duelTableStays), value: vm.finale == nil)
                .ignoresSafeArea()
        }

        if let stands = vm.stands { standsLayer(stands, insets: insets) }

        // The choice covers the table and your own corner, never their portrait: you
        // see whom you strike. The controls stay where they always are.
        let choiceTop = LayoutConstants.spaceSM + LayoutConstants.spaceXS
            + max(tall + Self.frameOverhang,
                  Self.columnHeight(boss != nil ? .boss : .foe) + LayoutConstants.spaceSM,
                  // The round's ribbon stays in sight, but not at the window's cost on the smallest phone.
                  geo.size.height < 700 ? 0 : Self.theirColumnHeight(boss: boss != nil) + LayoutConstants.spaceSM)
        DuelWindow(vm: vm) {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.94)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24)
                DarkFantasyTheme.bgAbyss.opacity(0.94)
            }
            .padding(.top, safe.top + choiceTop - 24)
            .contentShape(Rectangle())
            .onTapGesture {}
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }

        VStack(spacing: 0) {
            enemyRow(edge: edge, barWidth: barWidth)
                .overlay(alignment: .topLeading) { DuelPart { cry(.enemy, edge: edge, column: column, zone: lowerZone) } }
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.leading, Self.duelEdge)
                .padding(.trailing, LayoutConstants.spaceMS)
            Spacer(minLength: 0)
            playerRow(edge: edge, zone: lowerZone, barWidth: barWidth)
                .overlay(alignment: .topLeading) { DuelPart { cry(.player, edge: edge, column: column, zone: lowerZone) } }
                .padding(.leading, Self.duelEdge)
                .padding(.trailing, LayoutConstants.spaceMS)
                // Laid out all the same: the dice need to know where to fly.
                .modifier(HiddenByChoice(vm: vm))
            DuelPart { duelControls }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, Self.controlsGap)
                .padding(.bottom, LayoutConstants.spaceSM)
        }

        DuelWindow(vm: vm) {
            DiceChoiceModal(vm: vm)
                .padding(.top, choiceTop)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.bottom, LayoutConstants.buttonHeightLG + 2 * LayoutConstants.spaceSM)
        }
    }

    /// The two fighters' halls: a boss's lair, a hero's own.
    private var duelHalls: DuelHallPair {
        DuelHallPair(
            foe: DuelHall.place(vm.opponentType, dungeonId: bossDungeonId) ?? DuelHall.key(of: vm.defenderProfile),
            mine: DuelHall.key(of: vm.attackerProfile)
        )
    }

    /// The nests round each side's dice: his own, else the ones of the hall he stands in.
    private var duelNests: DuelHallPair {
        let halls = duelHalls
        return DuelHallPair(foe: vm.defenderProfile?.nest ?? halls.foe, mine: vm.attackerProfile?.nest ?? halls.mine)
    }

    /// What stands there until a hall's pack is on the phone.
    private var standInHalls: DuelHallPair {
        DuelHallPair(foe: DuelHall.standIn(for: vm.opponentType, fighter: vm.defenderProfile),
                     mine: DuelHall.room(of: vm.attackerProfile?.characterClass))
    }

    /// The halls' slabs under the two columns.
    private func hallLayout(_ screen: CGSize, safe: EdgeInsets, columnX: CGFloat) -> DuelHallLayout {
        let far = safe.top + LayoutConstants.spaceSM
        let near = screen.height - safe.bottom - LayoutConstants.spaceSM - Self.controlsBlock
        return DuelHallLayout(
            size: screen,
            slabX: columnX - Self.slabPad - LayoutConstants.spaceXS,
            far: max(0, far - Self.slabPad)...(far + Self.columnHeight(boss != nil ? .boss : .foe) + Self.slabPad),
            near: (near - Self.columnHeight(.hero) - Self.slabPad)...(near + Self.slabPad)
        )
    }

    /// The townsfolk on both sides of the mat, melting into the halls above and below. A tap makes somebody jerk, but not while the dice wait: every touch
    /// is the throw's then.
    private func standsLayer(_ stands: DuelStands, insets: EdgeInsets) -> some View {
        GeometryReader { full in
            let top = insets.top - 4, bottom = full.size.height - insets.bottom + 12
            DuelPart {
                ZStack {
                    // The finale draws them itself, over its own dark.
                    if vm.finale == nil { DuelStandsView(stands: stands, paused: vm.choosing) }
                    Color.clear
                        .contentShape(StandsStrips())
                        .gesture(SpatialTapGesture().onEnded { stands.poke(at: $0.location, width: full.size.width) })
                        .allowsHitTesting(!vm.awaitingThrow && !vm.choosing)
                }
            }
            .onAppear { stands.lay(top: top, bottom: bottom) }
            .onChange(of: [top, bottom]) { _, now in stands.lay(top: now[0], bottom: now[1]) }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Their portrait; beside it, top to bottom, the name, Focus, what is on them
    /// and the HP bar (Art, 2026-12-23: "the avatar on the left, health at the
    /// bottom right, everything else over it"), then the round's ribbon.
    private func enemyRow(edge: CGFloat, barWidth: CGFloat) -> some View {
        HStack(alignment: .top, spacing: Self.sideGap) {
            DuelPart { duelPortrait(.enemy, edge: edge) }
                .zIndex(1)
            VStack(alignment: .leading, spacing: 0) {
                DuelPart { nameAndFocus(.enemy) }
                if boss != nil {
                    DuelPart { bossStatuses }
                        .padding(.top, LayoutConstants.spaceXS)
                }
                DuelPart {
                    if boss != nil { bossHPBar } else { sideHPBar(.enemy) }
                }
                .frame(width: barWidth)
                .padding(.top, Self.barGap)
                DuelPart { duelRoundRibbon }
                    .padding(.top, LayoutConstants.spaceSM)
            }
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

    /// A boss's statuses, its own two first: where it strikes next round, and its second
    /// strike once it is enraged.
    private var bossStatuses: some View {
        DuelStatusRow(
            effects: HPBarEffects(dice: vm.match?.o),
            next: vm.match?.bossNext.map { DiceZone.of(face: $0).label },
            enraged: bossEnraged
        )
    }

    /// Your portrait, its top over the mat's near border like theirs over the far
    /// one; beside it, down to its foot, the same column. The fight's news lies in the
    /// middle of the table (`DuelNewsRibbon`).
    private func playerRow(edge: CGFloat, zone: CGFloat, barWidth: CGFloat) -> some View {
        HStack(alignment: .top, spacing: Self.sideGap) {
            DuelPart { duelPortrait(.player, edge: edge) }
                .zIndex(1)
            VStack(alignment: .leading, spacing: 0) {
                DuelPart { nameAndFocus(.player) }
                DuelPart { sideHPBar(.player) }
                    .frame(width: barWidth)
                    .padding(.top, Self.barGap)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: zone)
    }

    /// What a hero shouts (`HeroShouter`), beside his portrait: the rival's under his bar, over the
    /// round's ribbon; yours over your name, on the bare end of the mat. Nothing there is read during
    /// a blow, and the bubble goes with the voice.
    private func cry(_ side: DuelSide, edge: CGFloat, column: CGFloat, zone: CGFloat) -> some View {
        let theirs = side == .enemy
        // The tail reaches back to the portrait's frame.
        let width = column + Self.cryReach
        return ZStack(alignment: .leading) {
            if let cry = vm.cries[side], !vm.choosing {
                HeroCryBubble(cry: cry, tail: theirs ? .upperLeading(Self.cryTail) : .leading(Self.cryTail), width: width)
                    .id(cry.id)
                    .transition(.opacity.combined(with: .offset(y: theirs ? -8 : 8)))
            }
        }
        .frame(width: width, alignment: .leading)
        .alignmentGuide(.top) { theirs ? $0[.top] : $0[.bottom] }
        .offset(x: edge + Self.sideGap - Self.cryReach,
                y: theirs ? Self.columnHeight(.foe) + LayoutConstants.spaceXS
                    : zone - Self.columnHeight(.hero) - LayoutConstants.space2XS)
        .animation(.easeOut(duration: MotionConstants.cryFade), value: vm.cries[side]?.id)
        .animation(.easeOut(duration: MotionConstants.choiceFade), value: vm.choosing)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The same in the flat lanes: hung under its side of the header, or over your strip in a boss's
    /// fight. No tail: the side says whose it is.
    @ViewBuilder
    private func laneCry(_ side: DuelSide) -> some View {
        if let cry = vm.cries[side], !vm.choosing {
            HeroCryBubble(cry: cry, tail: .none, width: 240)
                .id(cry.id)
                .alignmentGuide(.bottom) { _ in 0 }
                .alignmentGuide(.top) { $0.height }
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// AUTO and FIGHT across the screen under your portrait (Art, 2026-12-19: "the
    /// fight controls the full width of the screen").
    private var duelControls: some View {
        HStack(spacing: LayoutConstants.spaceSM + 2) {
            if vm.settlesInBackground { leaveButton }
            autoIconButton
            if vm.skipPrice != nil { skipButton }
            DiceFightButton(
                enabled: vm.phase.isDeciding,
                action: { vm.fight() }
            )
            // The round's one change is made: this is what is left to press.
            .shadow(color: DarkFantasyTheme.goldBright.opacity(vm.choosing && vm.hasActed && vm.phase.isDeciding ? 0.8 : 0), radius: 10)
            .animation(.easeOut(duration: MotionConstants.fast), value: vm.hasActed)
        }
        .animation(.easeOut(duration: MotionConstants.choiceFade), value: vm.choosing)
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
            subtitleOverride: bossHere.map { tr("BOSS · LV \($0.level)", "БОСС · УР \($0.level)") }
        )
        // He throws himself at the other with every word.
        .modifier(CryShake(cry: vm.cries[side], reach: LayoutConstants.cryShakeFace,
                           lunge: player ? -LayoutConstants.cryLunge : LayoutConstants.cryLunge))
        .inShadow(!player && vm.defenderProfile?.isOutline == true)
        // An enraged boss burns red around its arch.
        .shadow(color: DarkFantasyTheme.danger.opacity(bossHere != nil && bossEnraged ? 0.75 : 0), radius: 14)
        // Beaten: the colour goes out of them.
        .grayscale((player ? vm.playerHp : vm.enemyHp) <= 0 ? 1 : 0)
        .frame(width: edge)
        .overlay { DuelLowHPTint(fraction: hpFraction(side)) }
        // Hidden until the curtain's card lands on it (it stays laid out, so
        // the card knows where to fly).
        .opacity(vm.portraitsLanded ? 1 : 0)
        .animation(nil, value: vm.portraitsLanded)
        // A blow's number may spill past the tile's leading edge only as far as the
        // screen allows (the portraits sit at its edge); wider, it grows inward.
        .overlay { DiceStrikeFXOverlay(vm: vm, side: side, width: edge, leadingRoom: Self.duelEdge - 4) }
        .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
            [FighterAnchorKey.Entry(side: side, bounds: $0)]
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { vm.portraitFrames[side] = $0 }
    }

    private func hpFraction(_ side: DuelSide) -> Double {
        let hp = side == .player ? vm.playerHp : vm.enemyHp
        let full = side == .player ? vm.playerMaxHp : vm.enemyMaxHp
        return full > 0 ? Double(hp) / Double(full) : 1
    }

    /// The fighter's name and class, and their Focus crystals under it (the portrait
    /// keeps only the level, on a stud, so the face shows whole).
    private func nameAndFocus(_ side: DuelSide) -> some View {
        let player = side == .player
        let profile = player ? vm.attackerProfile : vm.defenderProfile
        let subtitle = (player ? nil : boss).map { _ in tr("Boss", "Босс") }
            ?? profile?.characterClass.displayName
        return VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS + 2) {
                RivalEyeIcon(eye: profile?.eye, size: 20)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                Text(profile?.name ?? "…")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(player ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textDanger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let subtitle {
                    Text(subtitle)
                        .font(DarkFantasyTheme.diceRibbon)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                        .accessibilityLabel(profile?.eye.map { "\($0.spokenName), \(subtitle)" } ?? subtitle)
                }
            }
            .frame(height: Self.nameHeight)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
            HStack(spacing: LayoutConstants.spaceSM) {
                FocusPipsView(focus: player ? vm.playerFocus : vm.enemyFocus, max: vm.focusMax,
                              brims: vm.focusBrims[side] ?? 0)
                if player || boss == nil {
                    DuelStatusRow(
                        effects: HPBarEffects(dice: player ? vm.match?.p : vm.match?.o),
                        courage: player ? vm.match?.courage?.heroBlow : nil,
                        drink: player ? DuelDrink(vm.match) : nil
                    )
                }
                if !player, let sign = rivalSign {
                    ForgedTag(text: sign.text, ink: sign.ink, dot: sign.dot)
                        .transition(.opacity)
                        .accessibilityLabel(sign.spoken)
                }
            }
            .frame(height: FocusPipsView.height)
            .animation(.easeOut(duration: MotionConstants.fast), value: rivalSign?.text)
        }
    }

    /// A live duel: what the rival does with his round, said by his own Focus.
    /// The round's ribbon has no room for the phase beside ROUND on a phone
    /// (`duelRoundRibbon` drops it), so RIVAL READY was never seen over the table
    /// (the pictures of 2026-12-29).
    private var rivalSign: RivalSign? {
        if vm.awaitingRival {
            return RivalSign(text: tr("CHOOSING", "ВЫБИРАЕТ"), ink: DarkFantasyTheme.textSecondary, dot: nil,
                             spoken: tr("\(vm.enemyName) is still choosing", "\(vm.enemyName) ещё выбирает"))
        }
        if vm.rivalReady, vm.phase.isDeciding {
            return RivalSign(text: tr("READY", "ГОТОВ"), ink: DarkFantasyTheme.goldBright, dot: DarkFantasyTheme.goldBright,
                             spoken: tr("\(vm.enemyName) is ready", "Соперник \(vm.enemyName) готов"))
        }
        return nil
    }

    private struct RivalSign {
        let text: String
        let ink: Color
        let dot: Color?
        let spoken: String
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

    /// ROUND, with the phase beside it when both fit. Past round 10 it says how much
    /// harder every blow lands (fatigue).
    private var duelRoundRibbon: some View {
        ViewThatFits(in: .horizontal) {
            if !phaseLabel.isEmpty {
                HStack(spacing: LayoutConstants.spaceSM) {
                    roundRibbon
                    DiceForgedRibbon(text: phaseLabel)
                }
            }
            roundRibbon
        }
        .frame(height: Self.ribbonHeight, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private var roundRibbon: some View {
        let round = tr("ROUND \(min(vm.round, vm.maxRounds))", "РАУНД \(min(vm.round, vm.maxRounds))")
        let fatigue = vm.fatigueLabel
        return DiceForgedRibbon(text: fatigue.map { "\(round) · \($0)" } ?? round,
                                textColor: fatigue == nil ? DarkFantasyTheme.gold : DarkFantasyTheme.danger)
            .accessibilityLabel(Text(fatigue.map { "Round \(vm.round), fatigue: every strike \($0)" } ?? round))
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

    /// The rest of the fight at once, for gems: an hourglass, square beside AUTO. It asks first.
    private var skipButton: some View {
        Button { vm.askSkip() } label: {
            Image("icon-hourglass")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG + 4, height: LayoutConstants.iconLG + 4)
        }
        .buttonStyle(.combatToggle(isActive: false, height: LayoutConstants.buttonHeightLG))
        .frame(width: LayoutConstants.buttonHeightLG)
        .disabled(!vm.phase.isDeciding)
        .opacity(vm.phase.isDeciding ? 1 : 0.45)
        .accessibilityLabel("Skip the fight")
        .accessibilityHint("Costs \(vm.skipPrice ?? 0) gems. The fight ends at once, on auto")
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
                Text(boss.name.tr)
                    .font(DarkFantasyTheme.cardTitle)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(tr("LV \(boss.level)", "УР \(boss.level)"))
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
                bossStatuses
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
                    Text(profile?.name ?? tr("You", "Ты"))
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let level = profile?.level {
                        Text(tr("· Lv \(level)", "· Ур \(level)"))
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
            DiceForgedRibbon(text: tr("ROUND \(min(vm.round, vm.maxRounds))", "РАУНД \(min(vm.round, vm.maxRounds))"), textColor: DarkFantasyTheme.gold)
            if let fatigue = vm.fatigueLabel {
                DiceForgedRibbon(text: tr("FATIGUE \(fatigue)", "УСТАЛОСТЬ \(fatigue)"), textColor: DarkFantasyTheme.danger)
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
        if vm.awaitingThrow { return tr("YOUR THROW", "ТВОЙ БРОСОК") }
        // A live duel: who waits for whom.
        if vm.awaitingRival { return tr("RIVAL CHOOSES", "СОПЕРНИК ВЫБИРАЕТ") }
        if vm.rivalReady, vm.phase.isDeciding { return tr("RIVAL READY", "СОПЕРНИК ГОТОВ") }
        switch vm.phase {
        case .intro: return tr("ROLLING…", "БРОСОК…")
        case .decide: return vm.hasActed ? tr("LOCKED IN", "ХОД СДЕЛАН") : tr("YOUR MOVE", "ТВОЙ ХОД")
        case .busy: return tr("CLASH", "СШИБКА")
        case .ending, .completing, .finished: return vm.endWon == true ? tr("Victory", "Победа") : tr("Defeat", "Поражение")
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
                Text(tr("Auto", "Авто"))
                    .frame(minWidth: 72)
            }
            .buttonStyle(.combatToggle(isActive: vm.autoMode))
            .accessibilityLabel("Auto battle")
            .accessibilityValue(vm.autoMode ? "On" : "Off")

            if vm.skipPrice != nil { skipButton }

            DiceFightButton(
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
        .forgedWell()
    }

    @ViewBuilder
    private func lane(mine: Bool) -> some View {
        let active = vm.activeLane == (mine ? .player : .enemy)
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(mine ? tr("YOUR STRIKE", "ТВОЙ УДАР") : tr("ENEMY STRIKE", "УДАР ВРАГА"))
                    .font(DarkFantasyTheme.badge)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if vm.match != nil, vm.playerStrikesFirst == mine {
                    Text(tr("1ST", "1-Й"))
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .badgeCapsule(color: DarkFantasyTheme.gold)
                }
            }
            .frame(height: 22)

            if mine {
                caption(tr("THEIR GUARD", "ЕГО ЗАЩИТА"))
                die(.od, kind: .guardDie, mine: false)
                chipRow(vm.chipP, arrowUp: true)
                die(.pa, kind: .attack, mine: true)
                caption(tr("YOUR ATTACK", "ТВОЯ АТАКА"))
            } else {
                HStack(spacing: LayoutConstants.spaceXS) {
                    caption(tr("THEIR ATTACK", "ЕГО АТАКА"))
                    if let next = vm.match?.bossNext {
                        Text(tr("NEXT: \(DiceZone.of(face: next).label.uppercased())", "ДАЛЬШЕ: \(DiceZone.of(face: next).label.uppercased())"))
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
                caption(tr("YOUR GUARD", "ТВОЯ ЗАЩИТА"))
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

        view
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
                Text(won ? tr("Victory", "Победа") : tr("Defeat", "Поражение"))
                    .font(DarkFantasyTheme.cinematicTitle)
                    .tracking(0.5)
                    .foregroundStyle(won ? DarkFantasyTheme.goldBright : DarkFantasyTheme.danger)
                Text(tr("\(min(vm.round, vm.maxRounds)) rounds · dealt \(vm.stats.dealt) · took \(vm.stats.taken)", "Раундов: \(min(vm.round, vm.maxRounds)) · нанесено \(vm.stats.dealt) · получено \(vm.stats.taken)"))
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                if case .completing = vm.phase {
                    Text(tr("Counting the Spoils…", "Считаем добычу…"))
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

struct DiceFightButton: View {
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(tr("Fight", "В бой"))
                .font(DarkFantasyTheme.buttonLabel)
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.buttonHeightLG)
        }
        .buttonStyle(.primary(enabled: enabled))
        .disabled(!enabled)
        .guideAnchor(GuideAnchorID.battleFight)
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

// The round's choice and the Focus crystals live in DiceChoiceModal.swift.

// A felled boss's card, pit and SLAIN live in BossShatterOverlay.swift.


extension DiceBattleView {
    /// Arena duels get the battle track, dungeon fights the dungeon's, bosses theirs.
    static func ambientZone(for type: InteractiveOpponentType) -> AmbientZone {
        switch type {
        case .pvp, .bot: return .arenaFight
        case .dungeonBoss, .worldBeast, .questBoss: return .dungeonBoss
        case .descent: return .dungeonDeep
        case .dungeonRush: return .dungeon
        }
    }
}

/// A piece of the duel's screen worked out by itself: what it reads of the fight wakes it and nothing
/// around it. A blow changes a dozen things one after another (a flash, a number, the HP, a shake), and
/// each of them used to have the whole screen worked out anew.
private struct DuelPart<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}

/// The choice window and the dark under it. Whether it is open is asked here, not by the screen: opening
/// it had every piece of the screen worked out anew in the frame that builds the window.
private struct DuelWindow<Content: View>: View {
    let vm: DiceBattleViewModel
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            // Stays put while it fades in: the dice fly to where it is.
            if vm.choosing { content().transition(.opacity) }
        }
        .animation(.easeOut(duration: MotionConstants.choiceFade), value: vm.choosing)
    }
}

/// Out of sight while the window is open.
private struct HiddenByChoice: ViewModifier {
    let vm: DiceBattleViewModel

    func body(content: Content) -> some View {
        content
            .opacity(vm.choosing ? 0 : 1)
            .accessibilityHidden(vm.choosing)
            .animation(.easeOut(duration: MotionConstants.choiceFade), value: vm.choosing)
    }
}

/// The two strips of the screen the stands take: the only part that answers a tap.
private struct StandsStrips: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addRect(CGRect(x: rect.minX, y: rect.minY, width: DuelStands.visible, height: rect.height))
        p.addRect(CGRect(x: rect.maxX - DuelStands.visible, y: rect.minY, width: DuelStands.visible, height: rect.height))
        return p
    }
}
