import SwiftUI

// MARK: - FTUE Objective Definitions (3-Step Guided Onboarding)

/// First-Time User Experience objectives — shown as a full screen after character creation.
/// These are the "big 3" guided steps, NOT the contextual tooltips (those are `TutorialStep`).
enum FTUEObjective: String, CaseIterable, Identifiable {
    case firstBattle   = "ftue_first_battle"
    case gearUp        = "ftue_gear_up"
    case exploreDungeon = "ftue_explore_dungeon"

    var id: String { rawValue }

    /// Display order index (0-based)
    var index: Int {
        switch self {
        case .firstBattle:    return 0
        case .gearUp:         return 1
        case .exploreDungeon: return 2
        }
    }

    /// User-facing title
    var title: String {
        switch self {
        case .firstBattle:    return tr("FIRST BATTLE", "ПЕРВЫЙ БОЙ")
        case .gearUp:         return tr("GEAR UP", "ОДЕНЬСЯ")
        case .exploreDungeon: return tr("EXPLORE DUNGEON", "В ПОДЗЕМЕЛЬЕ")
        }
    }

    /// User-facing description
    var subtitle: String {
        switch self {
        case .firstBattle:    return tr("Fight your first opponent in the Arena", "Проведи первый бой на арене")
        case .gearUp:         return tr("Equip your first item from the Shop", "Надень первую вещь из лавки")
        case .exploreDungeon: return tr("Complete Floor 1 of the Normal Dungeon", "Пройди первый этаж подземелья")
        }
    }

    /// Icon asset name (game assets, not SF Symbols)
    var iconAsset: String {
        switch self {
        case .firstBattle:    return "icon-fights"
        case .gearUp:         return "icon-equipment"
        case .exploreDungeon: return "icon-dungeon"
        }
    }

    /// SF Symbol fallback if icon asset missing
    var fallbackIcon: String {
        switch self {
        case .firstBattle:    return "shield.lefthalf.filled"
        case .gearUp:         return "bag.fill"
        case .exploreDungeon: return "door.left.hand.open"
        }
    }

    /// NPC dialog for this step
    var npcDialog: String {
        switch self {
        case .firstBattle:
            return "Start with the arena. Lose, and you will at least learn how it is done."
        case .gearUp:
            return "Alive? Good. Now go to the shop and put something on. Skin is poor armour."
        case .exploreDungeon:
            return "You are ready to go down. Clear the first floor, and the last seal will break."
        }
    }

    /// CTA button label
    var ctaLabel: String {
        switch self {
        case .firstBattle:    return tr("GO TO ARENA", "НА АРЕНУ")
        case .gearUp:         return tr("GO TO SHOP", "В ЛАВКУ")
        case .exploreDungeon: return tr("GO TO DUNGEON", "В ПОДЗЕМЕЛЬЕ")
        }
    }

    /// The Hub quest that pays for this trial (server: `TUTORIAL_QUESTS`). The gate pays
    /// nothing itself: its tiles used to promise gold, XP and gems that no one granted
    /// (QA 2026-12-27). nil = no quest for one fight, the fight pays for itself.
    var questId: String? {
        switch self {
        case .firstBattle:    return nil
        case .gearUp:         return "equip_gear"
        case .exploreDungeon: return "first_dungeon"
        }
    }

    /// What the trial brings when no quest pays for it (or it has paid already).
    var gateSpoils: String? {
        switch self {
        case .firstBattle:    return "Every arena fight pays gold and XP, a lost one too."
        case .gearUp:         return nil
        case .exploreDungeon: return "A beaten boss pays gold and XP."
        }
    }

    /// Name of the trial on the Gate of Trials screen.
    var trialName: String {
        switch self {
        case .firstBattle:    return tr("First Blood", "Первая кровь")
        case .gearUp:         return tr("Warrior’s Gear", "Снаряжение бойца")
        case .exploreDungeon: return tr("Into the Depths", "В глубину")
        }
    }

    /// Roman numeral of the seal.
    var numeral: String { ["I", "II", "III"][index] }

    /// Grotmund's line while this trial is the current one.
    var gateLine: String {
        switch self {
        case .firstBattle:
            return "Three seals hold this gate. The first breaks in the arena. Win or lose, it does not matter."
        case .gearUp:
            return "Ha! The gate felt that. Now put something on. Any armour is better than a shirt."
        case .exploreDungeon:
            return "One seal left. Go down into the dungeon and clear the first floor. Then come back. That part is important."
        }
    }

