//
//  InteractiveBattleView.swift
//  Hexbound
//
//  Interactive Combat v1 — host screen.
//
//  Layout (mirrors the reference old-combat screen):
//    • Duel header — YOU (green frame) / ENEMY (red frame) portraits with
//      class + level + HP bar inline. Reserved FX slot over each avatar.
//    • Zone badges — last picked Attack / Defend zones.
//    • Predict panel — big ornamental timer, zone pickers, STRIKE + SKIP.
//
//  Combat log is intentionally NOT rendered here — per product decision
//  2026-04-13 it surfaces only in the post-match result modal, so players
//  can review who struck which stance. Data still accumulates on the VM
//  (`combatLogRows`) and is consumed by the result screen in Commit 2.
//
//  VFX burst overlays + result modal are Commit 2 (wired in separately).
//

import SwiftUI

// MARK: - Outcome Role

/// Applied to a fighter card during `.reveal` for peak verdicts only.
/// Drives loser dim + winner gold shadow. `nil` = default look (middle
/// outcomes and any phase other than a peak-verdict reveal).
enum OutcomeRole: Sendable, Equatable {
    case winner
    case loser
}

// MARK: - Host Screen

struct InteractiveBattleView: View {
    @Bindable var vm: InteractiveBattleViewModel

    /// Called when the battle finishes (winner or unavailable). Host presents
    /// the result or falls back to classic flow.
    var onFinished: ((InteractiveBattleViewModel.Phase) -> Void)? = nil

    var body: some View {
        ZStack(alignment: .top) {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            VStack(spacing: LayoutConstants.spaceMD) {
                duelHeader
                roundStrip
                intentLine
                InteractiveMicroLogView(entries: vm.microLogEntries)
                Spacer(minLength: 0)
                predictPanel
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceLG)

            // Cold-start "Connecting" pill — visible only during `.intro`,
            // when /match/start is in flight. Replaces the old full-screen
            // HexPulseLoader. Fades out the moment we transition to .predict.
            if case .intro = vm.phase {
                ConnectingPillStrip(label: tr("Connecting · round 1 incoming", "Соединяемся · скоро первый раунд"))
                    .padding(.top, LayoutConstants.spaceMD)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }

            // Canvas particle VFX — mounted behind PNG FX so sparks sit
            // under the slash/crit/text layer but above the UI chrome.
            CombatVFXOverlay(vfxManager: vm.vfxManager, speedMultiplier: vm.speedMultiplier)
                .allowsHitTesting(false)

            // PNG image FX overlay — slash, crit text, shield, heal.
            CombatFXImageOverlay(fxManager: vm.fxImageManager)
                .allowsHitTesting(false)

            // Verdict flash — screen-level radial tint keyed to the current
            // round's verdict. Fires once per resolved exchange.
            CombatVerdictFlash(
                verdict: vm.currentExchange?.verdict,
                triggerId: vm.currentExchange?.id
            )
        }
        // Resolve fighter-card anchors in screen coordinates and push them
        // to the VM so VFX/FX land on the right avatar. Attached to the root
        // so `proxy.size` === screen size.
        .overlayPreferenceValue(FighterAnchorKey.self) { entries in
            GeometryReader { proxy in
                Color.clear
                    .onAppear { publishAnchors(entries: entries, proxy: proxy) }
                    .onChange(of: proxy.size.width) { _, _ in
                        publishAnchors(entries: entries, proxy: proxy)
                    }
            }
            .allowsHitTesting(false)
        }
        .onAppear { vm.startMatch() }
        .onChange(of: phaseKey(vm.phase)) { _, _ in
            switch vm.phase {
            case .finished, .unavailable, .error:
                onFinished?(vm.phase)
            default:
                break
            }
        }
    }

    // MARK: - Round Strip

