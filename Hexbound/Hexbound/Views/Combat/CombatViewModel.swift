import SwiftUI

@MainActor @Observable
final class CombatViewModel {
    let appState: AppState
    let combatData: CombatData

    // Fighter state
    var playerHp: Int
    var enemyHp: Int
    let playerMaxHp: Int
    let enemyMaxHp: Int

    // Turn / Round state
    var currentTurnIndex = -1
    var totalTurns: Int
    var currentRound = 0
    var turnLabel = tr("Preparing...", "Готовимся...")
    var turnLabelColor: Color = DarkFantasyTheme.textSecondary

    // Current action display
    var currentAttackZone: String?
    var currentDefendZone: String?

    // Combat log entries for display
    var visibleLogEntries: [CombatLogEntry] = []

    // Animation state
    var playerSlideX: CGFloat = 0
    var enemySlideX: CGFloat = 0
    var playerFlash = false
    var enemyFlash = false
    var playerStatuses: [StatusEffect] = []
    var enemyStatuses: [StatusEffect] = []
    var damagePopups: [DamagePopup] = []

    // Control
    var speedMode = 0 // 0 = 1x, 1 = 2x
    var isPlaying = false
    var isFinished = false
    var skipRequested = false
    var isNavigatingToResult = false

    // VFX
    let vfxManager = CombatVFXManager()
    let fxImageManager = CombatFXImageManager()

    // Callbacks — combat event types for screen shake + haptics
    enum CombatEventType { case hit, crit, block, dodge, miss }
    var onCombatEvent: ((_ event: CombatEventType) -> Void)?


    var speedMultiplier: Double {
        speedMode == 1 ? 0.5 : 1.0
    }

    var speedLabel: String {
        speedMode == 0 ? "1x" : "2x"
    }

    init(appState: AppState, combatData: CombatData) {
        self.appState = appState
        self.combatData = combatData
        self.playerHp = combatData.player.currentHp ?? combatData.player.maxHp
        self.enemyHp = combatData.enemy.currentHp ?? combatData.enemy.maxHp
        self.playerMaxHp = combatData.player.maxHp
        self.enemyMaxHp = combatData.enemy.maxHp
        self.totalTurns = combatData.combatLog.count
    }

    // MARK: - Playback

    func play() async {
        guard !isPlaying else { return }
        isPlaying = true

        #if DEBUG
        print("[COMBAT] play() started — \(combatData.combatLog.count) turns to animate, Task.isCancelled=\(Task.isCancelled)")
        #endif

        // Small initial delay so the first frame settles before turn 1
        // (non-critical — if cancelled, continue to loop). Was 0.5 s.
        try? await Task.sleep(for: .seconds(0.2))

        for i in 0..<combatData.combatLog.count {
            if skipRequested || Task.isCancelled {
                #if DEBUG
                print("[COMBAT] play() breaking at turn \(i): skipRequested=\(skipRequested), Task.isCancelled=\(Task.isCancelled)")
                #endif
                break
            }

            currentTurnIndex = i
            let turn = combatData.combatLog[i]
            let isPlayerAttacking = turn.attackerId == combatData.player.id

            // Update round (every 2 turns = 1 round, or each turn is a round)
            currentRound = (i / 2) + 1

            // Update turn label — show attack vs defense context
            withAnimation(MotionConstants.snappy) {
                if isPlayerAttacking {
                    turnLabel = tr("YOUR ATTACK", "ТВОЯ АТАКА")
                    turnLabelColor = DarkFantasyTheme.danger
                } else {
                    turnLabel = tr("YOUR DEFENSE", "ТВОЯ ЗАЩИТА")
                    turnLabelColor = DarkFantasyTheme.info
                }
            }

            // Update action zones
            withAnimation(MotionConstants.snappy) {
                currentAttackZone = turn.targetZone?.uppercased()
                currentDefendZone = turn.defendZone?.uppercased()
            }

            // Animate this turn
            await animateTurn(turn, isPlayerAttacking: isPlayerAttacking)

            // Add to visible combat log
            addLogEntry(turn, isPlayerAttacking: isPlayerAttacking)

            // Inter-turn delay
            if !skipRequested {
                try? await Task.sleep(for: .seconds(0.3 * speedMultiplier))
            }
        }

        // Combat finished (guard against double call when skip() already called finishCombat)
        if !isFinished { finishCombat() }
    }