    /// One-line goal on the trial card.
    var gateGoal: String {
        switch self {
        case .firstBattle:    return "Fight your first opponent in the arena."
        case .gearUp:         return "Put on any piece of armour, from the shop or from your bag."
        case .exploreDungeon: return "Clear the first floor of the dungeon."
        }
    }

    /// Short CTA on the gate screen.
    var gateCTA: String {
        switch self {
        case .firstBattle:    return tr("ENTER THE ARENA", "ВЫЙТИ НА АРЕНУ")
        case .gearUp:         return tr("TO THE SHOP", "В ЛАВКУ")
        case .exploreDungeon: return tr("INTO THE DUNGEON", "В ПОДЗЕМЕЛЬЕ")
        }
    }

    /// The required previous objective (nil for first step)
    var prerequisite: FTUEObjective? {
        switch self {
        case .firstBattle:    return nil
        case .gearUp:         return .firstBattle
        case .exploreDungeon: return .gearUp
        }
    }
}

// MARK: - FTUE State

// MARK: - Tutorial Step Definitions

/// Each tutorial step is a contextual tooltip shown once on a specific screen.
enum TutorialStep: String, CaseIterable {
    // Hub screen (post-onboarding)
    case hubCharacterCard   = "hub_character_card"
    case hubCityMap         = "hub_city_map"
    case hubDailyLogin      = "hub_daily_login"
    case hubStamina         = "hub_stamina"

    // Arena
    case arenaOpponent      = "arena_opponent"
    case arenaStance        = "arena_stance"

    // Shop
    case shopGems           = "shop_gems"

    // Dungeon
    case dungeonEntry       = "dungeon_entry"

    /// User-facing title
    var title: String {
        switch self {
        case .hubCharacterCard: return tr("Your Hero", "Твой герой")
        case .hubCityMap:       return tr("Explore the City", "Осмотри город")
        case .hubDailyLogin:    return tr("Daily Rewards", "Ежедневные награды")
        case .hubStamina:       return tr("Stamina", "Выносливость")
        case .arenaOpponent:    return tr("Pick Your Fight", "Выбери соперника")
        case .arenaStance:      return tr("Combat Stance", "Боевая стойка")
        case .shopGems:         return "The Merchant"
        case .dungeonEntry:     return tr("Dungeons", "Подземелья")
        }
    }

    /// User-facing description
    var message: String {
        switch self {
        case .hubCharacterCard:
            return "Tap your hero to see stats, gear and bag."
        case .hubCityMap:
            return "Tap a building to go in."
        case .hubDailyLogin:
            return "A free reward every day. Come several days in a row and it gets better."
        case .hubStamina:
            return "Stamina comes back by itself. If you cannot wait, buy a vial here."
        case .arenaOpponent:
            return "Look at your rival’s level and class before you fight."
        case .arenaStance:
            return "Your stance decides what you strike and what you cover. Tap to change it."
        case .shopGems:
            return "Gold buys gear and potions. Tap a thing to see what it gives before you pay."
        case .dungeonEntry:
            return "Every cleared floor pays experience and gold. Sometimes a thing drops too."
        }
    }

    /// Arrow direction — where the tooltip arrow points
    var arrowEdge: Edge {
        switch self {
        case .hubCharacterCard: return .top
        case .hubCityMap:       return .bottom
        case .hubDailyLogin:    return .trailing
        case .hubStamina:       return .top
        case .arenaOpponent:    return .bottom
        case .arenaStance:      return .top
        case .shopGems:         return .top
        case .dungeonEntry:     return .top
        }
    }

    /// NPC name displayed in storytelling dialogue
    var npcName: String {
        switch self {
        case .shopGems:         return "Merchant"
        case .arenaOpponent, .arenaStance: return "Arena Master"
        case .dungeonEntry:     return "Dungeon Keeper"
        default:                return "Guide"
        }
    }

    /// NPC image asset for storytelling portrait
    var npcImageAsset: String {
        switch self {
        case .shopGems:         return NPCSpeaker.merchant.portrait
        case .arenaOpponent, .arenaStance: return NPCSpeaker.arena.portrait
        case .dungeonEntry:     return NPCSpeaker.dungeon.portrait
        default:                return NPCSpeaker.tavern.portrait
        }
    }