    /// Small tracking strip between the duel header and the predict panel.
    /// Left: current round number (mirrors the prototype "ROUND 3" marker).
    /// Right: short phase label so the player always knows what they are
    /// being asked to do. Hidden in terminal / summary phases where it
    /// would compete with the VICTORY / DEFEAT chrome.
    @ViewBuilder
    private var roundStrip: some View {
        if shouldShowRoundStrip {
            HStack {
                Text(tr("Round \(vm.currentRoundNumber)", "Раунд \(vm.currentRoundNumber)"))
                    .font(DarkFantasyTheme.badge)
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.gold)
                Spacer(minLength: LayoutConstants.spaceSM)
                Text(phaseTagLabel)
                    .font(DarkFantasyTheme.badge)
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, LayoutConstants.space2XS)
        }
    }

    private var shouldShowRoundStrip: Bool {
        switch vm.phase {
        case .predict, .resolving, .reveal: return true
        default: return false
        }
    }

    // MARK: - Intent Line
    //
    // Single-line tell about the opponent's likely next attack zone.
    // Combat v3.1 (2026-05-03): replaces the per-side StanceBonusChipStack
    // that used to render the same heuristic as a "predicted" chip under
    // the enemy avatar. One pill, plain English, only visible during
    // `.predict` and only when the heuristic has enough rounds to be
    // confident (see `InteractiveBattleViewModel.intentMinimumRounds`).

    @ViewBuilder
    private var intentLine: some View {
        if vm.phase.isPredicting, let likely = vm.likelyOpponentAttack {
            HStack(spacing: LayoutConstants.spaceXS) {
                Spacer(minLength: 0)
                Text(tr("Enemy may aim · \(likely.rawValue.capitalized)", "Враг может бить · \(likely.rawValue.capitalized.tr)").uppercased())
                    .font(DarkFantasyTheme.badge)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.danger)
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .padding(.vertical, LayoutConstants.spaceXS)
                    .background(
                        Capsule()
                            .fill(DarkFantasyTheme.danger.opacity(0.12))
                    )
                    .overlay(
                        Capsule()
                            .stroke(DarkFantasyTheme.danger.opacity(0.4), lineWidth: 1)
                    )
                Spacer(minLength: 0)
            }
            .transition(.opacity)
        }
    }

    private var phaseTagLabel: String {
        switch vm.phase {
        case .predict:   return tr("CHOOSE YOUR STRIKE", "ВЫБЕРИ УДАР")
        case .resolving: return tr("STRIKING…", "УДАР…")
        case .reveal:    return tr("REVEAL", "РАСКРЫТИЕ")
        default:         return ""
        }
    }

    // MARK: - Duel Header (YOU vs ENEMY)

    /// Duel header with live avatar anchor reporting. After layout, each
    /// `DuelFighterCard` publishes its frame via an anchor preference; the
    /// root `overlayPreferenceValue` resolves those anchors in screen
    /// coordinates and feeds the VM so VFX/FX land on the correct avatar.
    /// Slide-in offsets + hit flash also live here.
    private var duelHeader: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
            // YOU
            VStack(spacing: LayoutConstants.spaceXS) {
                DuelFighterCard(
                    side: .player,
                    profile: vm.attackerProfile,
                    currentHp: vm.state.attackerHp,
                    maxHp: vm.state.attackerMaxHp,
                    slideX: vm.playerSlideX,
                    flash: vm.playerFlash,
                    popups: vm.damagePopups.filter { !$0.onDefender },
                    compact: vm.phase.isSummary,
                    outcomeRole: vm.playerOutcomeRole
                )
                .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
                    [FighterAnchorKey.Entry(side: .player, bounds: $0)]
                }
                // Long-press own portrait → skip this round. Gesture only
                // fires during `.predict`; any other phase is a no-op inside
                // the VM's `skipAndSubmit()` guard.
                .onLongPressGesture(minimumDuration: 0.5) {
                    guard vm.phase.isPredicting else { return }
                    HapticManager.medium()
                    vm.skipAndSubmit()
                }
                // Combat v3.1: removed StanceBonusChipStack here. The
                // matrix tile gold-highlight already shows the player's
                // current Hit/Guard zones; rendering the same info as
                // chips under the avatar was a duplicate (and the chip
                // codes "OFF +10%" / "DEF +10%" duplicated the new
                // word-labeled stat on the matrix tiles too).
                if let playerLabel = vm.lastActiveFiredLabel {
                    ActiveFireBanner(actionType: playerLabel, isOpponent: false)
                        .id("you-fire-\(playerLabel)")
                }
                if let potionType = vm.lastPlayerConsumableFired {
                    ConsumableFireBanner(consumableType: potionType, isOpponent: false)
                        .id("you-potion-\(potionType)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)

            // FOE
            VStack(spacing: LayoutConstants.spaceXS) {
                DuelFighterCard(
                    side: .enemy,
                    profile: vm.defenderProfile,
                    currentHp: vm.state.defenderHp,
                    maxHp: vm.state.defenderMaxHp,
                    slideX: vm.enemySlideX,
                    flash: vm.enemyFlash,
                    popups: vm.damagePopups.filter { $0.onDefender },
                    compact: vm.phase.isSummary,
                    outcomeRole: vm.opponentOutcomeRole
                )
                .anchorPreference(key: FighterAnchorKey.self, value: .bounds) {
                    [FighterAnchorKey.Entry(side: .enemy, bounds: $0)]
                }
                // Combat v3.1: removed StanceBonusChipStack on the
                // opponent side too. The intent-tell ("Enemy may aim
                // Head") moved to a single pill above the predict panel,
                // and the post-reveal opponent zones are visible inside
                // the round verdict card.
                if !vm.opponentActives.isEmpty {
                    OpponentActivesPreview(actives: vm.opponentActives)
                }
                if let oppLabel = vm.lastOpponentActiveFiredLabel {
                    ActiveFireBanner(actionType: oppLabel, isOpponent: true)
                        .id("opp-fire-\(oppLabel)")
                }
                if let oppPotion = vm.lastOpponentConsumableFired {
                    ConsumableFireBanner(consumableType: oppPotion, isOpponent: true)
                        .id("opp-potion-\(oppPotion)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .animation(.easeInOut(duration: 0.2), value: vm.lastActiveFiredLabel)
        .animation(.easeInOut(duration: 0.2), value: vm.lastOpponentActiveFiredLabel)
        .animation(.easeInOut(duration: 0.2), value: vm.lastPlayerConsumableFired)
        .animation(.easeInOut(duration: 0.2), value: vm.lastOpponentConsumableFired)
        .animation(.easeInOut(duration: 0.25), value: vm.likelyOpponentAttack)
        .animation(.easeInOut(duration: 0.25), value: vm.selectedAttackZone)
        .animation(.easeInOut(duration: 0.25), value: vm.selectedDefendZone)
        .animation(.easeInOut(duration: 0.25), value: vm.lastOpponentZones?.attack)
        .animation(.easeInOut(duration: 0.25), value: vm.lastOpponentZones?.defend)
    }

    // Note (combat v3.1): the per-side StanceBonusChipStack was removed
    // 2026-05-03 because it duplicated information already shown in the
    // matrix selection. The chip-mode derivation helpers that used to
    // live here (`opponentAttackChipMode`, `opponentDefendChipMode`) are
    // gone with it. The single surviving "intent tell" — "Enemy may
    // aim · {zone}" — is rendered as a pill in `intentLine` above the
    // predict panel and reads `vm.likelyOpponentAttack` directly.

    /// Convert each fighter's anchor bounds → normalized screen-space position,
    /// then write into the VM for VFX placement. Called from the root-attached
    /// `overlayPreferenceValue`, where `proxy.size` equals the screen size.
    private func publishAnchors(entries: [FighterAnchorKey.Entry],
                                proxy: GeometryProxy) {
        let screen = proxy.size
        guard screen.width > 0, screen.height > 0 else { return }
        for entry in entries {
            let rect = proxy[entry.bounds]
            // Aim FX at the avatar tile: card mid-x, card top third.
            let p = CGPoint(
                x: rect.midX / screen.width,
                y: (rect.minY + rect.height * 0.30) / screen.height
            )
            switch entry.side {
            case .player: vm.playerAvatarPos = p
            case .enemy:  vm.enemyAvatarPos  = p
            }
        }
    }

    // MARK: - Predict Panel (pickers + actives + bottom bar)

    @ViewBuilder
    private var predictPanel: some View {
        switch vm.phase {
        case .intro:
            // Optimistic shell: render the predict UI in disabled state so
            // the layout is identical to .predict. The thin "Connecting"
            // pill at the top of the screen carries the loading semantics.
            // No full-panel HexPulseLoader anymore — that was loader #2 of
            // the 3-loader cold-start.
            InteractivePredictView(vm: vm)
                .disabled(true)
                .opacity(0.55)
        case .unavailable:
            unavailableBanner
        case .error(let message):
            errorBanner(message: message)
        case .finished(let winnerId):
            finishedBanner(winnerId: winnerId)
        case .completing:
            HexPulseLoader(.standard, message: tr("FINALIZING", "ЗАВЕРШАЕМ"))
                .frame(maxWidth: .infinity, minHeight: 180)
        case .summary:
            // Finishing blow landed — replace the predict panel with the
            // full-battle log + CONTINUE button. Avatars (YOU/ENEMY cards)
            // above this panel stay on screen.
            BattleSummaryView(vm: vm)
        default:
            // .predict / .resolving / .reveal — controls stay mounted so layout
            // doesn't jump, but get disabled while the server is resolving.
            // Timer is integrated into the STRIKE button (TimerRingStrikeButton)
            // — no separate PredictTimerBar anymore.
            InteractivePredictView(vm: vm)
                .disabled(vm.phase.isBusy)
                .opacity(vm.phase.isBusy ? 0.6 : 1.0)
        }
    }

    // MARK: - Terminal Banners

    private func finishedBanner(winnerId: String) -> some View {
        let won = (winnerId == vm.state.attackerId)
        return VStack(spacing: LayoutConstants.spaceSM) {
            Text(won ? tr("Victory", "Победа") : tr("Defeat", "Поражение"))
                .font(DarkFantasyTheme.cinematicTitle)
                .foregroundStyle(won ? DarkFantasyTheme.gold : DarkFantasyTheme.danger)
            Text(tr("\(vm.state.strikes.count) strike\(vm.state.strikes.count == 1 ? "" : "s")", "\(vm.state.strikes.count) \(ruPlural(vm.state.strikes.count, "удар", "удара", "ударов"))"))
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
    }

    private var unavailableBanner: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Interactive mode unavailable", "Интерактивный режим недоступен"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
            Text(tr("Falling back to classic battle", "Переходим на классический бой"))
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
    }

    private func errorBanner(message: String) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Strike failed", "Удар не прошёл"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.danger)
            Text(message)
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
    }

    // MARK: - Phase Diffing

    /// `Phase` has associated values — reduce to a stable string key for `onChange`.
    private func phaseKey(_ p: InteractiveBattleViewModel.Phase) -> String {
        switch p {
        case .intro: return "intro"
        case .predict: return "predict"
        case .resolving: return "resolving"
        case .reveal: return "reveal"
        case .summary: return "summary"
        case .completing: return "completing"
        case .finished(let id): return "finished:\(id)"
        case .unavailable: return "unavailable"
        case .error(let m): return "error:\(m)"
        }
    }
}

// MARK: - Duel Fighter Card

enum DuelSide { case player, enemy }

/// Preference key that carries each fighter card's layout anchor up to the
/// screen root, so we can normalize its position into (0…1) coordinates
/// and feed the VFX/FX overlay managers.
struct FighterAnchorKey: PreferenceKey {
    struct Entry: Equatable {
        let side: DuelSide
        let bounds: Anchor<CGRect>
        // Anchor<CGRect> is not Equatable; we compare by side identity only,
        // which is enough to dedupe two player-side or two enemy-side anchors.
        static func == (lhs: Entry, rhs: Entry) -> Bool { lhs.side == rhs.side }
    }
    static var defaultValue: [Entry] = []
    static func reduce(value: inout [Entry], nextValue: () -> [Entry]) {
        value.append(contentsOf: nextValue())
    }
}

/// Shared by the dice battle screen (`DiceBattleView`) — keep internal.
struct DuelFighterCard: View {
    typealias Side = DuelSide

    @Environment(GameDataCache.self) private var cache

    let side: Side
    let profile: FighterProfile?
    let currentHp: Int
    let maxHp: Int
    var slideX: CGFloat = 0
    var flash: Bool = false
    var popups: [DamagePopup] = []
    /// When true the avatar tile renders at the compact 80pt square.
    /// Used by the `.summary` phase so the post-battle log gets the
    /// vertical room it needs without dropping the YOU/ENEMY identity.
    var compact: Bool = false
    /// Peak-verdict framing (Phase 4). `nil` for middle outcomes and any
    /// non-reveal phase — keeps the default look.
    var outcomeRole: OutcomeRole? = nil
    /// Explicit tile edge — the dice screen grows the portraits into
    /// whatever height the 3D table doesn't need. nil = 130 / compact 80.
    var tileSizeOverride: CGFloat? = nil
    /// Name and level on the portrait itself (the dice table's big tiles) instead
    /// of two text rows under it.
    var nameInside: Bool = false
    /// Dice duel (2026-12-21): no name on or under the tile — it reads beside
    /// the HP bar — and the level on a round stud on the frame, so the face
    /// shows whole (Art: "даже не видно героя").
    var nameAside: Bool = false
    /// Dice duel (Hearthstone layout, 2026-12-14): an arched portrait, taller than
    /// wide, in a gold ring — no YOU / ENEMY ribbon.
    var arched: Bool = false
    /// Tile height ÷ width.
    var tileAspect: CGFloat = 1
    /// The HP bar under the tile. The dice duel draws it beside the portrait.
    var showsHPBar: Bool = true
    /// Bumped on a hit — the tile shakes.
    var shakeTrigger: Int = 0
    /// Replaces "Lv.N Class" under the name (a dungeon boss reads "BOSS · LV N").
    var subtitleOverride: String? = nil

    private var borderColor: Color {
        side == .player ? DarkFantasyTheme.success : DarkFantasyTheme.danger
    }

    private var sideLabel: String {
        side == .player ? tr("YOU", "ТЫ") : tr("ENEMY", "ВРАГ")
    }

    /// Explicit square dimension. Replaces the previous
    /// `.aspectRatio(1, .fit) + .frame(maxWidth:)` chain — that combo
    /// was leaking the inner `AvatarImageView`'s fixed 200pt frame
    /// through aspectRatio's `.fit` proposal and producing portrait
    /// (taller-than-wide) tiles in summary on some devices. Matches
    /// the classic combat header sizing in `CombatDetailView`.
    private var tileSize: CGFloat { tileSizeOverride ?? (compact ? 80 : 130) }

    /// The painted portrait frame this fighter wears (arched duel tiles only):
    /// their own, else the standard wood-and-iron arch — bots and bosses too.
    private var frameArt: PortraitFrameArt? {
        arched ? PortraitFrameArt.worn(profile?.frame) : nil
    }

    /// The rival's arched portrait stands in the corner under the clock.
    private var isAtTop: Bool { arched && side == .enemy }

    /// The arched portraits stand at the screen's left edge: words wider than one grow to the
    /// right, and over the rival they start from his middle. "+1 ◆ Stance" used to run off
    /// the corner and over the clock (QA 2026-12-28).
    private var popupStart: Alignment {
        if isAtTop { return .leading }
        return arched ? .topLeading : .top
    }

    private var tileShape: AnyShape {
        arched ? AnyShape(DicePortraitArchShape()) : AnyShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
    }

    var body: some View {
        #if DEBUG
        let _ = BodyCount.add("portrait")
        #endif
        // Compact duel header (combat v3.1 — 2026-05-03 Variant B):
        //   • YOU/ENEMY moved from a dedicated row above the avatar into a
        //     small corner ribbon on the avatar itself (top-leading).
        //   • HP fraction "currentHp / maxHp" moved INSIDE the bar via
        //     `showTextInside: true` instead of a standalone Text below.
        // Net effect: 2 fewer rows per fighter, ~30pt vertical savings.
        VStack(spacing: LayoutConstants.spaceXS) {
            avatarTile
                // Width AND height locked (a true square unless `tileAspect` says otherwise).
                .frame(width: tileSize, height: tileSize * tileAspect)
                .overlay(alignment: .bottom) {
                    if nameInside && !nameAside { namePlate }
                }
                .modifier(DuelPortraitRim(
                    shape: tileShape,
                    arched: arched,
                    nameInside: nameInside,
                    sideColor: borderColor,
                    frameArt: frameArt,
                    tile: CGSize(width: tileSize, height: tileSize * tileAspect)
                ))
                .overlay(alignment: .bottomTrailing) {
                    if nameAside, let level = profile?.level {
                        Text("\(level)")
                            .font(DarkFantasyTheme.numeral)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .frame(width: tileSize * 0.26, height: tileSize * 0.26)
                            .background(ForgedIconPlate(kind: .round))
                            .offset(x: tileSize * 0.06, y: tileSize * 0.04)
                            .accessibilityLabel("Level \(level)")
                    }
                }
                .shadow(color: arched ? DarkFantasyTheme.gold.opacity(0.18) : .clear, radius: 6)
                .shadow(color: arched ? DarkFantasyTheme.bgAbyss.opacity(0.85) : .clear, radius: 12, y: 8)
                // YOU / ENEMY corner ribbon — replaces the old dedicated
                // side-label row above the avatar. Hidden in `.summary`
                // because the post-fight log already has its own framing
                // and the ribbon would compete with the verdict chrome.
                .overlay(alignment: .topLeading) {
                    if !compact && !arched {
                        SideLabelRibbon(text: sideLabel, color: borderColor)
                            .padding(LayoutConstants.spaceXS)
                            .allowsHitTesting(false)
                    }
                }
                // Hit flash — mirrors CombatDetailView
                .overlay(
                    tileShape
                        .fill(DarkFantasyTheme.danger.opacity(flash ? 0.35 : 0.0))
                        .allowsHitTesting(false)
                )
                .keyframeAnimator(initialValue: CGFloat.zero, trigger: shakeTrigger) { content, dx in
                    content.offset(x: dx)
                } keyframes: { _ in
                    KeyframeTrack {
                        LinearKeyframe(-5, duration: 0.07)
                        LinearKeyframe(5, duration: 0.09)
                        LinearKeyframe(-3.5, duration: 0.09)
                        LinearKeyframe(2, duration: 0.09)
                        LinearKeyframe(0, duration: 0.09)
                    }
                }
                // Floating damage / heal popups over the avatar
                .overlay(alignment: popupStart) {
                    ZStack(alignment: arched ? .leading : .center) {
                        ForEach(popups) { popup in
                            DamagePopupBubble(popup: popup, rise: isAtTop ? tileSize * tileAspect * 0.45 : 70)
                                // As wide as the tile at least, so a number stays in its middle.
                                .frame(minWidth: arched ? tileSize : nil)
                                .fixedSize()
                        }
                    }
                    .allowsHitTesting(false)
                }
                // Attacker slide-in X offset (per side)
                .offset(x: slideX)
                // Outer centering frame — keeps the tile horizontally
                // centered inside its (wider) column.
                .frame(maxWidth: .infinity)

            if !nameInside && !nameAside {
                Text(profile?.name ?? "…")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text(profileSubtitle)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            // HP bar with fraction overlaid inside (showTextInside: true).
            // The standalone `Text("\(currentHp) / \(maxHp)")` row that
            // used to sit beneath the bar is gone — that information is
            // now rendered by HPBarView itself when HP < 100%. At full HP
            // the bar reads as obviously full and the missing fraction
            // is acceptable.
            if showsHPBar {
                HPBarView(
                    currentHp: currentHp,
                    maxHp: maxHp,
                    size: .compact,
                    showTextInside: true,
                    pulseOnCritical: true
                )
            }
        }
        .opacity(outcomeOpacity)
        .shadow(color: outcomeShadowColor, radius: outcomeShadowRadius, y: 0)
        .animation(.easeOut(duration: 0.4), value: outcomeRole)
    }

    private var outcomeOpacity: Double {
        outcomeRole == .loser ? 0.72 : 1.0
    }

    // Note: the standalone hpTextColor helper was removed when the HP
    // fraction moved inside the bar (combat v3.1 — Variant B). HPBarView
    // owns its own color treatment now (canonical gradient + critical
    // pulse), so the side-tinted/hpBlood text logic is no longer needed.

    private var outcomeShadowColor: Color {
        outcomeRole == .winner ? DarkFantasyTheme.gold.opacity(0.4) : .clear
    }

    private var outcomeShadowRadius: CGFloat {
        outcomeRole == .winner ? 16 : 0
    }

    /// Name and level over a dark fade at the foot of the portrait.
    private var namePlate: some View {
        VStack(spacing: 1) {
            Text(profile?.name ?? "…")
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.6)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(profileSubtitle)
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .padding(.top, LayoutConstants.spaceLG)
        .padding(.bottom, LayoutConstants.spaceXS + 2)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.88)], startPoint: .top, endPoint: .center)
        )
        .allowsHitTesting(false)
    }

    private var profileSubtitle: String {
        if let subtitleOverride { return subtitleOverride }
        guard let profile else { return "—" }
        return tr("Lv.\(profile.level) \(profile.characterClass.displayName)", "Ур.\(profile.level) \(profile.characterClass.displayName)")
    }

    @ViewBuilder
    private var avatarTile: some View {
        ZStack {
            DarkFantasyTheme.bgSecondary
            if let profile {
                if arched { room(for: profile) }
                avatarContent(for: profile)
            } else {
                // Quiet skeleton — no spinner, no jitter. Triggers only in
                // the rare case where pre-fight cache didn't have the
                // opponent (e.g. revenge fight against a fighter not in
                // the local cache). The empty silhouette resolves the
                // moment /match/start fills in `defenderProfile`.
                AvatarSkeletonFill()
            }
        }
    }

    /// The room behind a framed fighter (Art, 2026-12-24: "no background behind
    /// the avatars"): the hall he wears, else his class's room; a boss stands in
    /// his pit, the Descent's and the Rush's mobs in their halls.
    @MainActor
    private func room(for profile: FighterProfile) -> some View {
        let size = CGSize(width: tileSize, height: tileSize * tileAspect)
        return Group {
            if let place = lairAsset(for: profile) {
                Image(place)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                HeroClassScene(characterClass: profile.characterClass, size: size, hall: profile.hall)
            }
        }
        .overlay {
            // Darker edges, so the figure stands off the wall.
            EllipticalGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.15), DarkFantasyTheme.bgAbyss.opacity(0.6)],
                center: UnitPoint(x: 0.5, y: 0.4),
                startRadiusFraction: 0.2,
                endRadiusFraction: 0.8
            )
        }
        .accessibilityHidden(true)
    }

    /// Where a PvE enemy stands; nil for heroes and bots.
    @MainActor
    private func lairAsset(for profile: FighterProfile) -> String? {
        guard side == .enemy else { return nil }
        let name: String?
        if let dungeon = EnemyPortraitResolver.dungeonId(forBossName: profile.name, cache: cache) {
            name = BossPit.asset(for: dungeon)
        } else if profile.avatar?.hasPrefix("rush2-") == true {
            name = "rush2-bg-ossuary-hall"
        } else if EnemyPortraitResolver.rushEnemyPortrait(for: profile.name) != nil {
            name = "bg-rush-combat"
        } else {
            name = nil
        }
        return name.flatMap { UIImage(named: $0) != nil ? $0 : nil }
    }

    /// Resolution order for the rendered portrait:
    ///   1. Dungeon-boss portrait by name (enemy side only)
    ///   2. Rush-mob portrait by name    (enemy side only)
    ///   3. AvatarImageView with `deterministicSeed: profile.id` so
    ///      bots without a `skinKey` still get a stable hero portrait
    ///      from the shared pool instead of falling all the way through
    ///      to the class-icon fallback.
    /// Mirrors the resolution order used in `CombatDetailView` (classic
    /// combat) so both surfaces show the same enemy art.
    @MainActor
    @ViewBuilder
    private func avatarContent(for profile: FighterProfile) -> some View {
        let isEnemy = side == .enemy
        let mirrorScale: CGFloat = isEnemy ? -1 : 1

        if isEnemy,
           let bossAsset = EnemyPortraitResolver.bossPortraitImage(for: profile.name, cache: cache),
           let bossImage = UIImage(named: bossAsset) {
            framedOrFilled(bossImage, assetName: bossAsset)
                .scaleEffect(x: mirrorScale, y: 1)
        } else if isEnemy,
                  let descentArt = profile.avatar, descentArt.hasPrefix("rush2-"),
                  let descentImage = UIImage(named: descentArt) {
            // Descent foes: the server sends the mob's own art key as its avatar.
            // Before the lookup by name: that finds the first Dungeon Rush's
            // paintings, another creature than the one on the scene (QA 2026-12-24).
            framedOrFilled(descentImage, assetName: descentArt)
                .scaleEffect(x: mirrorScale, y: 1)
        } else if isEnemy,
                  let rushAsset = EnemyPortraitResolver.rushEnemyPortrait(for: profile.name) {
            Group {
                if let rushImage = UIImage(named: rushAsset) {
                    framedOrFilled(rushImage, assetName: rushAsset)
                } else {
                    Image(rushAsset).resizable().interpolation(.high).scaledToFill()
                }
            }
            .scaleEffect(x: mirrorScale, y: 1)
        } else {
            AvatarImageView(
                skinKey: profile.avatar,
                characterClass: profile.characterClass,
                size: arched ? tileSize : 200,
                deterministicSeed: profile.id,
                showsFallbackPlate: !arched,
                standsInFrame: arched
            )
            .scaleEffect(x: mirrorScale, y: 1)
        }
    }

    /// Bosses and mobs. Framed (arched) tiles: the figure is seated under the arch
    /// (`HeadroomPortrait`); other tiles keep the cropped fill.
    @ViewBuilder
    private func framedOrFilled(_ image: UIImage, assetName: String) -> some View {
        if arched {
            HeadroomPortrait(image: image, underArch: true)
        } else {
            Image(assetName)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
        }
    }
}