    private func animateTurn(_ turn: CombatLog, isPlayerAttacking: Bool) async {
        guard !Task.isCancelled else { return }
        let sm = speedMultiplier

        // Defender position (normalized 0-1) for VFX placement
        let defenderX: CGFloat = isPlayerAttacking ? 0.75 : 0.25
        let defenderY: CGFloat = 0.28
        let attackerX: CGFloat = isPlayerAttacking ? 0.25 : 0.75

        // 1. Attacker slides forward
        withAnimation(.easeOut(duration: 0.15 * sm)) {
            if isPlayerAttacking {
                playerSlideX = 40
            } else {
                enemySlideX = -40
            }
        }
        try? await Task.sleep(for: .seconds(0.15 * sm))

        // Positions for FX image overlay
        let defenderPos = CGPoint(x: defenderX, y: defenderY)
        let attackerPos = CGPoint(x: attackerX, y: defenderY)

        // 2. Hit effects + VFX + SFX + PNG FX
        // Get PNG FX descriptor for this turn (always computed regardless of branch)
        let fxDescriptor = CombatFXAssetMap.fxForTurn(turn, isPlayerAttacking: isPlayerAttacking)

        if turn.isDodge {
            // Dodge VFX on defender
            vfxManager.trigger(.dodge, at: CGPoint(x: defenderX, y: defenderY), speed: sm)
            SFXManager.shared.play(.combatDodge)
            // PNG: fullscreen DODGE text
            if let fx = fxDescriptor {
                fxImageManager.trigger(fx, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
            }
            onCombatEvent?(.dodge)
        } else if turn.isMiss {
            // Miss VFX on defender
            vfxManager.trigger(.miss, at: CGPoint(x: defenderX, y: defenderY), speed: sm)
            SFXManager.shared.play(.combatMiss)
            // PNG: fullscreen MISS text
            if let fx = fxDescriptor {
                fxImageManager.trigger(fx, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
            }
            onCombatEvent?(.miss)
        } else if turn.isBlocked {
            // Block VFX + mild flash
            vfxManager.trigger(.block, at: CGPoint(x: defenderX, y: defenderY), speed: sm)
            SFXManager.shared.play(.combatBlock)
            // PNG: shield on defender avatar
            if let fx = fxDescriptor {
                fxImageManager.trigger(fx, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
            }
            withAnimation(.easeInOut(duration: 0.1)) {
                if isPlayerAttacking { enemyFlash = true } else { playerFlash = true }
            }
            onCombatEvent?(.block)
            try? await Task.sleep(for: .seconds(0.1 * sm))
            withAnimation(.easeInOut(duration: 0.1)) {
                enemyFlash = false
                playerFlash = false
            }
        }

        if !turn.isMiss && !turn.isDodge && !turn.isBlocked && turn.damage > 0 {
            // Damage VFX — map from CombatLog
            let vfxType = VFXEffectType.from(turn)
            vfxManager.trigger(vfxType, at: CGPoint(x: defenderX, y: defenderY), speed: sm)
            SFXManager.shared.play(SFX.from(vfxType: vfxType))
            // PNG: damage FX on defender (+ crit fullscreen text if crit)
            if let fx = fxDescriptor {
                fxImageManager.trigger(fx, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
            }

            // Flash on defender + screen shake
            withAnimation(.easeInOut(duration: 0.1)) {
                if isPlayerAttacking {
                    enemyFlash = true
                } else {
                    playerFlash = true
                }
            }
            onCombatEvent?(turn.isCrit ? .crit : .hit)
            try? await Task.sleep(for: .seconds(0.15 * sm))
            withAnimation(.easeInOut(duration: 0.1)) {
                enemyFlash = false
                playerFlash = false
            }
        }

        // 3. Damage popup
        spawnDamagePopup(turn: turn, isPlayerAttacking: isPlayerAttacking)

        // 4. Update HP
        // Heal VFX (trigger outside withAnimation)
        if let heal = turn.heal, heal > 0 {
            vfxManager.trigger(.heal, at: CGPoint(x: attackerX, y: defenderY), speed: sm)
            SFXManager.shared.play(.combatHeal)
            // PNG: heal FX on attacker
            let healFX = CombatFXAssetMap.healFX()
            fxImageManager.trigger(healFX, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
        }

        withAnimation(.easeInOut(duration: 0.3 * sm)) {
            if isPlayerAttacking {
                enemyHp = max(0, enemyHp - turn.damage)
            } else {
                playerHp = max(0, playerHp - turn.damage)
            }

            // Heal HP
            if let heal = turn.heal, heal > 0 {
                if isPlayerAttacking {
                    playerHp = min(playerMaxHp, playerHp + heal)
                } else {
                    enemyHp = min(enemyMaxHp, enemyHp + heal)
                }
            }
        }
        try? await Task.sleep(for: .seconds(0.3 * sm))

        // 5. Status effect + VFX + SFX
        if let status = turn.statusApplied, !status.isEmpty {
            vfxManager.trigger(.statusProc(status), at: CGPoint(x: defenderX, y: defenderY), speed: sm)
            SFXManager.shared.play(.combatPoison)
            // PNG: status FX on defender
            let statusFX = CombatFXAssetMap.statusFX(status)
            fxImageManager.trigger(statusFX, defenderPos: defenderPos, attackerPos: attackerPos, speed: sm)
            let effect = StatusEffect(name: status)
            withAnimation(.easeIn(duration: 0.2)) {
                if isPlayerAttacking {
                    if !enemyStatuses.contains(where: { $0.name == status }) {
                        enemyStatuses.append(effect)
                    }
                } else {
                    if !playerStatuses.contains(where: { $0.name == status }) {
                        playerStatuses.append(effect)
                    }
                }
            }
        }

        // 6. Attacker slides back
        withAnimation(.easeIn(duration: 0.15 * sm)) {
            playerSlideX = 0
            enemySlideX = 0
        }
        try? await Task.sleep(for: .seconds(0.15 * sm))
    }

    private func spawnDamagePopup(turn: CombatLog, isPlayerAttacking: Bool) {
        let popup: DamagePopup
        if turn.isMiss {
            popup = DamagePopup(text: tr("Missed!", "Мимо!"), color: DarkFantasyTheme.textTertiary, isCrit: false, onDefender: !isPlayerAttacking)
        } else if turn.isDodge {
            popup = DamagePopup(text: tr("Dodged!", "Уклон!"), color: DarkFantasyTheme.textTertiary, isCrit: false, onDefender: !isPlayerAttacking)
        } else {
            let text = turn.isCrit ? "\(turn.damage)!" : "\(turn.damage)"
            let dmgStyle = DamageTypeStyle(from: turn.damageType)
            let color = dmgStyle.color
            popup = DamagePopup(text: text, color: color, isCrit: turn.isCrit, onDefender: !isPlayerAttacking)
        }

        // Cap concurrent popups to prevent GPU overload
        if damagePopups.count >= 5 {
            damagePopups.removeFirst()
        }
        damagePopups.append(popup)

        // Heal popup
        if let heal = turn.heal, heal > 0 {
            if damagePopups.count >= 5 {
                damagePopups.removeFirst()
            }
            let healPopup = DamagePopup(text: "+\(heal)", color: DarkFantasyTheme.success, isCrit: false, onDefender: isPlayerAttacking)
            damagePopups.append(healPopup)
        }

        // Auto-remove after animation
        let popupId = popup.id
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.0))
            damagePopups.removeAll { $0.id == popupId }
        }
    }

    private func addLogEntry(_ turn: CombatLog, isPlayerAttacking: Bool) {
        let attackerName = isPlayerAttacking ? combatData.player.characterName : combatData.enemy.characterName
        let zone = turn.targetZone?.capitalized ?? tr("Body", "Грудь")
        let dmgStyle = DamageTypeStyle(from: turn.damageType)
        let actionVerb = turn.skillUsed ?? "attacks"

        let entry: CombatLogEntry
        if turn.isDodge {
            entry = CombatLogEntry(
                text: "\(attackerName) \(actionVerb) \(zone)",
                result: tr("Dodged!", "Уклон!"),
                resultColor: DarkFantasyTheme.textTertiary,
                damageTypeLabel: nil,
                damageTypeIcon: nil,
                damageTypeColor: nil
            )
        } else if turn.isMiss {
            entry = CombatLogEntry(
                text: "\(attackerName) \(actionVerb) \(zone)",
                result: tr("Missed!", "Мимо!"),
                resultColor: DarkFantasyTheme.textTertiary,
                damageTypeLabel: nil,
                damageTypeIcon: nil,
                damageTypeColor: nil
            )
        } else if turn.isBlocked {
            entry = CombatLogEntry(
                text: "\(attackerName) \(actionVerb) \(zone)",
                result: tr("Blocked! -\(turn.damage)", "Блок! -\(turn.damage)"),
                resultColor: DarkFantasyTheme.info,
                damageTypeLabel: dmgStyle.label,
                damageTypeIcon: dmgStyle.icon,
                damageTypeColor: dmgStyle.color
            )
        } else if turn.isCrit {
            entry = CombatLogEntry(
                text: "\(attackerName) \(actionVerb) \(zone)",
                result: tr("Critical! -\(turn.damage)", "Крит! -\(turn.damage)"),
                resultColor: dmgStyle.color,
                damageTypeLabel: dmgStyle.label,
                damageTypeIcon: dmgStyle.icon,
                damageTypeColor: dmgStyle.color
            )
        } else {
            entry = CombatLogEntry(
                text: "\(attackerName) \(actionVerb) \(zone)",
                result: "-\(turn.damage)",
                resultColor: dmgStyle.color,
                damageTypeLabel: dmgStyle.label,
                damageTypeIcon: dmgStyle.icon,
                damageTypeColor: dmgStyle.color
            )
        }

        withAnimation(.easeIn(duration: 0.2)) {
            visibleLogEntries.append(entry)
        }
    }

    func skip() {
        skipRequested = true
        // Instantly apply all remaining turns
        for i in max(0, currentTurnIndex + 1)..<combatData.combatLog.count {
            let turn = combatData.combatLog[i]
            let isPlayerAttacking = turn.attackerId == combatData.player.id
            if isPlayerAttacking {
                enemyHp = max(0, enemyHp - turn.damage)
            } else {
                playerHp = max(0, playerHp - turn.damage)
            }
            if let heal = turn.heal, heal > 0 {
                if isPlayerAttacking {
                    playerHp = min(playerMaxHp, playerHp + heal)
                } else {
                    enemyHp = min(enemyMaxHp, enemyHp + heal)
                }
            }
            addLogEntry(turn, isPlayerAttacking: isPlayerAttacking)
        }
        currentTurnIndex = combatData.combatLog.count - 1
        currentRound = (currentTurnIndex / 2) + 1
        damagePopups.removeAll()
        vfxManager.clearAll()
        fxImageManager.clearAll()
        finishCombat()
    }

    /// Forfeit: skip to end, result already determined server-side.
    /// The user sees the defeat screen immediately.
    func forfeit() {
        skip()
    }

    func toggleSpeed() {
        speedMode = speedMode == 0 ? 1 : 0
    }

    /// BUG-19 (QA 2026-04-10): Previously `finishCombat` committed the
    /// VICTORY/DEFEAT label from `combatData.result.isWin` — the CLIENT-side
    /// simulation verdict. `goToResult()` then merged the SERVER verdict into
    /// `combatData.result.isWin` via `resolveResult.serverWinnerId`, and if the
    /// two disagreed, the combat screen animated "Victory!" but the rewards
    /// screen showed "DEFEAT, -15 rating". Classic server-authoritative
    /// violation: the client never should have rendered a verdict the server
    /// hadn't confirmed.
    ///
    /// New flow: for server-authoritative sources (pvp/arena/challenge) we
    /// show a neutral "RESOLVING..." label and poll `appState.resolveResult`
    /// (max ~5s). As soon as it lands we render the SERVER verdict. Dungeon
    /// sources keep the old instant-label behavior because dungeon combat
    /// results come from the initial `/dungeons/fight` response and there is
    /// no separate resolve step that can diverge.
    private func finishCombat() {
        isFinished = true
        isPlaying = false
        SFXManager.shared.play(.combatDeath)

        // BUG-FIX: If play() was cancelled or skipped before animating any
        // turns, populate the log and apply final HP so the screen isn't stuck
        // with empty log + full HP bars.
        if visibleLogEntries.isEmpty && !combatData.combatLog.isEmpty {
            #if DEBUG
            print("[COMBAT] finishCombat fallback: populating \(combatData.combatLog.count) log entries that were never animated")
            #endif
            for i in 0..<combatData.combatLog.count {
                let turn = combatData.combatLog[i]
                let isPlayerAttacking = turn.attackerId == combatData.player.id
                if isPlayerAttacking {
                    enemyHp = max(0, enemyHp - turn.damage)
                } else {
                    playerHp = max(0, playerHp - turn.damage)
                }
                if let heal = turn.heal, heal > 0 {
                    if isPlayerAttacking {
                        playerHp = min(playerMaxHp, playerHp + heal)
                    } else {
                        enemyHp = min(enemyMaxHp, enemyHp + heal)
                    }
                }
                addLogEntry(turn, isPlayerAttacking: isPlayerAttacking)
            }
            currentTurnIndex = combatData.combatLog.count - 1
            currentRound = (currentTurnIndex / 2) + 1
        }

        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            currentAttackZone = nil
            currentDefendZone = nil
        }

        if isServerAuthoritativeSource {
            // If the server resolve has already landed (fast network), apply
            // it immediately. Otherwise show a neutral label and wait.
            if let resolve = appState.resolveResult {
                applyServerVerdict(resolve)
            } else {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                    turnLabel = tr("RESOLVING...", "СЧИТАЕМ...")
                    turnLabelColor = DarkFantasyTheme.textSecondary
                }
                Task { [weak self] in
                    guard let self else { return }
                    // Poll up to ~5s — 10 × 500ms. This matches the 1.5s wait
                    // loop in goToResult() but with extra headroom because we
                    // commit to a visible label, not just a navigation decision.
                    for _ in 0..<10 {
                        try? await Task.sleep(for: .milliseconds(500))
                        if let resolve = self.appState.resolveResult {
                            self.applyServerVerdict(resolve)
                            return
                        }
                    }
                    // Hard timeout — server never responded. Fall back to the
                    // client sim so the screen isn't stuck on "RESOLVING...".
                    // goToResult() will still try to reconcile via its own
                    // wait loop before navigating; on permanent failure the
                    // rewards screen shows the optimistic client verdict and
                    // the next refresh corrects any server-side side effects.
                    self.applyClientFallbackVerdict()
                }
            }
        } else {
            // Dungeon / legacy flows — label is authoritative from the
            // initial combat response, no async resolve involved.
            applyClientFallbackVerdict()
        }
    }