    /// SF Symbol fallback if NPC image asset is missing
    var npcFallbackIcon: String {
        switch self {
        case .shopGems:         return "bag.fill"
        case .arenaOpponent, .arenaStance: return "shield.lefthalf.filled"
        case .dungeonEntry:     return "door.left.hand.open"
        default:                return "person.fill"
        }
    }
}

// MARK: - Server Tutorial DTOs

struct TutorialQuestState: Codable, Identifiable, Equatable {
    let id: String
    let questId: String
    let target: Int
    let progress: Int
    let isCompleted: Bool
    let rewardClaimed: Bool
    let title: String?
    let npcMessage: String?
    /// What the quest pays (gold already paid on this account shows as 0).
    /// Optional: older servers don't send it.
    var rewards: TutorialQuestRewardPayload? = nil
}

struct AvailableTutorialQuest: Decodable, Identifiable, Equatable {
    let id: String
    let title: String
    let npcMessage: String
    let target: Int
}

struct TutorialStateResponse: Decodable {
    let tutorialStep: Int
    let tutorialSkipped: Bool
    let referralCode: String?
    let unlockedBuildings: [String: Bool]
    let quests: [TutorialQuestState]
    let availableQuests: [AvailableTutorialQuest]
}

struct TutorialInitRequest: Encodable {
    let characterId: String
    let referralCode: String?
}

struct TutorialInitResponse: Decodable {
    let tutorialStep: Int
    /// The starter weapon's inventory row (server: `weapon`). Optional so older
    /// backends without the field still decode.
    let weapon: StarterWeaponRef?
}

struct StarterWeaponRef: Decodable {
    let id: String
}

struct TutorialSkipResponse: Decodable {
    let tutorialStep: Int
    let tutorialSkipped: Bool
}

enum TutorialQuestAction: String, Encodable {
    case progress
    case claim
}

struct TutorialQuestRequest: Encodable {
    let characterId: String
    let questId: String
    let action: TutorialQuestAction
    let amount: Int?
}

struct TutorialQuestRewardPayload: Codable, Equatable {
    let gold: Int?
    let itemCatalogId: String?
    let consumableType: String?
    let consumableAmount: Int?
}

struct TutorialQuestClaimResponse: Decodable {
    let claimed: Bool
    let goldDelta: Int?
    let rewards: TutorialQuestRewardPayload?
}

// MARK: - Tutorial Manager

/// Tracks which tutorial steps have been shown. Persists via UserDefaults.
@MainActor @Observable
final class TutorialManager {
    static let shared = TutorialManager()

    private(set) var completedSteps: Set<String>
    /// Currently visible tooltip (only one at a time)
    var activeStep: TutorialStep?

    private let defaults = UserDefaults.standard

    private init() {
        let saved = defaults.stringArray(forKey: AppConstants.udTutorialCompleted) ?? []
        completedSteps = Set(saved)

        let ftueSaved = defaults.stringArray(forKey: AppConstants.udFTUECompleted) ?? []
        ftueCompleted = Set(ftueSaved)
        ftueDismissed = defaults.bool(forKey: AppConstants.udFTUEDismissed)
    }

    // MARK: - Public API

    /// Returns true if this step hasn't been shown yet.
    func shouldShow(_ step: TutorialStep) -> Bool {
        !completedSteps.contains(step.rawValue)
    }

    /// Try to present a tooltip. Only succeeds if no other tooltip is active
    /// and this step hasn't been completed yet.
    func tryShow(_ step: TutorialStep) {
        // The guided tutorial speaks for itself; no tooltip on top of it.
        guard activeStep == nil, shouldShow(step), !GuideManager.shared.isRunning else { return }
        withAnimation(.easeOut(duration: 0.3)) {
            activeStep = step
        }
    }

    /// Mark current step complete and dismiss.
    func dismiss() {
        guard let step = activeStep else { return }
        completedSteps.insert(step.rawValue)
        persist()
        withAnimation(.easeIn(duration: 0.2)) {
            activeStep = nil
        }
    }

    /// Skip all remaining tutorials.
    func skipAll() {
        for step in TutorialStep.allCases {
            completedSteps.insert(step.rawValue)
        }
        persist()
        withAnimation(.easeIn(duration: 0.2)) {
            activeStep = nil
        }
    }

