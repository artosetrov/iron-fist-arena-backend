import SwiftUI

extension BattleResultCardView {
    func runAnimationSequence() {
        // Back from the hero's screen ("Spend Points") the card appears again. It has
        // told its story: a second run hid the rewards and never showed them (QA 2026-12-28).
        guard !rewardsStarted else { return }

        // Reset per-item reward visibility for staggered reveal
        goldItemVisible = false
        xpItemVisible = false
        ratingItemVisible = false
        showFirstWinRibbon = false
        showFirstWinSeal = false
        showFirstWinStruck = false

        // ── 0.0s — Screen flash + card scales in ──
        screenFlashOpacity = config.isVictory ? 0.4 : 0.25
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            screenFlashOpacity = 0
        }
        withAnimation(MotionConstants.dramatic) {
            showCard = true
        }

        // ── 0.25s — Title SLAMS in (scale 2.5→1.0 with bounce) ──
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.fast) {
            if config.isVictory {
                HapticManager.heavy()
            } else {
                HapticManager.defeat()
            }
            withAnimation(MotionConstants.springBouncy) {
                showTitle = true
            }
        }

        // ── 0.4s — Defeat shake / Victory burst ──
        if config.isVictory {
            DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.normal) {
                showRewardBurst = true
                HapticManager.victory()
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.normal) {
                shakeSequence()
                HapticManager.shake()
            }
        }

        // ── 0.25s — Spoils card: the rival's coffin falls, is nailed shut, the cross slams ──
        if config.spoils != nil { playCoffin() }

        // ── 0.5s — Victory stars stagger reveal ──
        // Reveal all slots (earned + missed) so players see what they missed.
        // Earned slots trigger a medium haptic + gold glow; missed slots just fade in.
        if let conditions = config.starConditions, config.isVictory, !conditions.isEmpty {
            for i in 0..<conditions.count {
                let cond = conditions[i]
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + Double(i) * 0.28) {
                    withAnimation(.spring(response: 0.55, dampingFraction: 0.55)) {
                        revealedStars = i + 1
                    }
                    if cond.earned {
                        HapticManager.medium()
                    } else {
                        HapticManager.light()
                    }
                }
            }
        }

        // ── 0.6s — Title glow pulsing begins ──
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.reward) {
            withAnimation(MotionConstants.pulse) {
                titleGlowPulse = true
            }
        }

        // ── 0.8s+ — Rewards header + staggered per-item reveal + counters tick up ──
        // (delayed further if stars are showing — all slots reveal, earned or not)
        let starSlotCount: Int = (config.isVictory ? (config.starConditions?.count ?? 0) : 0)
        let starsDelay: Double = Double(starSlotCount) * 0.28
        // The spoils card has no stars; its rewards wait for the cross to land.
        let rewardsTime = config.spoils != nil
            ? Self.coffinDelay + (reduceMotion ? 0 : CoffinBeat.cross) + MotionConstants.fast
            : 0.8 + starsDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + rewardsTime) {
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                showRewards = true
            }
            // Rewards the server hasn't counted yet wait for it
            // (`config.rewardsPending`, see the onChange handlers).
            if config.rewardsPending {
                rewardsDue = true
            } else {
                runRewardsPhase()
            }
        }

        // Waiting rewards never hold the buttons back for long.
        if config.rewardsPending {
            DispatchQueue.main.asyncAfter(deadline: .now() + rewardsTime + MotionConstants.rewardsPendingButtonsDelay) {
                withAnimation(.easeOut(duration: MotionConstants.fast)) {
                    showButtons = true
                }
            }
        }
    }

    /// The rewards count up (gold, XP, then rating, staggered), the loot flips
    /// card by card, then the buttons come in. Starts when the rewards are due
    /// and known: at its moment in the ceremony, or later when a dice duel's
    /// rewards land after it (`config.rewardsPending`).
    func runRewardsPhase() {
        guard !rewardsStarted else { return }
        rewardsStarted = true

        if config.spoils != nil {
            runSpoilsPhase()
            return
        }

        // Stagger reveal: Gold @0ms, XP @stagger, Rating @stagger*2 (skipping nil/zero items)
        let stagger = MotionConstants.rewardStaggerInterval
        var slot = 0

        if let gold = config.goldReward, gold > 0 {
            let delay = Double(slot) * stagger; slot += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeOut(duration: MotionConstants.rewardItemFadeIn)) {
                    goldItemVisible = true
                }
                HapticManager.light()
                // The cell glows on its own when the count lands.
                rollUp(to: gold, binding: $goldDisplay, duration: MotionConstants.tickUpDuration)
            }
        }

        if let xp = config.xpReward, xp > 0 {
            let delay = Double(slot) * stagger; slot += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeOut(duration: MotionConstants.rewardItemFadeIn)) {
                    xpItemVisible = true
                }
                HapticManager.light()
                rollUp(to: xp, binding: $xpDisplay, duration: MotionConstants.tickUpDuration)
            }
        }

        if let change = config.ratingChange, change != 0 {
            let delay = Double(slot) * stagger; slot += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeOut(duration: MotionConstants.rewardItemFadeIn)) {
                    ratingItemVisible = true
                }
                HapticManager.medium()
                // Integer-by-integer tick for rating
                let absTarget = abs(change)
                let stepInterval = min(MotionConstants.ratingTickInterval,
                                       MotionConstants.ratingTickMaxDuration / Double(absTarget))
                let sign = change < 0 ? -1 : 1
                ratingDisplay = 0
                for i in 1...absTarget {
                    DispatchQueue.main.asyncAfter(deadline: .now() + stepInterval * Double(i)) {
                        ratingDisplay = i * sign
                        if i == absTarget {
                            self.pulseRating()
                        }
                    }
                }
            }
        }

        // Hero XP counter: roll from xpBefore → xpBefore + xpReward
        if let xpBefore = config.xpBefore {
            let xpAfter = xpBefore + (config.xpReward ?? 0)
            xpHeroDisplay = xpBefore
            rollUp(from: xpBefore, to: xpAfter, binding: $xpHeroDisplay, duration: 1.2)
        }

        // ── Loot section with RARITY-BASED reveal (Audit §7 #11) ──
        // Pushed back to let the staggered reward row + tick-ups complete first.
        let rewardsRevealTotal: Double = {
            var count = 0
            if (config.goldReward ?? 0) > 0 { count += 1 }
            if (config.xpReward ?? 0) > 0 { count += 1 }
            if let r = config.ratingChange, r != 0 { count += 1 }
            let staggerEnd = Double(max(count - 1, 0)) * MotionConstants.rewardStaggerInterval
            // Rating tick may run longest; estimate generously
            let ratingTickEst: Double = {
                guard let r = config.ratingChange, r != 0 else { return MotionConstants.tickUpDuration }
                return min(MotionConstants.ratingTickMaxDuration, Double(abs(r)) * MotionConstants.ratingTickInterval)
            }()
            return staggerEnd + max(MotionConstants.tickUpDuration, ratingTickEst) + MotionConstants.rewardCompletionPulse
        }()
        revealLootThenButtons(after: max(0.6, rewardsRevealTotal))
    }

    /// The loot flips card by card (the rarer, the longer it is held back),
    /// then the buttons come in.
    func revealLootThenButtons(after lootStartTime: Double) {
        if !config.lootItems.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + lootStartTime) {
                withAnimation(.easeOut(duration: MotionConstants.fast)) {
                    showLoot = true
                }
                // Calculate cumulative delay based on rarity tiers
                var cumulativeDelay: Double = 0
                for i in config.lootItems.indices {
                    let tier = config.lootItems[i].rarityTier
                    let itemDelay = cumulativeDelay
                    cumulativeDelay += rarityRevealDelay(tier: tier)

                    DispatchQueue.main.asyncAfter(deadline: .now() + itemDelay) {
                        // Epic/Legendary: anticipation pause (dim + glow)
                        if tier >= 3 {
                            HapticManager.medium()
                        }
                    }

                    // Reveal the item
                    let revealTime = tier >= 3 ? itemDelay + MotionConstants.anticipationDuration : itemDelay
                    DispatchQueue.main.asyncAfter(deadline: .now() + revealTime) {
                        let animation: Animation = tier >= 3
                            ? MotionConstants.springBouncy
                            : tier >= 2 ? MotionConstants.spring : MotionConstants.snappy
                        withAnimation(animation) {
                            _ = revealedLootIndices.insert(i)
                        }
                        // Rarity-scaled haptic
                        switch tier {
                        case 4: HapticManager.legendaryReveal()
                        case 3: HapticManager.heavy()
                        case 2: HapticManager.medium()
                        default: HapticManager.light()
                        }
                    }
                }
            }
        }

        // ── Buttons appear last ──
        let lootTotalDelay = config.lootItems.reduce(0.0) { acc, item in acc + rarityRevealDelay(tier: item.rarityTier) }
        let buttonDelay = config.lootItems.isEmpty ? lootStartTime : lootStartTime + lootTotalDelay + 0.3
        DispatchQueue.main.asyncAfter(deadline: .now() + buttonDelay) {
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                showButtons = true
            }
        }
    }

    // MARK: - Spoils card (ArenaSpoils.swift)

    /// The coffin starts to fall when the card stands (`showTitle`'s moment).
    static let coffinDelay: Double = MotionConstants.fast

    /// The coffin's clock and its blows. They live here and not in `RivalCoffin`:
    /// the stage may change that view for a smaller one while it plays.
    func playCoffin() {
        guard coffinStart == nil else { return }
        let sfx = SFXManager.shared
        sfx.preloadData([.bodyThud, .doorCreak, .chestClose, .anvilStrike, .footstepWood, .woodSplinter, .stampSlam])
        let start = Date.now.addingTimeInterval(Self.coffinDelay)
        coffinBlows = Task { @MainActor in
            func wait(until beat: Double) async -> Bool {
                let left = start.addingTimeInterval(beat).timeIntervalSinceNow
                if left > 0 { try? await Task.sleep(for: .seconds(left)) }
                return !Task.isCancelled
            }
            guard await wait(until: 0) else { return }
            coffinStart = start
            if reduceMotion {
                // It stands there shut: one blow for all of them.
                sfx.play(.stampSlam)
                isCoffinShut = true
                return
            }
            guard await wait(until: CoffinBeat.landed) else { return }
            sfx.play(.bodyThud)
            HapticManager.medium()
            guard await wait(until: CoffinBeat.creak) else { return }
            sfx.play(.doorCreak, level: 0.7)
            guard await wait(until: CoffinBeat.shut) else { return }
            sfx.play(.chestClose)
            HapticManager.heavy()
            shakeSequence(strength: 0.3)
            for nail in CoffinBeat.nails {
                guard await wait(until: nail) else { return }
                sfx.play(.anvilStrike, level: 0.55)
                sfx.play(.footstepWood)
                HapticManager.light()
            }
            guard await wait(until: CoffinBeat.board) else { return }
            sfx.play(.woodSplinter, level: 0.5)
            HapticManager.medium()
            guard await wait(until: CoffinBeat.cross) else { return }
            sfx.play(.stampSlam)
            HapticManager.heavy()
            shakeSequence(strength: 0.5)
            guard await wait(until: CoffinBeat.end) else { return }
            isCoffinShut = true
        }
    }

    /// The spoils card's count: the rating first (the arena's own reward), then
    /// gold and XP. On the first win of the day they stop at what an ordinary
    /// win pays, the ribbon comes in, the seal is stamped on it and both run on
    /// to the multiplied amounts.
    func runSpoilsPhase() {
        var clock: Double = 0

        if let change = config.ratingChange, change != 0 {
            withAnimation(.easeOut(duration: MotionConstants.rewardItemFadeIn)) {
                ratingItemVisible = true
            }
            HapticManager.medium()
            let steps = abs(change)
            let stepInterval = min(MotionConstants.ratingTickInterval,
                                   MotionConstants.ratingTickMaxDuration / Double(steps))
            let sign = change < 0 ? -1 : 1
            ratingDisplay = 0
            for i in 1...steps {
                DispatchQueue.main.asyncAfter(deadline: .now() + stepInterval * Double(i)) {
                    ratingDisplay = i * sign
                    if i == steps {
                        self.pulseRating()
                    }
                }
            }
            clock += stepInterval * Double(steps) + MotionConstants.rewardCompletionPulse
        }

        let gold = config.goldReward ?? 0
        let xp = config.xpReward ?? 0
        let multiplied = config.firstWinBonus && (gold > 0 || xp > 0)
        // Where the first count stops: on a first win, at what an ordinary win
        // would have paid (the server's multipliers, `FirstWinMultipliers`).
        let bonus = multiplied ? config.spoils?.firstWin : nil
        let goldStop = bonus?.ordinaryGold(gold) ?? gold
        let xpStop = bonus?.ordinaryXp(xp) ?? xp

        if gold > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + clock) {
                withAnimation(.easeOut(duration: MotionConstants.rewardItemFadeIn)) {
                    goldItemVisible = true
                }
                HapticManager.light()
                rollUp(to: goldStop, binding: $goldDisplay, duration: MotionConstants.tickUpDuration)
            }
            clock += MotionConstants.rewardStaggerInterval
        }
        if xp > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + clock) {
                withAnimation(.easeOut(duration: MotionConstants.rewardItemFadeIn)) {
                    xpItemVisible = true
                }
                HapticManager.light()
                rollUp(to: xpStop, binding: $xpDisplay, duration: MotionConstants.tickUpDuration)
            }
        }
        clock += MotionConstants.tickUpDuration

        if multiplied {
            // The ribbon, then the seal on it, then the amounts run on.
            clock += MotionConstants.instant
            DispatchQueue.main.asyncAfter(deadline: .now() + clock) {
                showFirstWinRibbon = true
            }
            clock += MotionConstants.fast
            DispatchQueue.main.asyncAfter(deadline: .now() + clock) {
                showFirstWinSeal = true
                SFXManager.shared.play(.waxStamp)
            }
            clock += MotionConstants.instant
            DispatchQueue.main.asyncAfter(deadline: .now() + clock) {
                showFirstWinStruck = true
                rollUp(from: goldStop, to: gold, binding: $goldDisplay, duration: MotionConstants.tickUpDuration)
                rollUp(from: xpStop, to: xp, binding: $xpDisplay, duration: MotionConstants.tickUpDuration)
            }
            clock += MotionConstants.tickUpDuration
        }

        revealLootThenButtons(after: max(0.6, clock + MotionConstants.rewardCompletionPulse))
    }

    // MARK: - Shake Effect (defeat)

    /// `strength` scales the jolt: 1 for a defeat, less for the lid and the
    /// cross of the spoils card's coffin.
    func shakeSequence(strength: CGFloat = 1) {
        guard GraphicsLoad.shakes else { return }
        let offsets: [CGFloat] = [12, -10, 8, -6, 4, -2, 0]
        for (i, offset) in offsets.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.05) {
                withAnimation(.easeInOut(duration: 0.05)) {
                    shakeOffset = offset * strength
                }
            }
        }
    }

    // MARK: - Rarity Reveal Timing

    /// Per-item delay based on rarity tier (Audit §3.5)
    func rarityRevealDelay(tier: Int) -> Double {
        switch tier {
        case 0: return 0.12      // common — instant pop
        case 1: return 0.18      // uncommon — quick
        case 2: return 0.28      // rare — noticeable pause
        case 3: return 0.45      // epic — anticipation + reveal
        default: return 0.65     // legendary — full ceremony
        }
    }

    // MARK: - Reward Item Reveal

    /// The rating line's completion pulse: opacity dip 1.0 → 0.7 → 1.0 (no
    /// scale per project rule). Gold and XP are cells, which glow instead.
    func pulseRating() {
        let half = MotionConstants.rewardCompletionPulse / 2
        withAnimation(.easeOut(duration: half)) {
            ratingPulseOpacity = 0.7
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + half) {
            withAnimation(.easeIn(duration: half)) {
                ratingPulseOpacity = 1.0
            }
        }
    }

    // MARK: - Counter Roll-Up

    func rollUp(to target: Int, binding: Binding<Int>, duration: Double) {
        rollUp(from: 0, to: target, binding: binding, duration: duration)
    }

    func rollUp(from start: Int, to target: Int, binding: Binding<Int>, duration: Double) {
        guard target != start else { return }
        let steps = 25
        let interval = duration / Double(steps)
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) {
                // Ease-out cubic for satisfying deceleration
                let t = Double(i) / Double(steps)
                let eased = 1.0 - pow(1.0 - t, 3)
                withAnimation(.none) {
                    binding.wrappedValue = start + Int(Double(target - start) * eased)
                }
            }
        }
    }
}