    private var isServerAuthoritativeSource: Bool {
        switch combatData.source {
        case "pvp", "arena", "challenge": true
        default: false
        }
    }

    private func applyServerVerdict(_ resolve: ResolveResult) {
        let serverIsWin = resolve.serverWinnerId == combatData.player.id
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            turnLabel = serverIsWin ? tr("Victory!", "Победа!") : tr("Defeat", "Поражение")
            turnLabelColor = serverIsWin ? DarkFantasyTheme.goldBright : DarkFantasyTheme.danger
        }
    }

    private func applyClientFallbackVerdict() {
        let isWin = combatData.result.isWin
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            turnLabel = isWin ? tr("Victory!", "Победа!") : tr("Defeat", "Поражение")
            turnLabelColor = isWin ? DarkFantasyTheme.goldBright : DarkFantasyTheme.danger
        }
    }

    func goToResult() async {
        if combatData.source == "dungeon" || combatData.source == "dungeon_rush" {
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
            return
        }

        isNavigatingToResult = true
        defer { isNavigatingToResult = false }

        // Wait briefly for resolve result if not yet available (max ~1.5s).
        // Polled every 100 ms (was 500 ms) so the result screen opens as
        // soon as the server answers instead of on the next half-second.
        if appState.resolveResult == nil {
            for _ in 0..<15 {
                try? await Task.sleep(for: .milliseconds(100))
                if appState.resolveResult != nil { break }
            }
        }

        // Merge server-verified rewards if resolve has completed
        if let resolve = appState.resolveResult {
            // Use SERVER winner to determine isWin (anti-cheat)
            let serverIsWin = resolve.serverWinnerId == combatData.player.id
            let clientIsWin = combatData.result.isWin

            // Inform player when server verdict differs from client prediction
            if serverIsWin != clientIsWin {
                let msg = serverIsWin
                    ? tr("Server verified: you won!", "Сервер подтвердил: победа твоя!")
                    : tr("Server verified: opponent won", "Сервер подтвердил: победил соперник")
                appState.showToast(msg, subtitle: tr("Battle result confirmed by server", "Итог боя подтверждён сервером"), type: .info)
            }

            let mergedResult = CombatResultInfo(
                isWin: serverIsWin,
                winnerId: resolve.serverWinnerId,
                goldReward: resolve.goldReward,
                xpReward: resolve.xpReward,
                turnsTaken: combatData.result.turnsTaken,
                ratingChange: resolve.ratingChange,
                // Combat V2 D-1: server now exposes absolute rating bounds.
                // Nil-safe — pre-D-1 backends still decode and the END
                // RewardsBlock falls back to delta-only.
                ratingBefore: resolve.ratingBefore,
                ratingAfter: resolve.ratingAfter,
                tierChange: resolve.tierChange,
                firstWinBonus: resolve.firstWinBonus,
                leveledUp: resolve.leveledUp,
                newLevel: resolve.newLevel,
                statPointsAwarded: resolve.statPointsAwarded,
                passivePointsAwarded: resolve.passivePointsAwarded
            )
            appState.combatResult = CombatData(
                player: combatData.player,
                enemy: combatData.enemy,
                combatLog: combatData.combatLog,
                result: mergedResult,
                rewards: nil,
                source: combatData.source
            )
        } else {
            // Resolve failed/timed out — use optimistic client data
            appState.combatResult = combatData
        }

        // A classic fight: its resolve credits the hero (applyResolveToCharacter).
        appState.combatRewardsNeedCredit = false
        appState.mainPath.append(AppRoute.combatResult)
    }
}