    /// Mark onboarding complete (all hub intro steps).
    func completeHubOnboarding() {
        completedSteps.insert(TutorialStep.hubCharacterCard.rawValue)
        completedSteps.insert(TutorialStep.hubCityMap.rawValue)
        completedSteps.insert(TutorialStep.hubDailyLogin.rawValue)
        persist()
    }

    /// Reset tutorials (for dev/testing).
    func reset() {
        completedSteps.removeAll()
        persist()
        activeStep = nil
    }

    // MARK: - FTUE Objectives (3-Step Guided Onboarding)

    /// Completed FTUE objective IDs
    private(set) var ftueCompleted: Set<String>
    /// Whether user has dismissed the FTUE screen entirely
    private(set) var ftueDismissed: Bool
    /// Hero whose FTUE progress is loaded. FTUE used to be device-wide, so a
    /// second hero opened at "2/3 steps complete" with no fight (QA 2026-12-16).
    private var ftueCharacterId: String?

    private var ftueDoneKey: String {
        ftueCharacterId.map { "\(AppConstants.udFTUECompleted).\($0)" } ?? AppConstants.udFTUECompleted
    }
    private var ftueDismissedKey: String {
        ftueCharacterId.map { "\(AppConstants.udFTUEDismissed).\($0)" } ?? AppConstants.udFTUEDismissed
    }
    private var ftueSealsSeenKey: String {
        ftueCharacterId.map { "ftueSealsSeen.\($0)" } ?? "ftueSealsSeen"
    }

    /// Seals the Gate of Trials has already shown breaking. When fewer than
    /// the completed objectives, the next visit plays the break.
    private(set) var ftueSealsSeen: Int = 0
    /// Whether the gate finale (all three seals) has been shown.
    private(set) var ftueFinaleSeen: Bool = false

    /// A seal broke since the gate was last shown (finale included).
    var ftueSealBreakPending: Bool {
        guard ftueCharacterId != nil else { return false }
        if isFTUEComplete { return !ftueFinaleSeen && !ftueDismissed }
        return !ftueDismissed && ftueCompletedCount > ftueSealsSeen
    }

    func markSealsSeen() {
        ftueSealsSeen = ftueCompletedCount
        defaults.set(ftueSealsSeen, forKey: ftueSealsSeenKey)
        if isFTUEComplete {
            ftueFinaleSeen = true
            defaults.set(true, forKey: ftueSealsSeenKey + ".finale")
        }
    }

    private func loadSealsSeen() {
        if defaults.object(forKey: ftueSealsSeenKey) != nil {
            ftueSealsSeen = defaults.integer(forKey: ftueSealsSeenKey)
            ftueFinaleSeen = defaults.bool(forKey: ftueSealsSeenKey + ".finale")
        } else {
            // First time with the gate: don't replay seals broken before it existed.
            ftueSealsSeen = ftueCompletedCount
            ftueFinaleSeen = isFTUEComplete
            defaults.set(ftueSealsSeen, forKey: ftueSealsSeenKey)
            defaults.set(ftueFinaleSeen, forKey: ftueSealsSeenKey + ".finale")
        }
    }

    /// Switch FTUE progress to this hero. A hero from before per-hero FTUE
    /// (has fought, no saved key) carries the old device-wide progress; a
    /// hero with no fights starts clean.
    func loadFTUE(characterId: String, hasFought: Bool) {
        guard ftueCharacterId != characterId else { return }
        ftueCharacterId = characterId
        if let saved = defaults.stringArray(forKey: ftueDoneKey) {
            ftueCompleted = Set(saved)
            ftueDismissed = defaults.bool(forKey: ftueDismissedKey)
            // A hero who fought a dice duel before 1.0.5 never got seal I
            // (B60): the fight count on the server is the proof.
            if hasFought, ftueCompleted.insert(FTUEObjective.firstBattle.rawValue).inserted {
                persistFTUE()
            }
            loadSealsSeen()
            return
        }
        if hasFought {
            ftueCompleted = Set(defaults.stringArray(forKey: AppConstants.udFTUECompleted) ?? [])
            ftueDismissed = defaults.bool(forKey: AppConstants.udFTUEDismissed)
        } else {
            ftueCompleted = []
            ftueDismissed = false
        }
        persistFTUE()
        loadSealsSeen()
    }

    /// The current active FTUE objective (first uncompleted)
    var currentFTUEObjective: FTUEObjective? {
        FTUEObjective.allCases.first { !ftueCompleted.contains($0.rawValue) }
    }