// MARK: - Predict View (zone pickers + actives + commit bar)

struct InteractivePredictView: View {
    @Bindable var vm: InteractiveBattleViewModel

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            // 1+2) Pickers + Active skills OR Round Exchange log card.
            //      During .resolving / .reveal the VM publishes a
            //      `currentExchange`, which swaps the stance picker
            //      surface for the gold-bordered log card. The CTA
            //      row below morphs in lock-step.
            ZStack(alignment: .top) {
                if let exchange = vm.currentExchange {
                    InteractiveRoundLogCard(exchange: exchange) {
                        vm.dismissExchange()
                    }
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .bottom)),
                        removal:   .opacity.combined(with: .move(edge: .top))
                    ))
                } else {
                    predictControls
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .bottom)),
                            removal:   .opacity.combined(with: .move(edge: .top))
                        ))
                }
            }
            .animation(.easeInOut(duration: 0.3), value: vm.currentExchange?.id)

            // 3) Bottom bar — SKIP on the left, STRIKE (with integrated
            //    radial timer) on the right. Equal-weight so the CTAs
            //    form a balanced commit row. While a round exchange is
            //    on screen, STRIKE morphs into the locked YOUR CHOICE
            //    badge and SKIP dims to avoid double-dismiss.
            HStack(spacing: LayoutConstants.spaceSM) {
                SkipButtonWithTooltip(
                    disabled: vm.currentExchange != nil,
                    action: { vm.skipAndSubmit() }
                )
                .frame(maxWidth: .infinity)

                ZStack {
                    if vm.currentExchange == nil {
                        TimerRingStrikeButton(
                            remainingFraction: timerFraction,
                            isCritical: vm.predictTimeRemaining <= 1.5,
                            isBusy: false,
                            action: { vm.submitStrike() }
                        )
                        .transition(.opacity)
                    } else {
                        YourChoiceButton(
                            attackZone: vm.selectedAttackZone,
                            defendZone: vm.selectedDefendZone
                        )
                        .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: vm.currentExchange?.id)
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// Anatomy matrix (Strike v4 — 2026-05-03): 3-column HStack with
    /// a body silhouette in the middle so each zone tile sits next to
    /// the body part it represents. Head-tile by the head, legs-tile
    /// by the feet — players read the choice without having to parse
    /// "HEAD / CHEST / LEGS" labels.
    ///
    /// Below the matrix: Active Skills section restored to a proper
    /// titled block ("ACTIVE SKILLS · X / 3 equipped") with 3 talent
    /// slots from `ActiveSkillsHUD` plus a 4th locked consumable shell.
    /// The consumable shell is intentionally empty/disabled today — it
    /// reserves chrome and spacing for a future combat-HUD consumable
    /// path without pretending that the feature is already wired.
    @ViewBuilder
    private var predictControls: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            anatomyMatrix
            if !vm.playerActives.isEmpty {
                activesSection
            }
        }
    }

    private var anatomyMatrix: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            zoneColumn(
                title: tr("Attack", "Атака"),
                titleColor: DarkFantasyTheme.danger,
                selectedZone: vm.selectedAttackZone,
                isAttack: true,
                pick: { vm.pickAttack($0) }
            )
            BodySilhouetteView(
                attackZone: vm.selectedAttackZone,
                defendZone: vm.selectedDefendZone
            )
            .frame(width: 110)
            zoneColumn(
                title: tr("Defend", "Защита"),
                titleColor: DarkFantasyTheme.info,
                selectedZone: vm.selectedDefendZone,
                isAttack: false,
                pick: { vm.pickDefend($0) }
            )
        }
        .animation(.easeInOut(duration: 0.18), value: vm.selectedAttackZone)
        .animation(.easeInOut(duration: 0.18), value: vm.selectedDefendZone)
    }

    private func zoneColumn(title: String,
                            titleColor: Color,
                            selectedZone: InteractiveBodyZone,
                            isAttack: Bool,
                            pick: @escaping (InteractiveBodyZone) -> Void) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack {
                Text(title)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(titleColor)
                    .tracking(1.5)
                Spacer(minLength: 0)
            }
            ForEach(InteractiveBodyZone.allCases, id: \.self) { zone in
                zoneTile(
                    zone: zone,
                    isSelected: selectedZone == zone,
                    isAttack: isAttack,
                    action: { pick(zone) }
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var activesSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
                Text(tr("Active Skills", "Активные приёмы"))
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Text(tr("· \(equippedActivesCount) / 3 equipped", "· выбрано \(equippedActivesCount) / 3"))
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                Spacer(minLength: 0)
            }
            HStack(spacing: LayoutConstants.spaceSM) {
                ActiveSkillsHUD(
                    actives: vm.playerActives,
                    pendingSlot: vm.pendingActiveSlot,
                    isInteractive: true,
                    onTap: { vm.toggleActiveSlot($0) }
                )
                // 4th slot — shared `ActiveSlotTile` in `.locked` state,
                // identical chrome to the 3 talent slots above. This is a
                // bounded consumable shell, not the premium 4th talent slot
                // from the Talents tab. Today it stays non-tappable and shows
                // the padlock affordance until combat-HUD consumables ship.
                ActiveSlotTile(slotNumber: 3, state: .locked, action: {})
                    .frame(width: 56, height: 56)
            }
        }
    }

    /// Number of slots in `vm.playerActives` that are actually populated
    /// (have a `talentAction`). Drives the "X / 3 equipped" subtitle so
    /// players can see at a glance how full their loadout is.
    private var equippedActivesCount: Int {
        vm.playerActives.filter { $0.talentAction != nil }.count
    }

    private var timerFraction: Double {
        let total = InteractiveBattleViewModel.predictWindowSeconds
        guard total > 0 else { return 0 }
        return max(0, min(1, vm.predictTimeRemaining / total))
    }

    // Note (Strike v4): the old `zonePicker(title:selection:)` helper was
    // removed when the matrix flipped from 2 stacked rows (ATTACK row /
    // DEFEND row) to 2 vertical columns flanking a body silhouette.
    // The new column constructor is `zoneColumn(...)` above.

    private func zoneTile(zone: InteractiveBodyZone,
                          isSelected: Bool,
                          isAttack: Bool,
                          action: @escaping () -> Void) -> some View {
        // Combat v3.1: tile renders one big stat + plain-English label
        // sourced from the new structured `attackPrimary` / `defendPrimary`
        // helpers. The old comma-separated bonus string is gone.
        let stat = isAttack
            ? InteractiveStanceBonuses.attackPrimary(for: zone)
            : InteractiveStanceBonuses.defendPrimary(for: zone)
        return ZoneTileButton(
            zone: zone,
            isSelected: isSelected,
            isAttack: isAttack,
            statValue: stat.value,
            statLabel: stat.label,
            fallbackIcon: fallbackIconForZone(zone),
            action: action
        )
    }

    /// SF Symbol fallback used by `CachedAssetImage` if the zone asset
    /// isn't available in the bundle yet (keeps the tile from flashing
    /// a broken-image icon during a cold cache).
    private func fallbackIconForZone(_ zone: InteractiveBodyZone) -> String {
        switch zone {
        case .head: return "brain.head.profile"
        case .chest: return "heart.fill"
        case .legs: return "figure.walk"
        }
    }
}

