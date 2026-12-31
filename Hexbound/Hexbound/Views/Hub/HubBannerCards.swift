import SwiftUI

// MARK: - First Win Bonus Card

struct FirstWinBonusCard: View {
    @Environment(AppState.self) private var appState

    private var earnsXp: Bool { appState.currentCharacter?.earnsXp ?? true }

    var body: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            HapticManager.medium()
            appState.mainPath.append(AppRoute.arena)
        } label: {
            // One forged strip instead of a big template card over the map
            // (Art, 2026-12-21: "слишком шаблонный"): the medal on a round stud,
            // the name in Pirata, the doubles on forged tags.
            HStack(spacing: LayoutConstants.spaceSM) {
                Image("reward-first-win")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .frame(width: 44, height: 44)
                    .background(ForgedIconPlate(kind: .gold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("First Win Bonus", "Бонус за первую победу"))
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(tr("Win a duel today", "Выиграй сегодня дуэль"))
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
                ForgedTag(text: "×2", icon: "icon-gold", ink: DarkFantasyTheme.goldBright, height: 26)
                // At the level cap the XP doubles into nothing.
                if earnsXp {
                    ForgedTag(text: "×2", icon: "icon-xp", ink: DarkFantasyTheme.goldBright, height: 26)
                }
            }
            .padding(.leading, LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .forgedWell(tint: DarkFantasyTheme.gold)
            .glowPulse(color: DarkFantasyTheme.gold, intensity: 0.25)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("First win bonus: double gold\(earnsXp ? " and double XP" : "") for your first arena win today")
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Battle Invite Banner

/// Shows on Hub when there are pending incoming PvP challenges.
/// Single invite: shows challenger info + FIGHT / DECLINE buttons.
/// Multiple invites: shows first invite + "N more" counter.
/// Hidden when no pending challenges exist.
struct BattleInviteBanner: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var isAccepting = false
    @State private var isDeclining = false

    private var challenges: [IncomingChallenge] {
        cache.incomingChallenges
    }

    private var firstChallenge: IncomingChallenge? {
        challenges.first
    }

    var body: some View {
        if let challenge = firstChallenge {
            inviteCard(challenge)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private func inviteCard(_ challenge: IncomingChallenge) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceSM) {
                AvatarImageView(
                    skinKey: challenge.challenger.avatar,
                    characterClass: challenge.challenger.classEnum,
                    size: 36
                )
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: .iron))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Battle Challenge", "Вызов на бой"))
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(tr("\(challenge.challenger.characterName) · Lv.\(challenge.challenger.level) · \(challenge.challenger.rankName)", "\(challenge.challenger.characterName) · Ур.\(challenge.challenger.level) · \(challenge.challenger.rankName)"))
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: LayoutConstants.spaceXS)

                // The rest of the challenges wait in the Guild Hall.
                if challenges.count > 1 {
                    Button {
                        HapticManager.light()
                        appState.mainPath.append(AppRoute.guildHall)
                    } label: {
                        ForgedTag(text: "+\(challenges.count - 1)", icon: "icon-fights", ink: DarkFantasyTheme.goldBright)
                            .frame(minHeight: LayoutConstants.touchMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isAccepting || isDeclining)
                    .accessibilityLabel("View all \(challenges.count) challenges")
                }
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                Button {
                    acceptChallenge(challenge)
                } label: {
                    inviteButtonLabel(tr("Fight", "В бой"), busy: isAccepting)
                }
                .buttonStyle(.compactFight)

                Button {
                    declineChallenge(challenge)
                } label: {
                    inviteButtonLabel(tr("Decline", "Отказать"), busy: isDeclining)
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
            }
            .disabled(isAccepting || isDeclining)
        }
        .modifier(ForgedBannerStrip(tint: DarkFantasyTheme.btnOrangePrimary))
    }

    private func inviteButtonLabel(_ title: String, busy: Bool) -> some View {
        Group {
            if busy {
                ForgedCogLoader().scaleEffect(0.7)
            } else {
                Text(title)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 44)
    }

    // MARK: - Actions

    /// Pops the combat screen pushed on tap — only if it is still the top
    /// route (the player may have navigated away while the accept was in flight).
    private func popCombat(ifDepth combatDepth: Int) {
        if appState.mainPath.count == combatDepth, combatDepth > 0 {
            appState.mainPath.removeLast()
        }
    }

    private func acceptChallenge(_ challenge: IncomingChallenge) {
        guard !isAccepting else { return }

        // Client-side stamina pre-check
        let staminaCost = cache.gameConfig?.pvpStaminaCost ?? AppConstants.pvpStaminaCost
        if (appState.currentCharacter?.currentStamina ?? 0) < staminaCost {
            CharacterService.showOutOfStamina(appState: appState)
            return
        }

        guard let charId = appState.currentCharacter?.id else { return }

        // Dice duel (2026-12-20): fought on the dice board, accepted by
        // /pvp/match/start (see GuildHallViewModel.acceptChallenge). The
        // auto-fight below is the fallback when dice combat is off.
        if cache.interactiveCombatEnabled, !appState.interactiveCombatLocallyDisabled,
           let char = appState.currentCharacter {
            HapticManager.heavy()
            cache.cacheIncomingChallenges(cache.incomingChallenges.filter { $0.id != challenge.id })
            appState.mainPath.append(AppRoute.interactiveBattle(
                characterId: charId,
                opponentId: challenge.challenger.id,
                attackerMaxHp: char.maxHp,
                defenderMaxHp: char.maxHp,
                opponentType: .pvp,
                challengeId: challenge.id,
                rival: DuelRivalHint(name: challenge.challenger.characterName, level: challenge.challenger.level,
                                     characterClass: challenge.challenger.classEnum, avatar: challenge.challenger.avatar)
            ))
            return
        }

        isAccepting = true
        HapticManager.heavy()

        // Latency pass (2026-10-15): push the combat screen on the tap — it
        // shows "preparing" until the server-resolved duel lands (the duel is
        // computed in this one request). Popped again if the accept fails.
        appState.combatData = nil
        appState.combatResult = nil
        appState.resolveResult = nil
        appState.pendingLoot = []
        appState.mainPath.append(AppRoute.combat)
        let combatDepth = appState.mainPath.count

        Task {
            do {
                let result = try await ChallengeService.shared.acceptChallenge(
                    characterId: charId,
                    challengeId: challenge.id
                )

                // Build CombatData for playback
                let playerFighter = CombatFighter(
                    id: result.defender.id,
                    characterName: result.defender.characterName,
                    characterClass: CharacterClass(rawValue: result.defender.characterClass) ?? .warrior,
                    origin: CharacterOrigin(rawValue: result.defender.origin ?? "human") ?? .human,
                    level: result.defender.level,
                    maxHp: result.defender.maxHp,
                    currentHp: nil,
                    avatar: result.defender.avatar
                )
                let enemyFighter = CombatFighter(
                    id: result.challenger.id,
                    characterName: result.challenger.characterName,
                    characterClass: CharacterClass(rawValue: result.challenger.characterClass) ?? .warrior,
                    origin: CharacterOrigin(rawValue: result.challenger.origin ?? "human") ?? .human,
                    level: result.challenger.level,
                    maxHp: result.challenger.maxHp,
                    currentHp: nil,
                    avatar: result.challenger.avatar
                )
                let combatResultInfo = CombatResultInfo(
                    isWin: result.won,
                    winnerId: result.winnerId,
                    goldReward: result.goldReward,
                    xpReward: result.xpReward,
                    turnsTaken: result.totalTurns,
                    ratingChange: result.ratingChange,
                    ratingBefore: nil, ratingAfter: nil, tierChange: nil,
                    firstWinBonus: nil, leveledUp: nil, newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil
                )
                let combatData = CombatData(
                    player: playerFighter, enemy: enemyFighter,
                    combatLog: result.combatLog, result: combatResultInfo,
                    rewards: CombatRewards(gold: result.goldReward, xp: result.xpReward),
                    source: "challenge", matchId: result.matchId
                )

                // Deliver to the already-visible combat screen
                appState.combatData = combatData
                appState.resolveResult = ResolveResult(
                    verified: true, clientMatches: true,
                    serverWinnerId: result.winnerId,
                    goldReward: result.goldReward, xpReward: result.xpReward,
                    ratingChange: result.ratingChange,
                    // Challenge endpoint doesn't expose absolute rating bounds yet —
                    // RewardsBlock falls back to delta-only on nil.
                    ratingBefore: nil, ratingAfter: nil, tierChange: nil,
                    firstWinBonus: false, leveledUp: false,
                    newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil,
                    loot: [],
                    staminaCurrent: appState.currentCharacter?.currentStamina ?? 0,
                    staminaMax: appState.currentCharacter?.maxStamina ?? 180,
                    matchId: result.matchId,
                    durabilityDegraded: [], hpCurrent: nil, hpMax: nil
                )

                // Remove from cache
                cache.cacheIncomingChallenges(
                    cache.incomingChallenges.filter { $0.id != challenge.id }
                )
            } catch let apiError as APIError {
                popCombat(ifDepth: combatDepth)
                switch apiError {
                case .serverError(_, let msg):
                    appState.showToast(msg, type: .error)
                default:
                    appState.showToast(apiError.localizedDescription, type: .error)
                }
                HapticManager.error()
            } catch {
                popCombat(ifDepth: combatDepth)
                appState.showToast(tr("Failed to start duel", "Дуэль не началась"), type: .error)
                HapticManager.error()
            }
            isAccepting = false
        }
    }

    private func declineChallenge(_ challenge: IncomingChallenge) {
        guard !isDeclining else { return }
        isDeclining = true
        HapticManager.light()

        // Optimistic: remove from cache
        let savedChallenges = cache.incomingChallenges
        cache.cacheIncomingChallenges(
            cache.incomingChallenges.filter { $0.id != challenge.id }
        )

        Task {
            guard let charId = appState.currentCharacter?.id else {
                isDeclining = false
                return
            }
            do {
                try await ChallengeService.shared.declineChallenge(
                    characterId: charId,
                    challengeId: challenge.id
                )
                appState.showToast(tr("Challenge declined", "Вызов отклонён"), type: .info)
            } catch {
                // Revert on failure
                cache.cacheIncomingChallenges(savedChallenges)
                appState.showToast(tr("Failed to decline", "Отказать не удалось"), type: .error)
            }
            isDeclining = false
        }
    }
}

// MARK: - Quest Reward Widget

/// Shows on Hub when there are completed-but-unclaimed daily quests.
/// Single quest: shows title + reward + Claim button.
/// Multiple quests: shows summary "X rewards ready" + Go to Quests button.
/// Hidden when no claimable quests exist.
struct QuestRewardWidget: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var claimingId: String?

    private var claimableQuests: [Quest] {
        appState.cachedTypedQuests?.filter(\.canClaim) ?? []
    }

    var body: some View {
        if !claimableQuests.isEmpty {
            questContent()
                .transition(.opacity.combined(with: .move(edge: .top)))
                .animation(.easeOut(duration: 0.3), value: claimableQuests.count)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func questContent() -> some View {
        if claimableQuests.count == 1, let quest = claimableQuests.first {
            singleQuestCard(quest)
        } else {
            multiQuestCard()
        }
    }

    // MARK: - Single Quest

    private func singleQuestCard(_ quest: Quest) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            questStud

            VStack(alignment: .leading, spacing: 2) {
                Text(quest.title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                rewardRow(gold: quest.rewardGold, xp: quest.rewardXp, gems: quest.rewardGems)
            }

            Spacer(minLength: LayoutConstants.spaceXS)

            Button {
                claimQuest(quest)
            } label: {
                if claimingId == quest.id {
                    ForgedCogLoader()
                        .tint(DarkFantasyTheme.textOnGold)
                        .frame(width: 60)
                } else {
                    Text(tr("Claim", "Забрать"))
                        .frame(minWidth: 60)
                }
            }
            .buttonStyle(.compactPrimary)
            .disabled(claimingId != nil)
            .accessibilityLabel("Claim quest reward: \(quest.title)")
        }
        .modifier(ForgedBannerStrip())
    }

    // MARK: - Multiple Quests

    private func multiQuestCard() -> some View {
        Button {
            SFXManager.shared.play(.uiTap)
            HapticManager.medium()
            appState.openQuests()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                questStud

                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("\(claimableQuests.count) Rewards Ready", "Наград готово: \(claimableQuests.count)"))
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text(tr("Tap to claim your quest rewards", "Нажми и забери награды за задания"))
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: LayoutConstants.spaceXS)

                Image("ui-arrow-right")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
            }
            .modifier(ForgedBannerStrip())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The painted quest scroll on the gold stud, as on `ActiveQuestBanner`.
    private var questStud: some View {
        Image("arena-quest-scroll")
            .resizable()
            .scaledToFit()
            .frame(width: 30, height: 30)
            .frame(width: 44, height: 44)
            .background(ForgedIconPlate(kind: .gold))
            .accessibilityHidden(true)
    }

    // MARK: - Rewards

    private func rewardRow(gold: Int, xp: Int, gems: Int?) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if gold > 0 { rewardAmount("icon-gold", gold, name: "gold") }
            if xp > 0, appState.currentCharacter?.earnsXp ?? true { rewardAmount("icon-xp", xp, name: tr("XP", "Опыт")) }
            if let gems, gems > 0 { rewardAmount("icon-gems", gems, name: "gems") }
        }
    }

    /// The icon says which currency it is; the number is one ink for all three.
    private func rewardAmount(_ icon: String, _ amount: Int, name: String) -> some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
            Text("+\(amount)")
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(amount) \(name)")
    }

    // MARK: - Claim Logic

    private func claimQuest(_ quest: Quest) {
        guard claimingId == nil else { return }
        claimingId = quest.id
        // Tap feedback now; the CLAIMED modal opens immediately inside
        // claimQuestOptimistically (latency pass 2026-10-15).
        HapticManager.success()
        SFXManager.shared.play(.uiQuestComplete)
        Task {
            let service = QuestService(appState: appState)
            await service.claimQuestOptimistically(quest, cache: cache)
            claimingId = nil
        }
    }
}

// MARK: - Forged Banner Strip

/// The painted strip every compact banner sits on (hub, arena, inbox): the same insets and forged
/// well as `FirstWinBonusCard`. Replaced the code-drawn navy card with a cyan
/// stroke (Art, 2026-12-23: "не кастомный баннер").
struct ForgedBannerStrip: ViewModifier {
    var tint: Color = DarkFantasyTheme.gold

    func body(content: Content) -> some View {
        content
            .padding(.leading, LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .forgedWell(tint: tint)
    }
}