    /// Number of completed FTUE objectives
    var ftueCompletedCount: Int {
        FTUEObjective.allCases.filter { ftueCompleted.contains($0.rawValue) }.count
    }

    /// Whether all 3 FTUE objectives are done
    var isFTUEComplete: Bool {
        FTUEObjective.allCases.allSatisfy { ftueCompleted.contains($0.rawValue) }
    }

    /// Whether the FTUE screen should be shown
    var shouldShowFTUE: Bool {
        !ftueDismissed && !isFTUEComplete
    }

    /// Mark an FTUE objective as completed
    func completeFTUEObjective(_ objective: FTUEObjective) {
        ftueCompleted.insert(objective.rawValue)
        persistFTUE()
    }

    /// Dismiss the FTUE screen permanently
    func dismissFTUE() {
        ftueDismissed = true
        defaults.set(true, forKey: ftueDismissedKey)
    }

    /// Settings, the tutorial again: trials that were skipped come back with it,
    /// from the seal they stopped at. Seals already broken don't break again.
    func restoreTrials() {
        guard ftueCharacterId != nil, ftueDismissed, !isFTUEComplete else { return }
        ftueDismissed = false
        persistFTUE()
        markSealsSeen()
    }

    private func persistFTUE() {
        defaults.set(Array(ftueCompleted), forKey: ftueDoneKey)
        defaults.set(ftueDismissed, forKey: ftueDismissedKey)
    }

    /// Gold the Hub quest behind this trial still owes: the server's own number, 0 once
    /// it is claimed, was paid on another hero, or the quest has not been handed out.
    func questGold(for objective: FTUEObjective) -> Int {
        guard let id = objective.questId,
              let quest = tutorialQuests.first(where: { $0.questId == id }), !quest.rewardClaimed
        else { return 0 }
        return quest.rewards?.gold ?? 0
    }

    /// Gold of the trials' quests that are done and not claimed yet.
    var ftueGoldToClaim: Int {
        FTUEObjective.allCases
            .filter { objective in tutorialQuests.contains { $0.questId == objective.questId && $0.isCompleted } }
            .reduce(0) { $0 + questGold(for: $1) }
    }

    // MARK: - Server-Synced Tutorial (Hard Guided + Quests)

    /// Server tutorial step: 0=new, 1=weapon_equipped, 2=first_fight, 3=completed
    private(set) var serverTutorialStep: Int = 3
    /// Whether tutorial was skipped via "I'm experienced" button
    private(set) var tutorialSkipped: Bool = false
    /// Whether the hard guided tutorial should be shown
    var shouldShowHardTutorial: Bool {
        serverTutorialStep < 3 && !tutorialSkipped
    }
    /// Building unlock levels (mirrors server config)
    private(set) var unlockedBuildings: [String: Bool] = [:]
    /// Active tutorial quests from server
    private(set) var tutorialQuests: [TutorialQuestState] = []
    /// Whose quests those are.
    @ObservationIgnored private var questsHeroId: String?
    /// Available quests not yet started
    private(set) var availableQuests: [AvailableTutorialQuest] = []
    /// Referral code
    private(set) var referralCode: String?

    private static func questsKey(_ characterId: String) -> String { "tutorial.quests.\(characterId)" }

    /// The quests as they stood last time, until the server answers: the keeper's circle
    /// came a second after the others and pushed them down under the finger (QA 2026-12-28).
    func restoreQuests(characterId: String) {
        guard questsHeroId != characterId else { return }
        questsHeroId = characterId
        tutorialQuests = defaults.data(forKey: Self.questsKey(characterId))
            .flatMap { try? JSONDecoder().decode([TutorialQuestState].self, from: $0) } ?? []
    }

    /// Fetch tutorial state from server
    func fetchTutorialState(characterId: String) async {
        do {
            let response: TutorialStateResponse = try await APIClient.shared.get(
                "/api/tutorial",
                params: ["character_id": characterId]
            )
            serverTutorialStep = response.tutorialStep
            tutorialSkipped = response.tutorialSkipped
            unlockedBuildings = response.unlockedBuildings
            tutorialQuests = response.quests
            questsHeroId = characterId
            defaults.set(try? JSONEncoder().encode(response.quests), forKey: Self.questsKey(characterId))
            availableQuests = response.availableQuests
            referralCode = response.referralCode
        } catch {
            // Silently fail — tutorial is non-critical
            #if DEBUG
            print("Tutorial state fetch failed:", error)
            #endif
        }
    }