// MARK: - Skip Button with Tooltip
//
// Wraps the `SKIP` CTA with a long-press tooltip so players learn what it
// actually does. Spec: tapping SKIP picks random zones and submits — NO
// penalty, NO damage hit, NO stamina cost. It's a "I'm not sure, just
// roll the dice" button. The tooltip makes that explicit so it stops
// reading as a scary escape-hatch with hidden downsides.

private struct SkipButtonWithTooltip: View {
    let disabled: Bool
    let action: () -> Void
    @State private var showTooltip = false

    var body: some View {
        Button(action: action) {
            Text(tr("Skip", "Пропустить"))
                .font(DarkFantasyTheme.buttonLabelCompact)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.buttonHeightLG)
        }
        .buttonStyle(SecondaryButtonStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1.0)
        .onLongPressGesture(minimumDuration: 0.35) {
            guard !disabled else { return }
            HapticManager.selection()
            showTooltip = true
        }
        .popover(isPresented: $showTooltip, arrowEdge: .top) {
            CombatInfoTooltipContent(
                title: tr("Skip", "Пропустить"),
                message: tr("Picks random attack and defense zones, then submits. No penalty — safe pick if you can't decide in time.", "Выберет случайные зоны атаки и защиты и отправит. Без штрафа: безопасный вариант, если не успеваешь решить.")
            )
            .presentationCompactAdaptation(.popover)
        }
        .accessibilityHint(Text("Long press for details"))
    }
}

