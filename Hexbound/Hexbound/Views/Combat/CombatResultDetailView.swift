import SwiftUI

struct CombatResultDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    // XP bar animation state
    @State private var xpBarProgress: CGFloat = 0
    @State private var showLevelUpFlash = false
    @State private var displayLevel: Int = 0
    @State private var xpSnapshotCaptured = false
    @State private var oldXpFraction: CGFloat = 0
    @State private var newXpFraction: CGFloat = 0
    @State private var didLevelUp = false

    // Captured level-up data — stored eagerly so DispatchQueue callbacks
    // don't depend on `result` (which gets nilled when user taps Continue)
    @State private var capturedNewLevel: Int? = nil
    @State private var capturedStatPoints: Int = 3
    @State private var capturedPassivePoints: Int = 0
    /// Captured alongside the level-up values, and for the same reason: both
    /// are read from inside a delayed callback, by which time `result` may
    /// already have been cleared by goBack().
    @State private var capturedTierChange: TierChangeInfo?
    @State private var capturedRatingAfter: Int?

    // Loot detail modal
    @State private var selectedLootIndex: Int? = nil
    /// onAppear can fire again (sheet/back) — count this fight once.
    @State private var fightCounted = false
    /// This fight's reward went on the hero (once, when the result is the server's).
    @State private var rewardsSettled = false

    /// Where this fight's reward went, for the reward cells: the gold balance
    /// and the level bar the XP fills. Read once, right after the reward is on
    /// the hero, so the background reload cannot move them mid-count.
    @State private var cellGoldTotal: Int?
    @State private var cellXpLevel: RewardCellLevel?

    private var combatData: CombatData? {
        appState.combatResult
    }

    private var result: CombatResultInfo? {
        combatData?.result
    }

    private var isWin: Bool {
        result?.isWin ?? false
    }

    private var source: String {
        combatData?.source ?? "training"
    }

    /// Estimate enemy remaining HP from combat log to detect near-miss losses.
    /// Returns a subtitle string if the loss was close (enemy had <25% HP left).
    private var nearMissSubtitle: String? {
        guard let data = combatData, !isWin else { return nil }
        let playerId = data.player.id
        let enemyMaxHp = data.enemy.maxHp
        guard enemyMaxHp > 0 else { return nil }

        // Sum all damage dealt TO the enemy (by player)
        let totalDamageToEnemy = data.combatLog
            .filter { $0.attackerId == playerId && !$0.isMiss && !$0.isDodge }
            .reduce(0) { $0 + $1.damage }
        // Sum enemy heals
        let totalEnemyHeals = data.combatLog
            .filter { $0.attackerId != playerId }
            .compactMap { $0.heal }
            .reduce(0, +)

        let estimatedEnemyHp = max(0, enemyMaxHp - totalDamageToEnemy + totalEnemyHeals)
        let hpPercent = Double(estimatedEnemyHp) / Double(enemyMaxHp)

        if hpPercent < 0.10 {
            return "So close! Enemy had \(estimatedEnemyHp) HP left"
        } else if hpPercent < 0.25 {
            return "Almost there! A bit more and you'd win"
        }
        return nil
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            if let _ = combatData, let res = result {
                BattleResultCardView(config: buildConfig(res))

                // Loot detail modal overlay
                if let index = selectedLootIndex, index < appState.pendingLoot.count {
                    lootDetailModal(appState.pendingLoot[index])
                }
            } else {
                fallbackView
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if !fightCounted {
                fightCounted = true
                appState.fightsSinceSessionSummary += 1
            }
            // Play victory/defeat SFX
            SFXManager.shared.play(isWin ? .battleVictory : .battleDefeat)
            // ...and the musical sting over it. Both tracks were written for
            // this screen (M4/M5 in SOUND_CATALOG.md) and had never played.
            AudioManager.shared.playSting(isWin ? "victory-fanfare.mp3" : "defeat-sting.mp3")
            // A dice duel opens on a provisional result while the server
            // settles it; its reward goes on the hero when the answer lands.
            if !appState.combatSettling { settleRewards() }
        }
        .onChange(of: appState.combatSettling) { _, settling in
            // Settled — not left: leaving clears the result.
            if !settling, combatData != nil { settleRewards() }
        }
    }

    /// Puts this fight's reward on the hero, then reads the reward cells and
    /// starts the level bar. Once, as soon as the result is the server's.
    private func settleRewards() {
        guard !rewardsSettled else { return }
        rewardsSettled = true
        // Optimistically update character XP/level/gold from combat result
        // BEFORE taking XP snapshot — loadCharacter() is async and won't
        // complete in time for the snapshot to read updated values.
        //
        // BUG-20 (QA 2026-04-10): For arena/pvp sources, ArenaViewModel.
        // applyResolveToCharacter() already added goldReward + xpReward to
        // the character BEFORE navigation. Adding them again here created
        // a DOUBLE increment (e.g. a 50g loss showed as +100g in the hero
        // counter) until the background loadCharacter() reconciled it —
        // which QA read as "defeat gives same rewards as victory".
        //
        // Challenge source (GuildHallViewModel / HubView) does NOT call
        // applyResolveToCharacter, so the optimistic update here is the
        // only path that updates the counter → keep it for challenge.
        // Dungeon source has its own reward flow via DungeonRoomViewModel
        // and never lands on this screen.
        //
        // A dice "pvp" fight (/pvp/match/complete) has no resolve step and
        // reaches here uncredited (`combatRewardsNeedCredit`): credit it
        // here like a challenge, or the counters and bars read it as
        // already counted.
        let alreadyApplied = (source == "arena" || source == "pvp") && !appState.combatRewardsNeedCredit
        appState.combatRewardsNeedCredit = false
        if let res = result {
            let xpReward = res.xpReward ?? 0
            let goldReward = res.goldReward ?? 0
            if !alreadyApplied {
                if xpReward > 0 {
                    let oldXp = appState.currentCharacter?.experience ?? 0
                    appState.currentCharacter?.experience = oldXp + xpReward
                }
                if goldReward > 0 {
                    let oldGold = appState.currentCharacter?.gold ?? 0
                    appState.currentCharacter?.gold = oldGold + goldReward
                }
            }
            if res.leveledUp == true, let newLvl = res.newLevel {
                // Remaining XP after level-up: the server keeps only the
                // overflow. Peel off EVERY level crossed, not just the last
                // one — a 1→40 jump showed "107,640 / 5,160" (QA 2026-12-20, B24).
                let oldLvl = appState.currentCharacter?.level ?? (newLvl - 1)
                var remaining = appState.currentCharacter?.experience ?? 0
                for lvl in max(1, oldLvl)..<max(max(1, oldLvl), newLvl) {
                    let needed = xpNeededForLevel(lvl)
                    guard remaining >= needed else { break }
                    remaining -= needed
                }
                appState.currentCharacter?.level = newLvl
                appState.currentCharacter?.experience = remaining
            }
            if let statPts = res.statPointsAwarded, statPts > 0 {
                let old = appState.currentCharacter?.statPoints ?? 0
                appState.currentCharacter?.statPoints = old + statPts
            }
            if let passivePts = res.passivePointsAwarded, passivePts > 0 {
                let old = appState.currentCharacter?.passivePointsAvailable ?? 0
                appState.currentCharacter?.passivePointsAvailable = old + passivePts
            }
        }

        captureRewardCells()
        captureXpSnapshot()
        // Reload character in background to get authoritative server values
        Task {
            let charService = CharacterService(appState: appState)
            await charService.loadCharacter()
        }
        runXpBarAnimation()
    }

    // MARK: - Build Config

    private func buildConfig(_ res: CombatResultInfo) -> BattleResultConfig {
        let lootItems = appState.pendingLoot.enumerated().map { (index, item) -> LootItemDisplay in
            let rarity = ItemRarity(rawValue: item.rarityKey) ?? .common
            let rawType = item.resolvedTypeKey
            let type = ItemType(rawValue: rawType)

            return LootItemDisplay(
                name: item.displayTitle,
                rarityName: rarity.displayName,
                rarityColor: DarkFantasyTheme.rarityColor(for: rarity),
                imageKey: item.imageKey,
                imageUrl: item.imageUrl,
                sfIcon: LootDetailView.consumableSFIcon(for: item.consumableType, type: rawType),
                sfColor: LootDetailView.consumableSFColor(for: item.consumableType, type: rawType),
                fallbackIcon: type?.icon ?? (item.isShard ? GameIcon.shard : "shippingbox"),
                rarityTier: rarity.tier
            )
        }

        var buttons: [ResultButton] = []

        if source == "arena" || source == "pvp" || source == "challenge" {
            // "Back to Arena" for arena/pvp, "Guild Hall" for challenges
            if source == "challenge" {
                buttons.append(ResultButton(title: "Guild Hall", icon: "building.columns.fill", style: .primary, action: {
                    appState.combatData = nil
                    appState.combatResult = nil
                    appState.invalidateCache("quests")
                    appState.mainPath = NavigationPath()
                    DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
                        appState.mainPath.append(AppRoute.guildHall)
                    }
                }))
            } else {
                buttons.append(ResultButton(title: "Back to Arena", icon: GameIcon.battle, style: .primary, action: {
                    goBack()
                }))
            }
            // Rival profile / message live in the duel header now (DuelResultInfo),
            // not as two more full-width buttons.
            // Back to Castle — leaves the arena; after a series this shows the
            // session summary on the way (AppState.leaveCombatToHub).
            buttons.append(ResultButton(title: "Back to Castle", style: .ghost, action: {
                appState.leaveCombatToHub()
            }))
        } else {
            // Used to push the session summary after EVERY fight — an extra
            // tap in the core loop. Now only after a series (leaveCombatToHub).
            buttons.append(ResultButton(title: "Continue", icon: nil, style: .primary, action: {
                if appState.currentCharacter != nil {
                    appState.leaveCombatToHub()
                } else {
                    goBack()
                }
            }))
        }

        // Calculate XP numbers for hero counter
        let xpReward = res.xpReward ?? 0
        let charLevel = displayLevel
        // The hero may still carry the pre-level-up total when the level
        // came from another path (dice fights): show only what is left in
        // this level, never "107,640 / 5,160" (QA 2026-12-20, B24).
        let currentExp = overflowXp(appState.currentCharacter?.experience ?? 0, from: charLevel)
        let xpBeforeValue = max(0, currentExp - xpReward)
        let xpNeededValue = xpNeededForLevel(charLevel)

        // Star conditions — client-side derive on victory only.
        // 1. Claim victory (always earned on the win path)
        // 2. Dominant win — kept >50% HP (from combatLog damage taken)
        // 3. Critical strike landed — any crit dealt by the player
        let starConditions: [StarCondition]? = {
            guard isWin, let data = combatData else { return nil }
            let playerId = data.player.id
            let playerMaxHp = max(1, data.player.maxHp)
            let damageTaken = data.combatLog
                .filter { $0.attackerId != playerId && !$0.isMiss && !$0.isDodge }
                .reduce(0) { $0 + $1.damage }
            let playerHeals = data.combatLog
                .filter { $0.attackerId == playerId }
                .compactMap { $0.heal }
                .reduce(0, +)
            let hpRemaining = max(0, playerMaxHp - damageTaken + playerHeals)
            let hpFraction = Double(hpRemaining) / Double(playerMaxHp)
            let landedCrit = data.combatLog.contains { $0.attackerId == playerId && $0.isCrit }
            // One short line each: the three stars share one row (two-line
            // labels read as a mess — Art, 2026-12-17). A missed HP star still
            // says by how much (QA 2026-12-16): "49% HP" with an empty star.
            let hpPercent = Int((hpFraction * 100).rounded(.down))
            let keptHalf = hpFraction >= 0.5
            return [
                StarCondition(label: "Win", earned: true, spoken: "Win the fight: earned"),
                StarCondition(
                    label: keptHalf ? "50%+ HP" : "\(hpPercent)% HP",
                    earned: keptHalf,
                    spoken: keptHalf
                        ? "Keep half your HP: earned"
                        : "Keep half your HP: missed, you had \(hpPercent) percent"
                ),
                StarCondition(
                    label: "Crit",
                    earned: landedCrit,
                    spoken: "Land a critical hit: \(landedCrit ? "earned" : "missed")"
                )
            ]
        }()

        // Build combat log entries (PvP / Arena only — dungeon rewards hide it)
        let combatLogEntries: [CombatLogSummaryEntry] = {
            guard let data = combatData, source == "arena" || source == "pvp" || source == "challenge" else {
                return []
            }
            let playerId = data.player.id
            let playerName = data.player.characterName
            let enemyName = data.enemy.characterName
            return data.combatLog.map { log in
                let isPlayerAttacking = log.attackerId == playerId
                return CombatLogSummaryEntry(
                    isPlayerAttacking: isPlayerAttacking,
                    attackerName: isPlayerAttacking ? playerName : enemyName,
                    damage: log.damage,
                    heal: log.heal ?? 0,
                    isCrit: log.isCrit,
                    isMiss: log.isMiss,
                    isDodge: log.isDodge,
                    isBlocked: log.isBlocked
                )
            }
        }()

        let card = cardStyle(res)

        // A dice duel's rewards still being counted: placeholders keep the
        // panel laid out as it will be (gold, XP, rating, the level bar), hidden
        // until the real amounts count up. (`after` needs a gain to draw a bar.)
        let pending = appState.combatSettling
        let pendingLevel: RewardCellLevel? = pending
            ? appState.currentCharacter.flatMap { RewardCellLevel.after(level: $0.level, xp: $0.experience ?? 0, gained: 1) }
            : nil

        return BattleResultConfig(
            isVictory: isWin,
            title: isWin ? "Victory!" : "Defeat",
            subtitle: nearMissSubtitle,
            illustrationImage: nil,
            starConditions: starConditions,
            goldReward: res.goldReward ?? (pending ? 1 : nil),
            xpReward: res.xpReward ?? (pending ? 1 : nil),
            ratingChange: res.ratingChange ?? (pending ? 1 : nil),
            firstWinBonus: res.firstWinBonus == true,
            xpBefore: xpBeforeValue,
            xpNeeded: xpNeededValue,
            goldTotal: cellGoldTotal ?? (pending ? appState.currentCharacter?.gold : nil),
            xpLevel: cellXpLevel ?? pendingLevel,
            xpBarConfig: XPBarConfig(
                displayLevel: displayLevel,
                progress: xpBarProgress,
                leveledUp: showLevelUpFlash,
                willLevelUp: res.leveledUp == true
            ),
            dungeonProgress: nil,
            lootItems: lootItems,
            onLootTap: { index in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedLootIndex = index
                }
            },
            combatLog: combatLogEntries,
            buttons: buttons,
            duel: duelInfo(res),
            cardFamily: card.family,
            cardTier: card.tier,
            cardArt: card.art,
            rewardsPending: pending
        )
    }

    // MARK: - Reward card

    /// Where the fight was, what it was worth, who won it.
    /// Arena / PvP / challenge: the arena frame in the player's ladder tier, the
    /// winner painted big: your hero on a victory (Art, 2026-12-24), the rival on a defeat. Dungeon fights (boss and rush fights show their own
    /// result screens now; kept for any that still land here): the dungeon frame
    /// at the enemy's level, the boss on its lair.
    /// Anything else (training, bots): the arena frame, the gold and XP set the tier.
    /// The loot's rarity can only lift the tier (`BattleResultConfig.resolvedCardTier`).
    private func cardStyle(_ res: CombatResultInfo) -> (family: RewardCardFamily, tier: RewardCardTier?, art: RewardCardArt?) {
        guard let data = combatData else { return (.arena, nil, nil) }
        let enemy = data.enemy
        // The seed: a skinless bot shows the same pool portrait as in the arena
        // deck and the fight (was the class icon on a navy plate — Art, 2026-12-17).
        let rival = RewardCardArt.hero(skinKey: enemy.avatar, characterClass: enemy.characterClass, mirrored: true, seed: enemy.id)
        let you = data.player
        let winner = isWin
            ? RewardCardArt.hero(skinKey: you.avatar ?? appState.currentCharacter?.avatar, characterClass: you.characterClass, seed: you.id)
            : rival

        switch source {
        case "arena", "pvp", "challenge":
            let rating: Int? = res.ratingAfter ?? appState.currentCharacter?.pvpRating
            let tier: RewardCardTier? = rating.map { RewardCardTier(rankKey: PvPLadder.current.rank(for: $0).key) }
            return (.arena, tier, winner)
        case "dungeon", "dungeon_rush":
            let boss: BossInfo? = EnemyPortraitResolver.bossInfo(forOpponentId: enemy.id, cache: cache)
                ?? EnemyPortraitResolver.bossInfo(for: enemy.characterName, cache: cache)
            let rushArt: RewardCardArt? = EnemyPortraitResolver.rushEnemyPortrait(for: enemy.characterName)
                .map { RewardCardArt.figure($0) }
            let art: RewardCardArt = RewardCardArt.dungeonBoss(boss, dungeonId: data.dungeon?.dungeonId) ?? rushArt ?? rival
            return (.dungeon, RewardCardTier(level: boss?.level ?? enemy.level), art)
        default:
            return (.arena, nil, winner)
        }
    }

    // MARK: - Duel (PvP header)

    /// You vs the rival for arena / pvp / challenge fights; nil for everything
    /// else (the classic card). The rival's profile and message actions moved
    /// here from the old VIEW OPPONENT / SEND MESSAGE buttons.
    private func duelInfo(_ res: CombatResultInfo) -> DuelResultInfo? {
        guard let data = combatData,
              source == "arena" || source == "pvp" || source == "challenge"
        else { return nil }

        let enemy = data.enemy
        // Arena / pvp already added the rating change to the character
        // (ArenaViewModel.applyResolveToCharacter) before this screen.
        let ratingBefore: Int? = {
            guard let rating = appState.currentCharacter?.pvpRating,
                  let change = res.ratingChange, change != 0 else { return nil }
            return rating - change
        }()

        return DuelResultInfo(
            playerSkinKey: data.player.avatar,
            playerClass: data.player.characterClass,
            playerLevel: displayLevel,
            ratingBefore: ratingBefore,
            rivalName: enemy.characterName,
            rivalSkinKey: enemy.avatar,
            rivalSeed: enemy.id,
            rivalClass: enemy.characterClass,
            rivalLevel: enemy.level,
            onViewRival: {
                let enemyId = enemy.id
                let enemyName = enemy.characterName
                appState.combatData = nil
                appState.combatResult = nil
                appState.invalidateCache("quests")
                appState.mainPath = NavigationPath()
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
                    appState.mainPath.append(
                        AppRoute.characterProfile(
                            characterId: enemyId,
                            characterName: enemyName
                        )
                    )
                }
            },
            onMessageRival: {
                let enemyId = enemy.id
                let enemyName = enemy.characterName
                let enemyAvatar = enemy.avatar
                let enemyClass = enemy.characterClass.rawValue
                appState.combatData = nil
                appState.combatResult = nil
                appState.invalidateCache("quests")
                // Navigate back to hub, then open message thread
                appState.mainPath = NavigationPath()
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
                    appState.mainPath.append(
                        AppRoute.guildHallMessage(
                            characterId: enemyId,
                            characterName: enemyName,
                            avatar: enemyAvatar,
                            characterClass: enemyClass
                        )
                    )
                }
            }
        )
    }

    // MARK: - Loot Detail Modal (reused from old LootDetailView)

    @ViewBuilder
    private func lootDetailModal(_ item: PendingLootItem) -> some View {
        let name = item.displayName
        let rawRarity = item.rarityKey
        let rarity = ItemRarity(rawValue: rawRarity) ?? .common
        let rawType = item.resolvedTypeKey
        let type = ItemType(rawValue: rawType)
        let level = item.resolvedLevel
        let upgrade = item.resolvedUpgradeLevel
        let lootImageUrl = item.imageUrl
        let lootImageKey = item.imageKey
        let rarityColor = DarkFantasyTheme.rarityColor(for: rarity)
        let description = item.description
        let specialEffect = item.specialEffect
        let stats = item.resolvedStats
        let isGold = item.isGoldLike
        let quantity = item.resolvedQuantity
        let consumableType = item.consumableType
        let sfIcon = LootDetailView.consumableSFIcon(for: consumableType, type: rawType)
        let sfColor = LootDetailView.consumableSFColor(for: consumableType, type: rawType)
        let typeLabel = type?.displayName ?? (item.isShard ? "Shard" : rawType.capitalized)

        ZStack {
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedLootIndex = nil
                    }
                }

            VStack(spacing: 0) {
                // Header
                HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                    ZStack {
                        RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                            .fill(DarkFantasyTheme.bgTertiary)
                        RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                            .stroke(rarityColor.opacity(0.6), lineWidth: 2)

                        ItemImageView(
                            imageKey: lootImageKey,
                            imageUrl: lootImageUrl,
                            systemIcon: sfIcon,
                            systemIconColor: sfColor,
                            placeholderIcon: type?.icon ?? (item.isShard ? GameIcon.shard : "shippingbox")
                        )
                        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.cardRadius - 2))
                    }
                    .frame(width: 72, height: 72)

                    VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                        if isGold, let qty = quantity {
                            Text("\(qty) Gold")
                                .font(DarkFantasyTheme.section)
                                .foregroundStyle(rarityColor)
                        } else {
                            Text(upgrade > 0 ? "\(name) +\(upgrade)" : name)
                                .font(DarkFantasyTheme.section)
                                .foregroundStyle(rarityColor)
                                .lineLimit(2)
                        }

                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text(typeLabel.lowercased())
                                .font(DarkFantasyTheme.body.weight(.semibold))
                                .foregroundStyle(DarkFantasyTheme.textSecondary)
                                .padding(.horizontal, LayoutConstants.spaceXS)
                                .padding(.vertical, LayoutConstants.space2XS)
                                .background(Capsule().fill(DarkFantasyTheme.bgTertiary))
                                .overlay(Capsule().stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1))

                            Text(rarity.rawValue)
                                .font(DarkFantasyTheme.body.weight(.semibold))
                                .foregroundStyle(rarityColor)
                                .padding(.horizontal, LayoutConstants.spaceXS)
                                .padding(.vertical, LayoutConstants.space2XS)
                                .background(Capsule().fill(rarityColor.opacity(0.15)))
                                .overlay(Capsule().stroke(rarityColor.opacity(0.4), lineWidth: 1))
                        }

                        if !isGold {
                            Text("Level \(level)")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                        }
                    }

                    Spacer(minLength: 0)

                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedLootIndex = nil
                        }
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.closeButton)
                    .accessibilityLabel("Close battle result")
                }
                .padding(LayoutConstants.cardPadding)

                Rectangle()
                    .fill(DarkFantasyTheme.borderSubtle)
                    .frame(height: 1)

                if let stats = stats, !stats.isEmpty {
                    VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            GameGlyph("shield.fill")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                            Text("Stats")
                                .font(DarkFantasyTheme.body.weight(.semibold))
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                                .tracking(1.2)
                        }

                        ForEach(stats.sorted(by: { $0.key < $1.key }), id: \.key) { key, value in
                            HStack {
                                Text(Item.statLabels[key] ?? key.capitalized)
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                                Spacer()
                                Text("+\(value)")
                                    .font(DarkFantasyTheme.cardTitle)
                                    .foregroundStyle(DarkFantasyTheme.statColor(for: key))
                            }
                        }
                    }
                    .padding(.horizontal, LayoutConstants.cardPadding)
                    .padding(.vertical, LayoutConstants.spaceMD)

                    Rectangle()
                        .fill(DarkFantasyTheme.borderSubtle)
                        .frame(height: 1)
                }

                if let effect = specialEffect, !effect.isEmpty {
                    HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                        GameGlyph("sparkles")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                        Text(effect)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, LayoutConstants.cardPadding)
                    .padding(.vertical, LayoutConstants.spaceMD)

                    Rectangle()
                        .fill(DarkFantasyTheme.borderSubtle)
                        .frame(height: 1)
                }

                // Comparison vs equipped item
                if !isGold, let type = type, let stats = stats {
                    let equipped = appState.cachedInventory?.first {
                        $0.isEquipped == true && $0.itemType == type
                    }
                    let equippedStats = equipped?.effectiveStats ?? [:]
                    let allKeys = Set(stats.keys).union(Set(equippedStats.keys))
                    let deltas = allKeys.compactMap { key -> (String, Int)? in
                        let val = stats[key] ?? 0
                        let comp = equippedStats[key] ?? 0
                        let delta = val - comp
                        return delta != 0 ? (key, delta) : nil
                    }.sorted(by: { $0.0 < $1.0 })

                    if !deltas.isEmpty {
                        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                            HStack(spacing: LayoutConstants.spaceXS) {
                                Image(systemName: "arrow.left.arrow.right")
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                                Text(equipped != nil ? "VS. EQUIPPED" : "STAT BONUS")
                                    .font(DarkFantasyTheme.body.weight(.semibold))
                                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                                    .tracking(1.2)
                            }

                            ForEach(deltas, id: \.0) { key, delta in
                                lootComparisonRow(key: key, delta: delta, itemValue: stats[key] ?? 0)
                            }
                        }
                        .padding(.horizontal, LayoutConstants.cardPadding)
                        .padding(.vertical, LayoutConstants.spaceMD)

                        Rectangle()
                            .fill(DarkFantasyTheme.borderSubtle)
                            .frame(height: 1)
                    }
                }

                // Sell price
                if !isGold {
                    let sellPrice = item.resolvedSellPrice
                    if sellPrice > 0 {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text("Sell:")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                            CurrencyDisplay(gold: sellPrice, size: .compact, currencyType: .gold, animated: false)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, LayoutConstants.cardPadding)
                        .padding(.vertical, LayoutConstants.spaceMD)

                        Rectangle()
                            .fill(DarkFantasyTheme.borderSubtle)
                            .frame(height: 1)
                    }
                }

                if let desc = description, !desc.isEmpty {
                    Text(desc)
                        .font(DarkFantasyTheme.body)
                        .italic()
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, LayoutConstants.cardPadding)
                        .padding(.vertical, LayoutConstants.spaceMD)
                }
            }
            .background(
                RadialGlowBackground(
                    baseColor: DarkFantasyTheme.bgSecondary,
                    glowColor: DarkFantasyTheme.bgTertiary,
                    glowIntensity: 0.4,
                    cornerRadius: LayoutConstants.modalRadius
                )
            )
            .surfaceLighting(cornerRadius: LayoutConstants.modalRadius, topHighlight: 0.08, bottomShadow: 0.14)
            .innerBorder(cornerRadius: LayoutConstants.modalRadius - 3, inset: 3, color: rarityColor.opacity(0.12))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.modalRadius)
                    .stroke(rarityColor.opacity(0.5), lineWidth: 2)
            )
            .cornerBrackets(color: rarityColor.opacity(0.5), length: 18, thickness: 2.0)
            .cornerDiamonds(color: rarityColor.opacity(0.4), size: 6)
            .shadow(color: rarityColor.opacity(0.18), radius: 10, y: 0)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 32, y: 8)
            .padding(.horizontal, LayoutConstants.screenPadding)
            .fixedSize(horizontal: false, vertical: true)
            .transition(.scale(scale: 0.85).combined(with: .opacity))
        }
        .transition(.opacity)
    }

    // MARK: - Loot Comparison Row

    private func lootComparisonRow(key: String, delta: Int, itemValue: Int) -> some View {
        let statType = StatType.allCases.first(where: { $0.apiKey == key })
        let deltaColor = delta > 0 ? DarkFantasyTheme.success : DarkFantasyTheme.danger
        let arrow = delta > 0 ? "▲" : "▼"
        let label = delta > 0 ? "\(arrow)+\(delta)" : "\(arrow)\(delta)"

        return HStack(spacing: LayoutConstants.spaceXS) {
            if let statType {
                Image(statType.iconAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
            }

            Text(Item.statLabels[key] ?? key.capitalized)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)

            Spacer(minLength: 4)

            Text(label)
                .font(DarkFantasyTheme.body.bold())
                .foregroundStyle(deltaColor)
                .padding(.horizontal, LayoutConstants.spaceSM)
                .padding(.vertical, LayoutConstants.spaceXS)
                .background(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                        .fill(deltaColor.opacity(0.15))
                        .overlay(
                            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                                .stroke(deltaColor.opacity(0.4), lineWidth: 1)
                        )
                )

            Text("+\(itemValue)")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .frame(minWidth: 30, alignment: .trailing)
        }
    }

    // MARK: - Fallback

    @ViewBuilder
    private var fallbackView: some View {
        ErrorStateView.battleInit {
            Task { await CharacterService(appState: appState).loadCharacter() }
            goBack()
        }
    }

    // MARK: - XP Snapshot & Animation (preserved from original)

    private func xpNeededForLevel(_ level: Int) -> Int {
        Character.xpToNextLevel(level)
    }

    /// XP left inside `level` once every completed level below is peeled off.
    /// Leaves a value that already fits the level untouched.
    private func overflowXp(_ xp: Int, from level: Int) -> Int {
        let needed = xpNeededForLevel(level)
        guard needed > 0, xp >= needed else { return xp }
        var remaining = xp
        var lvl = 1
        while lvl < level {
            let step = xpNeededForLevel(lvl)
            guard remaining >= step else { break }
            remaining -= step
            lvl += 1
        }
        return remaining < needed ? remaining : xp % max(1, needed)
    }

    /// The gold balance and the level bar for the reward cells, from the hero
    /// as this screen's onAppear left it: holding this fight's reward (classic
    /// fights were credited before the push, everything else just above).
    private func captureRewardCells() {
        guard let char = appState.currentCharacter, let res = result else { return }
        if (res.goldReward ?? 0) > 0 {
            cellGoldTotal = char.gold
        }
        cellXpLevel = RewardCellLevel.after(level: char.level, xp: char.experience ?? 0, gained: res.xpReward ?? 0)
    }

    private func captureXpSnapshot() {
        guard !xpSnapshotCaptured, let res = result else { return }
        xpSnapshotCaptured = true

        let xpReward = res.xpReward ?? 0
        let leveledUp = res.leveledUp == true
        let newLevel = res.newLevel
        self.didLevelUp = leveledUp
        // Capture level-up data eagerly for DispatchQueue callbacks
        if leveledUp, let newLvl = newLevel {
            capturedNewLevel = newLvl
            capturedStatPoints = res.statPointsAwarded ?? 3
            capturedPassivePoints = res.passivePointsAwarded ?? 0
        }
        capturedTierChange = result?.tierChange
        capturedRatingAfter = result?.ratingAfter

        if leveledUp, let newLvl = newLevel {
            let previousLevel = newLvl - 1
            displayLevel = previousLevel
            let prevXpNeeded = xpNeededForLevel(previousLevel)
            let currentExp = appState.currentCharacter?.experience ?? 0
            let oldXp = currentExp - xpReward
            oldXpFraction = CGFloat(max(0, oldXp)) / CGFloat(max(1, prevXpNeeded))
            let overflowXp = currentExp - prevXpNeeded
            let newXpNeeded = xpNeededForLevel(newLvl)
            newXpFraction = CGFloat(max(0, overflowXp)) / CGFloat(max(1, newXpNeeded))
        } else {
            let charLevel = appState.currentCharacter?.level ?? 1
            displayLevel = charLevel
            let xpNeeded = xpNeededForLevel(charLevel)
            let currentExp = appState.currentCharacter?.experience ?? 0
            let oldXp = currentExp - xpReward
            oldXpFraction = CGFloat(max(0, oldXp)) / CGFloat(max(1, xpNeeded))
            newXpFraction = CGFloat(max(0, currentExp)) / CGFloat(max(1, xpNeeded))
        }

        xpBarProgress = oldXpFraction
    }

    private func runXpBarAnimation() {
        if didLevelUp {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(.easeInOut(duration: MotionConstants.tickUpLong)) {
                    xpBarProgress = 1.0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    showLevelUpFlash = true
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                xpBarProgress = 0
                if let newLvl = result?.newLevel {
                    displayLevel = newLvl
                }
                withAnimation(.easeOut(duration: MotionConstants.reward)) {
                    xpBarProgress = newXpFraction
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                // Use captured values — `result` may be nil if user tapped Continue
                // before this callback fires (goBack() clears combatResult)
                if let newLevel = capturedNewLevel {
                    appState.triggerLevelUpModal(
                        newLevel: newLevel,
                        statPoints: capturedStatPoints,
                        passivePoints: capturedPassivePoints
                    )
                }
                // Enqueued after the level-up so the two play in sequence
                // rather than stacking. The queue does the sequencing.
                enqueueRankUpIfPromoted()
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(.easeInOut(duration: MotionConstants.tickUpLong)) {
                    xpBarProgress = newXpFraction
                }
                enqueueRankUpIfPromoted()
            }
        }
    }

    /// Fire the rank-up ceremony when this fight crossed a tier boundary.
    ///
    /// The crossing comes from the server (`result.tier_change`) rather than
    /// being recomputed here — the ladder's floors are live-configurable, and
    /// a client that owned its own thresholds is exactly how the arena badge
    /// and the leaderboard once disagreed about the same account.
    ///
    /// Captured before the delay like the level-up values above: `result` is
    /// nil once the player taps Continue, and a promotion that got swallowed
    /// by a fast tap is a promotion the player never sees again.
    private func enqueueRankUpIfPromoted() {
        guard let change = capturedTierChange,
              let rating = capturedRatingAfter,
              let data = RankUpData(tierChange: change, newRating: rating)
        else { return }
        appState.presentRankUp(data)
    }

    // MARK: - Navigation

    private func goBack() {
        let currentSource = source
        appState.combatData = nil
        appState.combatResult = nil
        appState.invalidateCache("quests")

        if currentSource == "arena" || currentSource == "pvp" {
            let keepCount = min(1, appState.mainPath.count)
            let removals = appState.mainPath.count - keepCount
            if removals > 0 {
                appState.mainPath.removeLast(removals)
            }
        } else if currentSource == "dungeon" || currentSource == "dungeon_rush" {
            // Pop back to DungeonRoomDetailView (remove combatResult screen only)
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        } else {
            appState.mainPath = NavigationPath()
        }
    }
}
