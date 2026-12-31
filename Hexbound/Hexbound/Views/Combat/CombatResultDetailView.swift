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
    /// The hero has come back from the server since this fight: only then does
    /// "Next fight" say what it costs (the free fights used are the server's count).
    @State private var heroIsServers = false
    /// "Rematch" was tapped while the server was still settling the lost duel:
    /// it opens as soon as that is done.
    @State private var rematchWaits = false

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

    /// A duel against another player's hero: the arena's, a challenge, or the
    /// fight of a place beyond the wall ("deed", the Crossroads).
    private var isDuel: Bool {
        source == "arena" || source == "pvp" || source == "challenge" || source == "deed"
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
            return tr("So close! Enemy had \(estimatedEnemyHp) HP left", "Совсем чуть-чуть! У врага оставалось \(estimatedEnemyHp) здоровья")
        } else if hpPercent < 0.25 {
            return tr("Almost there! One more push", "Почти! Ещё один рывок")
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
                // The result's sound and the musical sting over it (M4/M5 in
                // SOUND_CATALOG.md), once for the card: they used to play again
                // every time it came back from under another screen. A fight on
                // the dice table has had its horn or its knell under the emblem
                // a moment ago, and the card says nothing over it.
                if !isWin {
                    if let hero = appState.currentCharacter?.id { GuideManager.shared.lostAFight(heroId: hero) }
                    if !AudioManager.shared.defeatHasJustSounded {
                        SFXManager.shared.play(.battleDefeat)
                        AudioManager.shared.playSting("defeat-sting.mp3")
                    }
                } else if !AudioManager.shared.victoryHasJustSounded {
                    SFXManager.shared.play(.battleVictory)
                    AudioManager.shared.playVictorySting()
                }
            }
            // A dice duel opens on a provisional result while the server
            // settles it; its reward goes on the hero when the answer lands.
            if !appState.combatSettling { settleRewards() }
        }
        .onChange(of: appState.combatSettling) { _, settling in
            // Settled — not left: leaving clears the result.
            if !settling, combatData != nil {
                settleRewards()
                if rematchWaits { rematch() }
            }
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
            heroIsServers = charService.loadedFromServer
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

        if canRematch {
            // Lost: the same rival again is the first thing offered (2026-12-28).
            // Every newcomer who stayed used to stop at his first defeat, and
            // after a bot the card had nothing but a way out to the city.
            buttons.append(ResultButton(
                title: tr("Rematch", "Реванш"),
                caption: res.freeRematch == true ? tr("Free, once a day", "Бесплатно, раз в день") : nextFightNote,
                style: .primary,
                action: { rematch() }
            ))
            if let price = plainWeaponPrice {
                // Lost with steel nobody has worked on: the smith is the next
                // thing to try, and the card says what it costs (Art, 2026-12-31).
                buttons.append(ResultButton(
                    title: tr("Upgrade Your Weapon", "Улучши оружие"),
                    caption: tr("The smith, from \(price.formatted()) gold", "Кузнец, от \(price.formatted()) золота"),
                    style: .secondary,
                    action: { toTheSmith() }
                ))
            }
            buttons.append(ResultButton(title: tr("Arena", "Арена"), style: .ghost, action: { backToArena() }))
            buttons.append(ResultButton(title: tr("Castle", "Замок"), style: .ghost, action: { appState.leaveCombatToHub() }))
        } else if source == "arena" || source == "pvp" || source == "challenge" || (source == "bot" && isWin) {
            // "Next fight" for the arena, "Guild Hall" for challenges. A bot of the
            // arena counts: a newcomer's first wins are over bots, and the card had
            // nothing but a way out to the city (2026-12-28).
            if source == "challenge" {
                buttons.append(ResultButton(title: tr("Guild Hall", "Зал гильдии"), icon: "building.columns.fill", style: .primary, action: {
                    appState.combatData = nil
                    appState.combatResult = nil
                    appState.invalidateCache("quests")
                    appState.mainPath = NavigationPath()
                    DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
                        appState.mainPath.append(AppRoute.guildHall)
                    }
                }))
            } else {
                // A win asks for the next one, and says what it costs: the
                // same way back to the opponents (the spoils card, 2026-12-26).
                buttons.append(ResultButton(title: tr("Next fight", "Следующий бой"), caption: nextFightNote, style: .primary, action: {
                    goBack()
                }))
            }
            // Rival profile / message live in the duel header now (DuelResultInfo),
            // not as two more full-width buttons.
            // Back to Castle — leaves the arena; after a series this shows the
            // session summary on the way (AppState.leaveCombatToHub).
            buttons.append(ResultButton(title: tr("Back to Castle", "В замок"), style: .ghost, action: {
                appState.leaveCombatToHub()
            }))
        } else {
            // Used to push the session summary after EVERY fight — an extra
            // tap in the core loop. Now only after a series (leaveCombatToHub).
            buttons.append(ResultButton(title: tr("Continue", "Дальше"), icon: nil, style: .primary, action: {
                if source == "dungeon" || source == "deed" {
                    // A hunt on the world map (the server files it under "dungeon";
                    // bosses go back to their own room and never come here), or the
                    // fight of a place there ("deed"): the map it started from is
                    // still under this screen. It used to throw the hunter out to
                    // the city (audit 2026-12-25).
                    backToWhereItStarted()
                } else if appState.currentCharacter != nil {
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
                StarCondition(label: tr("Win", "Победа"), earned: true, spoken: tr("Win the fight: earned", "Победа в бою: получено")),
                StarCondition(
                    label: keptHalf ? tr("50%+ HP", "50%+ здоровья") : tr("\(hpPercent)% HP", "\(hpPercent)% здоровья"),
                    earned: keptHalf,
                    spoken: keptHalf
                        ? tr("Keep half your HP: earned", "Сохранить половину здоровья: получено")
                        : tr("Keep half your HP: missed, you had \(hpPercent) percent", "Сохранить половину здоровья: мимо, у тебя было \(hpPercent) процентов")
                ),
                StarCondition(
                    label: tr("Crit", "Крит"),
                    earned: landedCrit,
                    spoken: tr("Land a critical hit: \(landedCrit ? "earned" : "missed")", "Нанести критический удар: \(landedCrit ? "получено" : "мимо")")
                )
            ]
        }()

        // Build combat log entries (PvP / Arena only — dungeon rewards hide it)
        let combatLogEntries: [CombatLogSummaryEntry] = {
            guard let data = combatData, isDuel else {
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
        // A won fight on the arena's frame: the spoils card. Its notice stands
        // in for the illustration's subject and the title, and it has no stars.
        let spoils = spoilsInfo(res, family: card.family, pending: pending)
        let pendingLevel: RewardCellLevel? = pending
            ? appState.currentCharacter.flatMap { RewardCellLevel.after(level: $0.level, xp: $0.experience ?? 0, gained: 1) }
            : nil

        return BattleResultConfig(
            isVictory: isWin,
            title: isWin ? tr("Victory!", "Победа!") : tr("Defeat", "Поражение"),
            subtitle: nearMissSubtitle,
            illustrationImage: nil,
            starConditions: spoils == nil ? starConditions : nil,
            goldReward: res.goldReward ?? (pending ? 1 : nil),
            xpReward: res.xpReward ?? (pending ? 1 : nil),
            // A place beyond the wall has no rating: no cell is kept for it.
            ratingChange: source == "deed" ? nil : res.ratingChange ?? (pending ? 1 : nil),
            firstWinBonus: res.firstWinBonus == true,
            ratingRests: res.ratingRests == true,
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
            cardArt: spoils == nil ? card.art : RewardCardArt(subject: .none),
            rewardsPending: pending,
            spoils: spoils
        )
    }

    // MARK: - Reward card

    /// Where the fight was, what it was worth, who won it.
    /// Arena / PvP / challenge: the arena frame in the player's ladder tier. A
    /// defeat shows the winner painted big, the rival. A victory is the spoils
    /// card (`spoilsInfo`, 2026-12-26): the beaten rival on a bounty notice, and
    /// the art returned here is not drawn (until then it was your own hero,
    /// Art, 2026-12-24). Dungeon fights (boss and rush fights show their own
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
        case "arena", "pvp", "challenge", "deed":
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

    // MARK: - Spoils card

    /// The walk that takes pictures has no server to hear from (`DuelPreviewView`).
    private var isPhotographed: Bool {
        #if DEBUG
        return !DuelPreviewView.scenes.isEmpty
        #else
        return false
        #endif
    }

    /// A won fight on the arena's frame (arena, PvP, a challenge, training):
    /// who was beaten and where the rating stands now. Nil for a loss and for
    /// dungeon fights, which keep their own cards.
    /// `pending`: the server is still counting (a dice duel). The medallion and,
    /// when the hero's record says this is the day's first win, the ribbon keep
    /// their room, hidden, so the card does not grow when the answer lands.
    private func spoilsInfo(_ res: CombatResultInfo, family: RewardCardFamily, pending: Bool) -> ArenaSpoilsInfo? {
        guard isWin, family == .arena, let data = combatData else { return nil }
        let enemy = data.enemy
        let hero = appState.currentCharacter
        let ranked = source == "arena" || source == "pvp"
        let change = res.ratingChange ?? 0
        // The server's own figure first; the hero already carries the change
        // for arena / pvp fights (see `duelInfo`).
        let ratingAfter: Int?
        if change != 0 {
            ratingAfter = res.ratingAfter ?? hero?.pvpRating
        } else if pending, ranked {
            ratingAfter = hero?.pvpRating
        } else {
            ratingAfter = nil
        }
        return ArenaSpoilsInfo(
            rivalName: enemy.characterName,
            rivalLevel: enemy.level,
            rivalClass: enemy.characterClass,
            rivalSkinKey: enemy.avatar,
            rivalSeed: enemy.id,
            ratingAfter: ratingAfter,
            firstWin: FirstWinMultipliers(
                gold: cache.gameConfig?.firstWinGoldMult ?? AppConstants.firstWinMultiplier,
                xp: cache.gameConfig?.firstWinXpMult ?? AppConstants.firstWinMultiplier
            ),
            holdsFirstWinRoom: pending && ranked && hero?.firstWinToday == false,
            streak: ranked || source == "bot"
                ? WinStreakHook(run: hero?.pvpWinStreak ?? 0, bonuses: cache.gameConfig?.winStreakBonuses ?? AppConstants.winStreakBonuses)
                : nil,
            isStreakKnown: heroIsServers || isPhotographed,
            onViewRival: duelInfo(res)?.onViewRival
        )
    }

    /// What the next arena fight costs, under "Next fight": the free fights
    /// left today as the arena words them, else the stamina. Both figures are
    /// the server's (the hero, the game config). Until the hero has come back
    /// from the server after this fight the count of free fights is the one
    /// from before it, so nothing is said.
    private var nextFightNote: String? {
        guard heroIsServers, let hero = appState.currentCharacter else { return nil }
        let limit = cache.gameConfig?.freePvpPerDay ?? AppConstants.freePvpPerDay
        let left = limit - (hero.freePvpToday ?? 0)
        if left > 0 {
            return tr("\(left) of \(limit) free today", "Бесплатных сегодня: \(left) из \(limit)")
        }
        let cost = cache.gameConfig?.pvpStaminaCost ?? AppConstants.pvpStaminaCost
        return tr("\(cost) stamina", "\(cost) выносливости")
    }

    // MARK: - Duel (PvP header)

    /// You vs the rival for arena / pvp / challenge fights; nil for everything
    /// else (the classic card). The rival's profile and message actions moved
    /// here from the old VIEW OPPONENT / SEND MESSAGE buttons.
    private func duelInfo(_ res: CombatResultInfo) -> DuelResultInfo? {
        guard let data = combatData, isDuel else { return nil }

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
            // Nobody to look up or write to behind an `npc_` rival: a bot, the hero's own outline.
            onViewRival: enemy.id.hasPrefix("npc_") ? nil : {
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
            onMessageRival: enemy.id.hasPrefix("npc_") || enemy.isBot == true ? nil : {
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

    private func lootDetailModal(_ item: PendingLootItem) -> some View {
        SpoilsCard(loot: item) {
            withAnimation(MotionConstants.snappy) { selectedLootIndex = nil }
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

    /// Takes this screen off the stack and leaves what is under it. The fight is
    /// cleared only after the slide, as in `AppState.leaveCombatToHub`: cleared
    /// first, this screen redraws as "Could not start the battle" on its way out.
    private func backToWhereItStarted() {
        appState.invalidateCache("quests")
        guard !appState.mainPath.isEmpty else { goBack(); return }
        appState.mainPath.removeLast()
        let depth = appState.mainPath.count
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // A new fight pushed in the meantime keeps its own data.
            guard appState.mainPath.count <= depth else { return }
            appState.combatData = nil
            appState.combatResult = nil
        }
    }

    /// The price of +1 when the hero lost with a weapon that was never upgraded
    /// and can pay for it; nil otherwise, and once the smith's lesson is learnt.
    private var plainWeaponPrice: Int? {
        guard !isWin, let hero = appState.currentCharacter,
              let weapon = appState.cachedInventory?.first(where: { $0.isEquipped == true && $0.equippedSlot == "weapon" }),
              GuideManager.shared.upgradeLessonIsDue(
                heroId: hero.id, weaponLevel: weapon.upgradeLevel ?? 0, gold: hero.gold, level: hero.level
              ) else { return nil }
        return Item.upgradeCost(atLevel: 0)
    }

    /// Out of the fight and onto the hero's screen, where the smith takes over.
    private func toTheSmith() {
        appState.combatData = nil
        appState.combatResult = nil
        appState.invalidateCache("quests")
        appState.mainPath = NavigationPath()
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
            appState.mainPath.append(AppRoute.hero)
        }
    }

    /// A lost arena duel, against a player or one of the arena's bots.
    private var canRematch: Bool {
        !isWin && (source == "arena" || source == "pvp" || source == "bot")
    }

    /// The same rival again: free when the server said so, else an arena fight
    /// like any other. It waits for the lost duel to be settled first.
    private func rematch() {
        guard let data = combatData, canRematch else { return }
        guard !appState.combatSettling else {
            rematchWaits = true
            return
        }
        rematchWaits = false
        let isFree = data.result.freeRematch == true
        if !cache.isKillSwitchOn("pvp_enabled") {
            appState.showToast(tr("Arena closed", "Арена закрыта"), subtitle: tr("Back soon — try a dungeon meanwhile", "Скоро откроется. Сходи пока в подземелье"), type: .info)
            return
        }
        guard let hero = appState.currentCharacter else { return backToArena() }
        // The free fights are the server's count: until the hero is back from it, it decides.
        let hasFreeFight = (hero.freePvpToday ?? 0) < (cache.gameConfig?.freePvpPerDay ?? AppConstants.freePvpPerDay)
        if !isFree, heroIsServers, !hasFreeFight,
           hero.currentStamina < (cache.gameConfig?.pvpStaminaCost ?? AppConstants.pvpStaminaCost) {
            CharacterService.showOutOfStamina(appState: appState)
            return
        }

        let rival = data.enemy
        let isBot = rival.id.hasPrefix("npc_")
        AnalyticsService.shared.track(.pvpFightStart, ["bot": .bool(isBot), "rematch": .string(isFree ? "free" : "paid")])
        appState.invalidateCache("quests")
        // The duel takes this card's place; whatever the first one opened from
        // (the arena) stays under it.
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        appState.mainPath.append(AppRoute.interactiveBattle(
            characterId: hero.id,
            opponentId: rival.id,
            attackerMaxHp: hero.maxHp,
            defenderMaxHp: rival.maxHp,
            opponentType: isBot ? .bot : .pvp,
            rematchOf: isFree ? data.matchId : nil,
            rival: DuelRivalHint(name: rival.characterName, level: rival.level,
                                 characterClass: rival.characterClass, avatar: rival.avatar)
        ))
        // Cleared once the card is gone, or it would flash its error on the way out (B14).
        let lostMatch = data.matchId
        let state = appState
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard state.combatResult?.matchId == lostMatch else { return }
            state.combatData = nil
            state.combatResult = nil
        }
    }

    /// To the arena's opponents, under this card.
    private func backToArena() {
        appState.combatData = nil
        appState.combatResult = nil
        appState.invalidateCache("quests")
        let removals = appState.mainPath.count - 1
        if removals > 0 { appState.mainPath.removeLast(removals) }
    }

    private func goBack() {
        let currentSource = source
        if currentSource == "arena" || currentSource == "pvp" { return backToArena() }
        // A bot met in the arena: the opponents are under this screen.
        if currentSource == "bot", appState.mainPath.count > 1 { return backToArena() }
        appState.combatData = nil
        appState.combatResult = nil
        appState.invalidateCache("quests")

        if currentSource == "dungeon" || currentSource == "dungeon_rush" {
            // Pop back to DungeonRoomDetailView (remove combatResult screen only)
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        } else {
            appState.mainPath = NavigationPath()
        }
    }
}