// MARK: - Zone Tile Button
//
// Extracted from `zoneTile(...)` so it can own a `@State` for the long-press
// tooltip. SwiftUI view-builder methods can't own state; promoting the tile
// into a struct unlocks the popover without refactoring the parent view.

private struct ZoneTileButton: View {
    let zone: InteractiveBodyZone
    let isSelected: Bool
    let isAttack: Bool
    /// Big single stat for combat v3.1 — e.g. "+10%" / "−10%" / "+8%".
    let statValue: String
    /// Plain-English label rendered under the stat — e.g. "Damage" /
    /// "Damage taken" / "Dodge chance". Replaces the cryptic comma-
    /// separated bonus text ("OFF +10%  CRIT +5%") that used to live here.
    let statLabel: String
    let fallbackIcon: String
    let action: () -> Void

    @State private var showTooltip = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: LayoutConstants.space2XS) {
                CachedAssetImage(
                    key: InteractiveStanceBonuses.assetName(for: zone),
                    url: nil,
                    systemIcon: fallbackIcon,
                    contentMode: .fit
                )
                .frame(width: 28, height: 28)

                Text(zone.rawValue.uppercased())
                    .font(DarkFantasyTheme.badge)

                // Big stat — one cinematic-feeling number per tile, in
                // gold when selected, near-white otherwise so it remains
                // the visual anchor of the tile.
                Text(statValue)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(
                        isSelected
                            ? DarkFantasyTheme.gold
                            : DarkFantasyTheme.textPrimary
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                // Plain-English label — small, secondary. Tells the
                // player WHAT the percentage is in human language.
                Text(statLabel)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LayoutConstants.spaceSM)
            .padding(.horizontal, LayoutConstants.spaceXS)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(isSelected ? DarkFantasyTheme.gold.opacity(0.2) : DarkFantasyTheme.bgSecondary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .stroke(isSelected ? DarkFantasyTheme.gold : DarkFantasyTheme.borderSubtle,
                            lineWidth: isSelected ? 2 : 1)
            )
            .foregroundStyle(isSelected ? DarkFantasyTheme.gold : DarkFantasyTheme.textPrimary)
            .opacity(isSelected ? 1.0 : 0.85)
        }
        .buttonStyle(.plain)
        .onLongPressGesture(minimumDuration: 0.35) {
            HapticManager.selection()
            showTooltip = true
        }
        .popover(isPresented: $showTooltip, arrowEdge: .top) {
            CombatInfoTooltipContent(
                title: tooltipTitle,
                message: tooltipMessage
            )
            .presentationCompactAdaptation(.popover)
        }
        .accessibilityHint(Text("Long press for details"))
    }

    private var tooltipTitle: String {
        let channel = isAttack ? tr("ATTACK", "АТАКА") : tr("DEFENSE", "ЗАЩИТА")
        return "\(channel) · \(zone.rawValue.uppercased())"
    }

    private var tooltipMessage: String {
        isAttack
            ? InteractiveStanceBonuses.attackTooltip(for: zone)
            : InteractiveStanceBonuses.defendTooltip(for: zone)
    }
}