// MARK: - Models

struct DamagePopup: Identifiable {
    let id = UUID()
    let text: String
    let color: Color
    let isCrit: Bool
    let onDefender: Bool
}

struct StatusEffect: Identifiable {
    let id = UUID()
    let name: String

    var abbreviation: String {
        name.capitalized
    }

    var icon: String {
        switch name.lowercased() {
        case "bleed": "drop.fill"
        case "burn": "flame.fill"
        case "stun": "bolt.fill"
        case "poison": GameIcon.poison
        case "freeze": "snowflake"
        default: "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch name.lowercased() {
        case "bleed": DarkFantasyTheme.danger
        case "burn": DarkFantasyTheme.stamina
        case "stun": DarkFantasyTheme.goldBright
        case "poison": DarkFantasyTheme.success
        case "freeze": DarkFantasyTheme.info
        default: DarkFantasyTheme.textSecondary
        }
    }
}

struct CombatLogEntry: Identifiable {
    let id = UUID()
    let text: String
    let result: String
    let resultColor: Color
    let damageTypeLabel: String?
    let damageTypeIcon: String?
    let damageTypeColor: Color?
}

enum DamageTypeStyle {
    case physical, magical, poison, trueDamage, unknown

    init(from string: String?) {
        switch string?.lowercased() {
        case "physical": self = .physical
        case "magical":  self = .magical
        case "poison":   self = .poison
        case "true_damage": self = .trueDamage
        default: self = .unknown
        }
    }

    var color: Color {
        switch self {
        case .physical:   DarkFantasyTheme.stamina
        case .magical:    DarkFantasyTheme.info
        case .poison:     DarkFantasyTheme.success
        case .trueDamage: .white
        case .unknown:    DarkFantasyTheme.danger
        }
    }

    var label: String {
        switch self {
        case .physical: tr("Physical", "Физический")
        case .magical:  tr("Magic", "Магия")
        case .poison:   tr("Poison", "Яд")
        case .trueDamage: tr("True", "Чистый")
        case .unknown:  tr("Damage", "Урон")
        }
    }

    var icon: String {
        switch self {
        case .physical:   "figure.fencing"
        case .magical:    "wand.and.stars"
        case .poison:     GameIcon.poison
        case .trueDamage: "bolt.fill"
        case .unknown:    "burst.fill"
        }
    }
}