    /// Inventory id of the starter weapon granted by the last `initializeTutorial`.
    private(set) var grantedStarterWeaponId: String?

    /// Initialize tutorial (claim welcome gift). Called after character creation.
    func initializeTutorial(characterId: String, referralCode: String? = nil) async -> Bool {
        do {
            let response: TutorialInitResponse = try await APIClient.shared.post(
                "/api/tutorial",
                body: TutorialInitRequest(characterId: characterId, referralCode: referralCode)
            )
            serverTutorialStep = response.tutorialStep
            grantedStarterWeaponId = response.weapon?.id
            return true
        } catch {
            #if DEBUG
            print("Tutorial init failed:", error)
            #endif
            return false
        }
    }

    /// Skip tutorial entirely
    func skipTutorial(characterId: String, referralCode: String? = nil) async -> Bool {
        do {
            let response: TutorialSkipResponse = try await APIClient.shared.post(
                "/api/tutorial/skip",
                body: TutorialInitRequest(characterId: characterId, referralCode: referralCode)
            )
            serverTutorialStep = response.tutorialStep
            tutorialSkipped = response.tutorialSkipped
            AnalyticsService.shared.track(.tutorialComplete, ["skipped": true])
            return true
        } catch {
            #if DEBUG
            print("Tutorial skip failed:", error)
            #endif
            return false
        }
    }

    /// Claim quest reward
    func claimQuestReward(characterId: String, questId: String) async -> TutorialQuestClaimResponse? {
        do {
            let response: TutorialQuestClaimResponse = try await APIClient.shared.post(
                "/api/tutorial/quest",
                body: TutorialQuestRequest(
                    characterId: characterId,
                    questId: questId,
                    action: .claim,
                    amount: nil
                )
            )
            // Mark it claimed locally so the NPC banner moves on now; the
            // full state refresh runs in the background. Awaiting that GET
            // here put a second round trip in front of the reward popup
            // (latency pass 2026-10-15).
            if let idx = tutorialQuests.firstIndex(where: { $0.questId == questId }) {
                let quest = tutorialQuests[idx]
                tutorialQuests[idx] = TutorialQuestState(
                    id: quest.id,
                    questId: quest.questId,
                    target: quest.target,
                    progress: quest.progress,
                    isCompleted: quest.isCompleted,
                    rewardClaimed: true,
                    title: quest.title,
                    npcMessage: quest.npcMessage
                )
            }
            Task { await self.fetchTutorialState(characterId: characterId) }
            return response
        } catch {
            #if DEBUG
            print("Quest claim failed:", error)
            #endif
            return nil
        }
    }

    // MARK: - Persistence

    private func persist() {
        defaults.set(Array(completedSteps), forKey: AppConstants.udTutorialCompleted)
    }
}

// MARK: - Claim reward sheet

extension TutorialManager {
    /// Reward sheet for a claimed tutorial quest (gold + consumable loot).
    /// Shared by the Hub banner and the in-place claim after Buy & Equip.
    static func rewardConfig(from result: TutorialQuestClaimResponse, title: String) -> ClaimRewardConfig? {
        let goldReward = max(0, result.goldDelta ?? 0)
        var lootItems: [ClaimLootItem] = []

        if
            let rewards = result.rewards,
            let consumableType = rewards.consumableType,
            let quantity = rewards.consumableAmount,
            quantity > 0
        {
            let metadata = ConsumableCatalog.metadata(
                consumableType: consumableType,
                catalogId: consumableType,
                imageKey: consumableType
            )
            let rarity = metadata?.rarity ?? .uncommon
            lootItems = [
                ClaimLootItem(
                    id: consumableType,
                    name: metadata?.displayName ?? ConsumableCatalog.displayName(forKnownOrRaw: consumableType),
                    quantity: quantity,
                    imageKey: metadata?.imageKey,
                    fallbackIcon: metadata?.systemIcon ?? "cross.vial",
                    rarity: rarity,
                    rarityColor: DarkFantasyTheme.rarityColor(for: rarity)
                )
            ]
        }

        guard goldReward > 0 || !lootItems.isEmpty else { return nil }

        return ClaimRewardConfig(
            title: tr("Claimed!", "Забрано!"),
            subtitle: title,
            goldReward: goldReward,
            gemsReward: 0,
            xpReward: 0,
            lootItems: lootItems
        )
    }
}