// MARK: - Route Wrapper

/// Thin wrapper that owns the `InteractiveBattleViewModel` lifecycle and wires
/// the terminal phases back into AppState navigation. Mounted by `AppRouter`
/// for the `.interactiveBattle` route.
///
/// Cold-start contract (combat v3.1, 2026-05-03):
/// pre-fight data is already cached when this route mounts (the player came
/// from Arena / Opponent Profile / Dungeon, so `appState.currentCharacter`
/// and the opponent row in `cache.opponents` are warm). We pass those into
/// the VM init as optimistic profiles so `InteractiveBattleView` paints the
/// duel header on the very first frame — no big "PREPARING DUEL" spinner,
/// no per-avatar loaders. Only a thin "Connecting" pill (rendered inside the
/// host view during `.intro`) signals that `/match/start` is in flight.
struct InteractiveBattleRouteView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    let characterId: String
    let opponentId: String
    let attackerMaxHp: Int
    let defenderMaxHp: Int
    let opponentType: InteractiveOpponentType
    let dungeonRunId: String?
    var revengeId: String? = nil
    var challengeId: String? = nil
    var friendCode: String? = nil
    var deedSessionId: String? = nil
    var rematchOf: String? = nil
    var rival: DuelRivalHint? = nil
    var attackerHp: Int? = nil
    var defenderHp: Int? = nil
    var live: LiveDuelEntry? = nil

    @State private var vm: DiceBattleViewModel?

    // Dice combat (2026-10-14, DICE_RUNES_DESIGN.md) replaced the zone-pick
    // predict panel: same route, same duel header, dice below.
    var body: some View {
        Group {
            if let vm {
                DiceBattleView(
                    vm: vm,
                    onFinished: { phase in
                        handleTerminal(phase, vm: vm)
                    }
                )
            } else {
                DarkFantasyTheme.bgPrimary.ignoresSafeArea()
            }
        }
        .onAppear {
            if vm == nil {
                let model = DiceBattleViewModel(
                    appState: appState,
                    attackerCharacterId: characterId,
                    defenderCharacterId: opponentId,
                    attackerMaxHp: attackerMaxHp,
                    defenderMaxHp: defenderMaxHp,
                    opponentType: opponentType,
                    dungeonRunId: dungeonRunId,
                    revengeId: revengeId,
                    challengeId: challengeId,
                    friendCode: friendCode,
                    deedSessionId: deedSessionId,
                    rematchOf: rematchOf,
                    liveEntry: live,
                    attackerProfile: optimisticAttackerProfile(),
                    defenderProfile: optimisticDefenderProfile()
                )
                model.shutCurtain = appState.shutDuelCurtain
                appState.shutDuelCurtain = nil
                if let attackerHp { model.playerHp = min(attackerHp, attackerMaxHp) }
                if let defenderHp { model.enemyHp = min(defenderHp, defenderMaxHp) }
                vm = model
            }
        }
        .onDisappear {
            vm?.cancel()
        }
        // While a duel is on the screen nobody calls the hero to another table.
        .task {
            LiveDuelCenter.shared.fightOpened()
            defer { LiveDuelCenter.shared.fightClosed() }
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(3600)) }
        }
        .navigationBarBackButtonHidden(true)
    }

    /// Build an optimistic `FighterProfile` for the player from the cached
    /// `Character` in `AppState`. Returns nil only if we somehow opened
    /// combat without a current character (defensive — shouldn't happen
    /// in normal flows because the route is gated on character selection).
    private func optimisticAttackerProfile() -> FighterProfile? {
        guard let character = appState.currentCharacter,
              character.id == characterId else { return nil }
        return FighterProfile(character: character)
    }

    /// Build an optimistic `FighterProfile` for the opponent. Looks up the
    /// id in `cache.opponents` (warm if the player came from Arena) and
    /// falls back to nil — the per-avatar skeleton handles that case
    /// without flashing a spinner.
    private func optimisticDefenderProfile() -> FighterProfile? {
        if let opp = cache.opponents.first(where: { $0.id == opponentId }) {
            return FighterProfile(opponent: opp)
        }
        // Revenge / challenge / the one who waits at a place: the rival came with the route.
        if let rival {
            return FighterProfile(id: opponentId, name: rival.name, level: rival.level,
                                  characterClass: rival.characterClass, avatar: rival.avatar)
        }
        // Dungeon boss: the boss list is bundled, so the boss can stand on
        // the stage from the first frame. Class is a placeholder — the boss
        // stage never shows it.
        if opponentType.isBoss,
           let boss = EnemyPortraitResolver.bossInfo(forOpponentId: opponentId, cache: cache) {
            return FighterProfile(id: opponentId, name: boss.name, level: boss.level,
                                  characterClass: .warrior, avatar: nil)
        }
        return nil
    }

    private func handleTerminal(_ phase: DiceBattleViewModel.Phase,
                                vm: DiceBattleViewModel) {
        switch phase {
        case .finished where vm.opponentType == .descent:
            // Descent: back to the run; it applies
            // `appState.pendingDescentResult` on reappear.
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        case .finished where vm.opponentType == .dungeonRush:
            // Rush: back to the rush screen; it applies
            // `appState.pendingRushFightResult` on reappear.
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        case .finished where vm.opponentType == .dungeonBoss:
            // Dungeon boss: back to the dungeon. `DungeonRoomViewModel`
            // applies the result on reappear and shows its own victory /
            // defeat overlay with the dungeon's progress and the next boss.
            // (This used to push the arena result screen, whose CONTINUE led
            // to the hub and never told the dungeon a boss had fallen.)
            if let data = vm.finalCombatData {
                appState.pendingDungeonBossResult = data
            } else {
                appState.showToast(tr("Match ended", "Бой окончен"), type: .info)
            }
            // Into a living world there is no slide: his room comes out of the dark.
            var back = Transaction()
            back.disablesAnimations = appState.isLivingDungeonOpen
            withTransaction(back) {
                if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
            }
        case .finished where vm.settlesInBackground:
            // Arena duel: the VM has put the result on appState already —
            // provisional until /match/complete lands, then the real one — and
            // the result screen fills the rewards in (latency pass 2026-12-17).
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
            appState.mainPath.append(AppRoute.combatResult)
        case .finished:
            if let data = vm.finalCombatData {
                // CombatResultDetailView reads appState.combatResult (NOT
                // combatData) — setting the wrong property triggers the
                // fallback "Battle Failed" error state. Set both so any
                // downstream consumer (in-progress playback vs result modal)
                // sees the final data.
                appState.combatResult = data
                appState.combatData = data
                // Nothing has put this fight's gold and XP on the hero yet
                // (a classic fight's resolve does it before its push).
                appState.combatRewardsNeedCredit = true
                if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
                appState.mainPath.append(AppRoute.combatResult)
            } else {
                appState.showToast(tr("Match ended", "Бой окончен"), type: .info)
                if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
            }
        case .unavailable:
            // /pvp/match/start returned 404 — endpoint not deployed (feature
            // flag on client but backend rolled back, or race between deploys).
            // Disable interactive combat for the rest of this session, then
            // signal ArenaDetailView to re-run the fight in classic mode for
            // the same opponent. No user-visible "unavailable" toast — the
            // fallback should be transparent.
            appState.interactiveCombatLocallyDisabled = true
            let oppId = opponentId
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
            // A revenge, a challenge, a free rematch or a place's fight must not fall back to a
            // plain ranked fight against the same player: say so, the next tap goes classic.
            if revengeId != nil || challengeId != nil || friendCode != nil || deedSessionId != nil || rematchOf != nil {
                appState.showToast(tr("Couldn't start the duel", "Дуэль не началась"), subtitle: tr("Tap it again", "Нажми ещё раз"), type: .info)
                return
            }
            // Set pending id AFTER pop so ArenaDetailView's onChange fires
            // once the arena screen is back in scope.
            if vm.opponentType == .pvp || vm.opponentType == .bot {
                appState.pendingClassicFightOpponentId = oppId
            }
        case .error(let message):
            if let note = vm.exitNote {
                // A live duel that did not come to a fight: nothing failed.
                appState.showToast(note.title, subtitle: note.subtitle, type: .info)
            } else {
                appState.showToast(tr("Match failed", "Бой сорвался"), subtitle: message, type: .error)
            }
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        default:
            break
        }
    }
}

// MARK: - Cold-Start Optimistic Shell
//
// Two tiny views that replace the 3-loader cold-start (combat v3.1, 2026-05-03):
//   • ConnectingPillStrip — thin opacity-pulse pill at the top of the screen,
//     visible only during `.intro` while /match/start is in flight. Replaces
//     the full-screen "PREPARING DUEL" HexPulseLoader.
//   • AvatarSkeletonFill  — quiet gradient fill used by DuelFighterCard when
//     a profile hasn't been resolved yet. Replaces HexPulseLoader(.compact)
//     so the avatar tile doesn't flash a spinner mid-screen.
//
// Both intentionally use only opacity-based motion (per project rule:
// no scale grow/shrink animations).

struct ConnectingPillStrip: View {
    let label: String
    @State private var dimmed: Bool = false

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Circle()
                .fill(DarkFantasyTheme.gold)
                .frame(width: 6, height: 6)
                .opacity(dimmed ? 0.3 : 1.0)
                .shadow(color: DarkFantasyTheme.gold.opacity(0.6), radius: 4, y: 0)
            Text(label.uppercased())
                .font(DarkFantasyTheme.badge)
                .tracking(1.5)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceXS)
        .background(
            Capsule()
                .fill(DarkFantasyTheme.bgPrimary.opacity(0.94))
        )
        .overlay(
            Capsule()
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                dimmed = true
            }
        }
    }
}

struct AvatarSkeletonFill: View {
    @State private var pulsed: Bool = false
    var body: some View {
        DarkFantasyTheme.bgSecondary
            .opacity(pulsed ? 0.55 : 0.85)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    pulsed = true
                }
            }
    }
}

/// Tiny corner ribbon overlaid on the duel-card avatar. Replaces the old
/// dedicated YOU/ENEMY row (combat v3.1 — Variant B). Uses side-tinted
/// fill + white text so it reads against any portrait. Sized to land
/// inside the LayoutConstants.spaceXS overlay padding without crowding
/// the portrait subject.
struct SideLabelRibbon: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.badge)
            .tracking(1.5)
            .foregroundStyle(.white)
            .padding(.horizontal, LayoutConstants.spaceXS)
            .padding(.vertical, LayoutConstants.space2XS)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(color.opacity(0.92))
            )
    }
}

// MARK: - Body Silhouette (Strike v4 anatomy layout)
//
// Stylized human silhouette rendered as pure SwiftUI Path so we ship
// without an external asset dependency. Sits in the middle column of
// the predict-screen anatomy matrix between ATK (left) and DEF (right)
// tile columns. Two soft radial glows on top show the player's current
// Hit/Guard zone selection — the head-tile lights the silhouette's
// head with a red glow when ATK·HEAD is picked, etc.
//
// Coordinate space: 100×220 viewBox (matches the prototype SVG one-to-one).
// Path scales uniformly to fit whatever frame the parent gives it.
//
// Coordinates intentionally NOT extracted into a constants table — the
// current middle-column body is a temporary generic silhouette path, not the
// eventual class-aware art asset (warrior plate, mage robes, ...). When that
// art lands this whole struct gets replaced with an Image, not refined.

private struct BodySilhouettePath: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / 100.0, rect.height / 220.0)
        let xOff = (rect.width - 100.0 * scale) / 2
        let yOff = (rect.height - 220.0 * scale) / 2
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: xOff + x * scale, y: yOff + y * scale)
        }
        var path = Path()
        // Head
        path.addEllipse(in: CGRect(
            x: xOff + (50 - 14) * scale,
            y: yOff + (22 - 17) * scale,
            width: 28 * scale, height: 34 * scale
        ))
        // Neck
        path.addRect(CGRect(
            x: xOff + 44 * scale, y: yOff + 36 * scale,
            width: 12 * scale, height: 8 * scale
        ))
        // Torso
        path.move(to: p(28, 46))
        path.addQuadCurve(to: p(72, 46), control: p(50, 42))
        path.addLine(to: p(70, 110))
        path.addQuadCurve(to: p(30, 110), control: p(50, 116))
        path.closeSubpath()
        // Left arm
        path.move(to: p(28, 48))
        path.addQuadCurve(to: p(22, 130), control: p(14, 90))
        path.addLine(to: p(30, 130))
        path.addQuadCurve(to: p(36, 56), control: p(26, 92))
        path.closeSubpath()
        // Right arm
        path.move(to: p(72, 48))
        path.addQuadCurve(to: p(78, 130), control: p(86, 90))
        path.addLine(to: p(70, 130))
        path.addQuadCurve(to: p(64, 56), control: p(74, 92))
        path.closeSubpath()
        // Left leg
        path.move(to: p(32, 110))
        path.addLine(to: p(30, 200))
        path.addLine(to: p(44, 200))
        path.addLine(to: p(48, 116))
        path.closeSubpath()
        // Right leg
        path.move(to: p(68, 110))
        path.addLine(to: p(70, 200))
        path.addLine(to: p(56, 200))
        path.addLine(to: p(52, 116))
        path.closeSubpath()
        // Feet
        path.addEllipse(in: CGRect(
            x: xOff + (36 - 8) * scale,
            y: yOff + (206 - 4) * scale,
            width: 16 * scale, height: 8 * scale
        ))
        path.addEllipse(in: CGRect(
            x: xOff + (64 - 8) * scale,
            y: yOff + (206 - 4) * scale,
            width: 16 * scale, height: 8 * scale
        ))
        return path
    }
}

// Note (combat v3.1 unification): the inline `EmptyConsumableSlot`
// struct that briefly lived here was a duplicate of the talents-page
// empty-slot chrome. It's gone — the Strike screen now uses the
// shared `ActiveSlotTile(state: .locked)` from `Views/Components/`
// for its 4th slot, matching the 3 talent slots above pixel-for-pixel.

struct BodySilhouetteView: View {
    let attackZone: InteractiveBodyZone
    let defendZone: InteractiveBodyZone

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(DarkFantasyTheme.bgPrimary.opacity(0.5))
                .overlay(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                )
            BodySilhouettePath()
                .fill(DarkFantasyTheme.bgPrimary)
            BodySilhouettePath()
                .stroke(DarkFantasyTheme.borderStrong, lineWidth: 1.2)
            zoneGlow(zone: attackZone, color: DarkFantasyTheme.danger)
            zoneGlow(zone: defendZone, color: DarkFantasyTheme.info)
        }
        .clipped()
        .accessibilityHidden(true)
    }

    /// Soft radial glow positioned over the body region the player has
    /// currently chosen for ATK or DEF. Uses the same 100×220 viewBox
    /// math as the silhouette so the glow lands on the correct body part
    /// regardless of frame size.
    private func zoneGlow(zone: InteractiveBodyZone, color: Color) -> some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / 100.0, geo.size.height / 220.0)
            let xOff = (geo.size.width - 100.0 * scale) / 2
            let yOff = (geo.size.height - 220.0 * scale) / 2
            let center: CGPoint = {
                switch zone {
                case .head:  return CGPoint(x: xOff + 50 * scale, y: yOff + 22 * scale)
                case .chest: return CGPoint(x: xOff + 50 * scale, y: yOff + 78 * scale)
                case .legs:  return CGPoint(x: xOff + 50 * scale, y: yOff + 158 * scale)
                }
            }()
            let glowSize: CGSize = {
                switch zone {
                case .head:  return CGSize(width: 50 * scale, height: 50 * scale)
                case .chest: return CGSize(width: 70 * scale, height: 70 * scale)
                case .legs:  return CGSize(width: 70 * scale, height: 100 * scale)
                }
            }()
            RadialGradient(
                colors: [color.opacity(0.55), color.opacity(0.0)],
                center: .center,
                startRadius: 0,
                endRadius: max(glowSize.width, glowSize.height) / 2
            )
            .frame(width: glowSize.width, height: glowSize.height)
            .position(center)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Inline Micro Log
//
// A compact auto-expiring ticker shown above the predict panel. Each entry
// lives for `MicroLogEntry.ttl` then fades out. The view owns a timer that
// re-renders once every 0.3s so stale entries visibly drop even when the VM
// isn't publishing new state.

struct InteractiveMicroLogView: View {
    let entries: [MicroLogEntry]

    /// Ticking `now` so fade-out opacity recomputes without a VM prod.
    @State private var now: Date = Date()

    /// Only the entries still within their TTL — keeps the strip from
    /// showing yesterday's round when the player sits idle in `.predict`.
    private var visible: [MicroLogEntry] {
        entries.filter { now.timeIntervalSince($0.createdAt) < MicroLogEntry.ttl }
    }

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            ForEach(visible) { entry in
                MicroLogRow(entry: entry, now: now)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .bottom)),
                        removal:   .opacity.combined(with: .move(edge: .top))
                    ))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .animation(.easeInOut(duration: 0.2), value: visible.map(\.id))
        .onAppear { startTicker() }
    }

    /// Periodic clock tick — cheap way to drive opacity fade without
    /// pushing extra state into the VM. Stops when the view disappears.
    private func startTicker() {
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(300))
                await MainActor.run { now = Date() }
            }
        }
    }
}

private struct MicroLogRow: View {
    let entry: MicroLogEntry
    let now: Date

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(sideTag)
                .font(DarkFantasyTheme.badge)
                .tracking(1.5)
                .foregroundStyle(sideColor)
                .frame(width: 46, alignment: .leading)

            Text(entry.zoneLabel)
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: LayoutConstants.space2XS)

            Text(resultLabel)
                .font(DarkFantasyTheme.badge)
                .foregroundStyle(resultColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.vertical, LayoutConstants.space2XS)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .fill(DarkFantasyTheme.bgSecondary.opacity(0.4))
        )
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(sideColor)
                .frame(width: 2)
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
        }
        .opacity(opacity)
    }

    private var sideTag: String {
        entry.side == .you ? tr("YOU", "ТЫ") : tr("ENEMY", "ВРАГ")
    }

    private var sideColor: Color {
        entry.side == .you ? DarkFantasyTheme.success : DarkFantasyTheme.danger
    }

    /// Entry fades out over the last 0.6s of its TTL so it doesn't snap away.
    private var opacity: Double {
        let age = now.timeIntervalSince(entry.createdAt)
        let fadeStart = MicroLogEntry.ttl - 0.6
        if age <= fadeStart { return 1.0 }
        let remaining = max(0, MicroLogEntry.ttl - age)
        return max(0, min(1, remaining / 0.6))
    }

    private var resultLabel: String {
        switch entry.kind {
        case .hit:   return tr("\(entry.damage) DMG", "\(entry.damage) УРОН")
        case .crit:  return tr("\(entry.damage) CRIT!", "\(entry.damage) КРИТ!")
        case .block: return tr("BLOCKED", "БЛОК")
        case .dodge: return tr("DODGED", "УКЛОН")
        case .miss:  return tr("MISS", "ПРОМАХ")
        }
    }

    private var resultColor: Color {
        switch entry.kind {
        case .hit:   return DarkFantasyTheme.textPrimary
        case .crit:  return DarkFantasyTheme.gold
        case .block: return DarkFantasyTheme.info
        case .dodge: return DarkFantasyTheme.textTertiary
        case .miss:  return DarkFantasyTheme.textTertiary
        }
    }
}

/// The rim of a portrait tile. Arched duel tiles always get a painted frame (the
/// standard one at least); other tiles keep the side-coloured ring with a gold
/// edge (green you, red enemy). With a painted frame: the portrait is cut to the
/// frame's window and the arch is drawn over it, and no coloured line inside (Art,
/// 2026-12-29): you stand at the bottom, the enemy at the top with a red name.
private struct DuelPortraitRim: ViewModifier {
    let shape: AnyShape
    let arched: Bool
    let nameInside: Bool
    let sideColor: Color
    let frameArt: PortraitFrameArt?
    let tile: CGSize

    @ViewBuilder
    func body(content: Content) -> some View {
        if let frameArt {
            content
                // The frame's own window mask cuts the portrait (the arch shape is a
                // little tighter than some windows and would leave a gap).
                .clipped()
                .portraitFrame(frameArt, tile: tile)
        } else {
            content
                .overlay(
                    shape.stroke(sideColor, lineWidth: arched ? 6 : (nameInside ? 3 : 2))
                )
                .clipShape(shape)
                .overlay(
                    shape
                        .stroke(DarkFantasyTheme.gold.opacity(arched ? 0.85 : (nameInside ? 0.55 : 0)), lineWidth: arched ? 2 : 1)
                        .padding(arched ? -1 : -1.5)
                )
                .overlay {
                    if arched {
                        shape.stroke(DarkFantasyTheme.bgAbyss, lineWidth: 3).padding(-3.5)
                    }
                }
        }
    }
}
