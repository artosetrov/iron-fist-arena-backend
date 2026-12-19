import Foundation
import CoreGraphics

/// Central client-side cache for game data.
/// Stores data from /game/init and screen-specific caches with TTLs.
/// Serves screens instantly without network requests.
@MainActor @Observable
final class GameDataCache {

    // MARK: - Skins catalog (loaded once, rarely changes)

    private(set) var skins: [AppearanceSkin] = []
    private var skinsByKey: [String: AppearanceSkin] = [:]

    /// Ten dog skins were redrawn as other beasts under new keys on 2026-12-19
    /// (migration `20261219_avatar_grid_beastfolk`); this build bundles only the new art.
    /// Arena bots (`bot-roster.ts`) and older records still send the old keys, which
    /// store builds from before that date render with the old art.
    static let renamedSkins: [String: String] = [
        "dogfolk_f_boxer": "dogfolk_f_lioness",
        "dogfolk_f_bastion_matriarch": "dogfolk_f_ursa_matriarch",
        "dogfolk_f_poodle_enchantress": "dogfolk_f_owl_seer",
        "dogfolk_f_shepherd_guard": "dogfolk_f_tortoise_warden",
        "dogfolk_m_bulldog": "dogfolk_m_bull_brute",
        "dogfolk_m_jackal": "dogfolk_m_rat_cutpurse",
        "dogfolk_m_shadow_hound": "dogfolk_m_panther_shade",
        "dogfolk_m_beagle_scholar": "dogfolk_m_toad_shaman",
        "dogfolk_m_mastiff": "dogfolk_m_boar_bulwark",
        "dogfolk_m_iron_saint": "dogfolk_m_croc_warlord",
    ]

    func skinImageURL(for skinKey: String?) -> URL? {
        guard let raw = skinKey else { return nil }
        return skinsByKey[Self.renamedSkins[raw] ?? raw]?.resolvedImageURL
    }

    /// Returns the local asset key for a skin, preferring imageKey, falling back to skinKey.
    func skinImageKey(for skinKey: String?) -> String? {
        guard let raw = skinKey else { return nil }
        let key = Self.renamedSkins[raw] ?? raw
        return skinsByKey[key]?.resolvedImageKey ?? key
    }

    func cacheSkins(_ data: [AppearanceSkin]) {
        skins = data
        skinsByKey = Dictionary(data.map { ($0.skinKey, $0) }, uniquingKeysWith: { _, last in last })
    }

    // MARK: - Screen-specific caches with timestamps

    private(set) var opponents: [Opponent] = []
    private var opponentsFetchedAt: Date?

    private(set) var leaderboardEntries: [String: [LeaderboardEntry]] = [:]
    private var leaderboardFetchedAt: Date?

    private(set) var shopItems: [ShopItem] = []
    private var shopFetchedAt: Date?

    private(set) var achievements: [Achievement] = []
    private var achievementsFetchedAt: Date?

    private(set) var battlePassData: BattlePassData?
    private var battlePassFetchedAt: Date?

    private(set) var dungeonProgress: [String: Int] = [:]
    private var dungeonProgressFetchedAt: Date?

    private(set) var dungeonList: [DungeonInfo] = []
    private var dungeonListFetchedAt: Date?

    private(set) var goldMineSlots: [GoldMineSlotResponse] = []
    var goldMineMaxSlots: Int = 3
    private var goldMineFetchedAt: Date?
    /// Last /status economy + expedition, so a warm mine screen prints real
    /// prices and the chest track on its first frame.
    private(set) var goldMineEconomy: GoldMineEconomy?
    private(set) var goldMineExpedition: ActiveShaft?

    private(set) var revengeList: [RevengeEntry] = []
    private var revengeFetchedAt: Date?

    private(set) var matchHistory: [MatchHistory] = []
    private var historyFetchedAt: Date?

    private(set) var dailyQuests: [Quest] = []
    private(set) var dailyBonusClaimed: Bool = false
    private var dailyQuestsFetchedAt: Date?

    private(set) var socialStatus: SocialStatus?
    private var socialStatusFetchedAt: Date?

    private(set) var incomingChallenges: [IncomingChallenge] = []
    private var incomingChallengesFetchedAt: Date?

    private(set) var contrabandResponse: ContrabandResponse?
    private var contrabandFetchedAt: Date?

    // MARK: - Feature Flags (resolved server-side, keyed by flag key)

    private(set) var featureFlags: [String: Bool] = [:]

    /// Opt-in flags (rollouts): absent → off.
    func isFeatureEnabled(_ key: String) -> Bool {
        featureFlags[key] ?? false
    }

    /// Kill switches (`pvp_enabled`, `iap_enabled`, …): absent → on. The
    /// server enforces the same flags; this only hides the entry point so the
    /// player gets a message instead of a 503.
    func isKillSwitchOn(_ key: String) -> Bool {
        featureFlags[key] ?? true
    }

    func cacheFeatureFlags(_ flags: [String: Bool]) {
        featureFlags = flags
    }

    // MARK: - Game config from server

    var gameConfig: GameConfig?
    var serverTimeDelta: TimeInterval = 0 // localTime - serverTime

    /// Whether fights go to the dice duel (`/pvp/match/start`). The server
    /// decides through `config.interactiveCombatEnabled`; with no config yet
    /// (no `/game/init` this session, or it failed) the answer is yes. A
    /// server with the flag off answers `/pvp/match/start` with 404, and the
    /// battle screen then falls back to the classic fight on its own.
    ///
    /// QA 2026-12-17: reading a missing config as "off" sent every fight of a
    /// guest who came in through PLAY to the classic screen — that path never
    /// called `/game/init`.
    var interactiveCombatEnabled: Bool {
        gameConfig?.interactiveCombatEnabled ?? true
    }

    // MARK: - Hub Layout (admin-defined building positions + sizes)

    struct BuildingOverride {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat? // nil = use default
    }

    private static let hubLayoutKey = "hub_layout_cache"

    private(set) var hubLayout: [String: BuildingOverride] = GameDataCache.loadFromDisk() {
        didSet { persistHubLayout() }
    }

    private static func loadFromDisk() -> [String: BuildingOverride] {
        guard let dict = UserDefaults.standard.dictionary(forKey: hubLayoutKey) as? [String: [String: Double]] else {
            return [:]
        }
        var result: [String: BuildingOverride] = [:]
        for (id, coords) in dict {
            if let x = coords["x"], let y = coords["y"] {
                result[id] = BuildingOverride(x: CGFloat(x), y: CGFloat(y), size: coords["size"].map { CGFloat($0) })
            }
        }
        return result
    }

    func cacheHubLayout(_ layout: [String: BuildingOverride]) {
        hubLayout = layout
    }

    func loadHubLayoutFromDisk() {
        guard hubLayout.isEmpty,
              let dict = UserDefaults.standard.dictionary(forKey: Self.hubLayoutKey) as? [String: [String: Double]]
        else { return }
        var result: [String: BuildingOverride] = [:]
        for (id, coords) in dict {
            if let x = coords["x"], let y = coords["y"] {
                result[id] = BuildingOverride(x: CGFloat(x), y: CGFloat(y), size: coords["size"].map { CGFloat($0) })
            }
        }
        hubLayout = result
    }

    private func persistHubLayout() {
        guard !hubLayout.isEmpty else { return }
        var dict: [String: [String: Double]] = [:]
        for (id, o) in hubLayout {
            var entry: [String: Double] = ["x": Double(o.x), "y": Double(o.y)]
            if let s = o.size { entry["size"] = Double(s) }
            dict[id] = entry
        }
        UserDefaults.standard.set(dict, forKey: Self.hubLayoutKey)
    }

    // MARK: - Dungeon Map Layout (admin-defined dungeon node positions + sizes)

    private static let dungeonMapLayoutKey = "dungeon_map_layout_cache"

    private(set) var dungeonMapLayout: [String: BuildingOverride] = GameDataCache.loadDungeonMapFromDisk() {
        didSet { persistDungeonMapLayout() }
    }

    private static func loadDungeonMapFromDisk() -> [String: BuildingOverride] {
        guard let dict = UserDefaults.standard.dictionary(forKey: dungeonMapLayoutKey) as? [String: [String: Double]] else {
            return [:]
        }
        var result: [String: BuildingOverride] = [:]
        for (id, coords) in dict {
            if let x = coords["x"], let y = coords["y"] {
                result[id] = BuildingOverride(x: CGFloat(x), y: CGFloat(y), size: coords["size"].map { CGFloat($0) })
            }
        }
        return result
    }

    func cacheDungeonMapLayout(_ layout: [String: BuildingOverride]) {
        dungeonMapLayout = layout
    }

    func loadDungeonMapLayoutFromDisk() {
        guard dungeonMapLayout.isEmpty,
              let dict = UserDefaults.standard.dictionary(forKey: Self.dungeonMapLayoutKey) as? [String: [String: Double]]
        else { return }
        var result: [String: BuildingOverride] = [:]
        for (id, coords) in dict {
            if let x = coords["x"], let y = coords["y"] {
                result[id] = BuildingOverride(x: CGFloat(x), y: CGFloat(y), size: coords["size"].map { CGFloat($0) })
            }
        }
        dungeonMapLayout = result
    }

    private func persistDungeonMapLayout() {
        guard !dungeonMapLayout.isEmpty else { return }
        var dict: [String: [String: Double]] = [:]
        for (id, o) in dungeonMapLayout {
            var entry: [String: Double] = ["x": Double(o.x), "y": Double(o.y)]
            if let s = o.size { entry["size"] = Double(s) }
            dict[id] = entry
        }
        UserDefaults.standard.set(dict, forKey: Self.dungeonMapLayoutKey)
    }

    // MARK: - Sky Layout (admin-defined sky object positions + sizes)

    private static let skyLayoutKey = "sky_layout_cache"

    private(set) var skyLayout: [String: BuildingOverride] = GameDataCache.loadSkyFromDisk() {
        didSet { persistSkyLayout() }
    }

    private static func loadSkyFromDisk() -> [String: BuildingOverride] {
        guard let dict = UserDefaults.standard.dictionary(forKey: skyLayoutKey) as? [String: [String: Double]] else {
            return [:]
        }
        var result: [String: BuildingOverride] = [:]
        for (id, coords) in dict {
            if let x = coords["x"], let y = coords["y"] {
                result[id] = BuildingOverride(x: CGFloat(x), y: CGFloat(y), size: coords["size"].map { CGFloat($0) })
            }
        }
        return result
    }

    func cacheSkyLayout(_ layout: [String: BuildingOverride]) {
        skyLayout = layout
    }

    private func persistSkyLayout() {
        guard !skyLayout.isEmpty else { return }
        var dict: [String: [String: Double]] = [:]
        for (id, o) in skyLayout {
            var entry: [String: Double] = ["x": Double(o.x), "y": Double(o.y)]
            if let s = o.size { entry["size"] = Double(s) }
            dict[id] = entry
        }
        UserDefaults.standard.set(dict, forKey: Self.skyLayoutKey)
    }

    // MARK: - TTLs

    private let opponentsTTL: TimeInterval = 30
    private let leaderboardTTL: TimeInterval = 60
    private let shopTTL: TimeInterval = 300
    private let achievementsTTL: TimeInterval = 120
    private let battlePassTTL: TimeInterval = 120
    private let dungeonTTL: TimeInterval = 60
    private let goldMineTTL: TimeInterval = 15
    private let dailyQuestsTTL: TimeInterval = 60
    private let revengeTTL: TimeInterval = 30
    private let historyTTL: TimeInterval = 60

    // MARK: - Stale-while-revalidate reads
    //
    // Latency pass (2026-10-15): the `cachedX()` getters return nil once the
    // TTL passes, which is right for "should I refetch?" (Hub prefetch) but
    // wrong for "what do I show?" — screens fell back to a skeleton while
    // perfectly good data sat in memory (opponents after 30 s, gold mine
    // after 15 s, shop after 5 min). Screens that ALWAYS revalidate in the
    // background read these `staleX()` getters instead: whatever was last
    // fetched, at any age, or nil if nothing ever was.

    // `invalidateX()` only resets the freshness clock (forcing the next
    // revalidate), so these read the data itself. Character switch and
    // logout clear the data (`invalidateCharacterScoped` / `invalidateAll`).

    func staleOpponents() -> [Opponent]? { opponents.isEmpty ? nil : opponents }
    func staleLeaderboard() -> [String: [LeaderboardEntry]]? { leaderboardEntries.isEmpty ? nil : leaderboardEntries }
    func staleShop() -> [ShopItem]? { shopItems.isEmpty ? nil : shopItems }
    func staleAchievements() -> [Achievement]? { achievements.isEmpty ? nil : achievements }
    func staleBattlePass() -> BattlePassData? { battlePassData }
    // These two are legitimately empty for many players, so "empty" can't
    // mean "never fetched" — tracked explicitly.
    func staleRevenge() -> [RevengeEntry]? { revengeEverFetched ? revengeList : nil }
    func staleHistory() -> [MatchHistory]? { historyEverFetched ? matchHistory : nil }
    private var revengeEverFetched = false
    private var historyEverFetched = false
    func staleGoldMine() -> (slots: [GoldMineSlotResponse], maxSlots: Int)? {
        goldMineSlots.isEmpty ? nil : (goldMineSlots, goldMineMaxSlots)
    }
    func staleDailyQuests() -> (quests: [Quest], bonusClaimed: Bool)? {
        dailyQuests.isEmpty ? nil : (dailyQuests, dailyBonusClaimed)
    }

    /// Patch the cached daily quests in place (e.g. an optimistic claim)
    /// without resetting their freshness clock.
    func patchDailyQuests(_ quests: [Quest]) {
        dailyQuests = quests
    }

    // MARK: - Init data loaded flag

    var isInitLoaded = false

    // MARK: - Opponents Cache

    func cachedOpponents() -> [Opponent]? {
        guard let fetchedAt = opponentsFetchedAt,
              Date().timeIntervalSince(fetchedAt) < opponentsTTL,
              !opponents.isEmpty else { return nil }
        return opponents
    }

    func cacheOpponents(_ data: [Opponent]) {
        opponents = data
        opponentsFetchedAt = Date()
    }

    func invalidateOpponents() {
        opponentsFetchedAt = nil
    }

    // MARK: - Leaderboard Cache

    func cachedLeaderboard() -> [String: [LeaderboardEntry]]? {
        guard let fetchedAt = leaderboardFetchedAt,
              Date().timeIntervalSince(fetchedAt) < leaderboardTTL,
              !leaderboardEntries.isEmpty else { return nil }
        return leaderboardEntries
    }

    func cacheLeaderboard(_ data: [String: [LeaderboardEntry]]) {
        leaderboardEntries = data
        leaderboardFetchedAt = Date()
    }

    // MARK: - Shop Cache

    func cachedShop() -> [ShopItem]? {
        guard let fetchedAt = shopFetchedAt,
              Date().timeIntervalSince(fetchedAt) < shopTTL,
              !shopItems.isEmpty else { return nil }
        return shopItems
    }

    func cacheShop(_ data: [ShopItem]) {
        shopItems = data
        shopFetchedAt = Date()
    }

    func invalidateShop() {
        shopFetchedAt = nil
    }

    // MARK: - Achievements Cache

    func cachedAchievements() -> [Achievement]? {
        guard let fetchedAt = achievementsFetchedAt,
              Date().timeIntervalSince(fetchedAt) < achievementsTTL,
              !achievements.isEmpty else { return nil }
        return achievements
    }

    func cacheAchievements(_ data: [Achievement]) {
        achievements = data
        achievementsFetchedAt = Date()
    }

    func invalidateAchievements() {
        achievementsFetchedAt = nil
    }

    // MARK: - Battle Pass Cache

    func cachedBattlePass() -> BattlePassData? {
        guard let fetchedAt = battlePassFetchedAt,
              Date().timeIntervalSince(fetchedAt) < battlePassTTL,
              battlePassData != nil else { return nil }
        return battlePassData
    }

    func cacheBattlePass(_ data: BattlePassData) {
        battlePassData = data
        battlePassFetchedAt = Date()
    }

    func invalidateBattlePass() {
        battlePassFetchedAt = nil
    }

    // MARK: - Dungeon Progress Cache

    func cachedDungeonProgress() -> [String: Int]? {
        guard let fetchedAt = dungeonProgressFetchedAt,
              Date().timeIntervalSince(fetchedAt) < dungeonTTL else { return nil }
        return dungeonProgress
    }

    func cacheDungeonProgress(_ data: [String: Int]) {
        dungeonProgress = data
        dungeonProgressFetchedAt = Date()
    }

    func invalidateDungeonProgress() {
        dungeonProgressFetchedAt = nil
    }

    /// Patch one dungeon's defeated count (a win just landed) without marking
    /// the whole map fresh, so the next scheduled refetch still runs.
    func updateDungeonProgress(_ dungeonId: String, defeated: Int) {
        dungeonProgress[dungeonId] = defeated
    }

    // MARK: - Dungeon List Cache

    private let dungeonListTTL: TimeInterval = 300 // 5 minutes

    func cachedDungeonList() -> [DungeonInfo]? {
        guard let fetchedAt = dungeonListFetchedAt,
              Date().timeIntervalSince(fetchedAt) < dungeonListTTL,
              !dungeonList.isEmpty else { return nil }
        return dungeonList
    }

    func cacheDungeonList(_ data: [DungeonInfo]) {
        dungeonList = data
        dungeonListFetchedAt = Date()
    }

    func invalidateDungeonList() {
        dungeonListFetchedAt = nil
    }

    // MARK: - Gold Mine Cache

    func cachedGoldMine() -> (slots: [GoldMineSlotResponse], maxSlots: Int)? {
        guard let fetchedAt = goldMineFetchedAt,
              Date().timeIntervalSince(fetchedAt) < goldMineTTL else { return nil }
        return (goldMineSlots, goldMineMaxSlots)
    }

    func cacheGoldMine(slots: [GoldMineSlotResponse], maxSlots: Int) {
        goldMineSlots = slots
        goldMineMaxSlots = maxSlots
        goldMineFetchedAt = Date()
    }

    func cacheGoldMine(status: GoldMineStatusResponse) {
        cacheGoldMine(slots: status.slots, maxSlots: status.maxSlots)
        if let economy = status.economy { goldMineEconomy = economy }
        if let shaft = status.activeShaft { goldMineExpedition = shaft }
    }

    func cacheGoldMineExpedition(_ shaft: ActiveShaft?) {
        if let shaft { goldMineExpedition = shaft }
    }

    func invalidateGoldMine() {
        goldMineFetchedAt = nil
    }

    // MARK: - Daily Quests Cache

    func cachedDailyQuests() -> (quests: [Quest], bonusClaimed: Bool)? {
        guard let fetchedAt = dailyQuestsFetchedAt,
              Date().timeIntervalSince(fetchedAt) < dailyQuestsTTL,
              !dailyQuests.isEmpty else { return nil }
        return (dailyQuests, dailyBonusClaimed)
    }

    func cacheDailyQuests(_ quests: [Quest], bonusClaimed: Bool) {
        dailyQuests = quests
        dailyBonusClaimed = bonusClaimed
        dailyQuestsFetchedAt = Date()
    }

    func invalidateDailyQuests() {
        dailyQuestsFetchedAt = nil
    }

    // MARK: - Revenge Cache

    func cachedRevenge() -> [RevengeEntry]? {
        guard let fetchedAt = revengeFetchedAt,
              Date().timeIntervalSince(fetchedAt) < revengeTTL else { return nil }
        return revengeList
    }

    func cacheRevenge(_ data: [RevengeEntry]) {
        revengeList = data
        revengeFetchedAt = Date()
        revengeEverFetched = true
    }

    func invalidateRevenge() {
        revengeFetchedAt = nil
    }

    // MARK: - Match History Cache

    func cachedHistory() -> [MatchHistory]? {
        guard let fetchedAt = historyFetchedAt,
              Date().timeIntervalSince(fetchedAt) < historyTTL else { return nil }
        return matchHistory
    }

    func cacheHistory(_ data: [MatchHistory]) {
        matchHistory = data
        historyFetchedAt = Date()
        historyEverFetched = true
    }

    // Social Status TTL: 2 minutes (badge counts refresh frequently)
    private let socialStatusTTL: TimeInterval = 120

    func cachedSocialStatus() -> SocialStatus? {
        guard let fetchedAt = socialStatusFetchedAt,
              Date().timeIntervalSince(fetchedAt) < socialStatusTTL else { return nil }
        return socialStatus
    }

    func cacheSocialStatus(_ data: SocialStatus) {
        socialStatus = data
        socialStatusFetchedAt = Date()
    }

    // MARK: - Opponent Profile Cache (60s TTL, keyed by characterId)
    //
    // Phase 2 (2026-04-13): rapid profile sheet open/close was refetching
    // /api/pvp/profile every time — a 400-600ms wait per open. Cache the
    // decoded OpponentProfile for 60s so tapping the same leaderboard row
    // twice feels instant. Serve cached value + kick off a silent refresh
    // (stale-while-revalidate) for freshness on rating/equipment changes.

    private(set) var opponentProfiles: [String: OpponentProfile] = [:]
    private var opponentProfilesFetchedAt: [String: Date] = [:]
    private let opponentProfileTTL: TimeInterval = 60

    func cachedOpponentProfile(characterId: String) -> OpponentProfile? {
        guard let fetchedAt = opponentProfilesFetchedAt[characterId],
              Date().timeIntervalSince(fetchedAt) < opponentProfileTTL,
              let profile = opponentProfiles[characterId] else { return nil }
        return profile
    }

    func cacheOpponentProfile(characterId: String, profile: OpponentProfile) {
        opponentProfiles[characterId] = profile
        opponentProfilesFetchedAt[characterId] = Date()
    }

    func invalidateOpponentProfile(characterId: String) {
        opponentProfilesFetchedAt.removeValue(forKey: characterId)
    }

    // MARK: - Incoming Challenges Cache (60s TTL)

    private let incomingChallengesTTL: TimeInterval = 60

    func cachedIncomingChallenges() -> [IncomingChallenge]? {
        guard let fetchedAt = incomingChallengesFetchedAt,
              Date().timeIntervalSince(fetchedAt) < incomingChallengesTTL else { return nil }
        return incomingChallenges
    }

    func cacheIncomingChallenges(_ data: [IncomingChallenge]) {
        incomingChallenges = data
        incomingChallengesFetchedAt = Date()
    }

    func invalidateIncomingChallenges() {
        incomingChallengesFetchedAt = nil
    }

    // MARK: - Contraband Cache
    //
    // Cooldown state is monotonic: until the player claims, `nextAvailableAt`
    // does not change. So we cache the last response and serve it instantly
    // on shop entry; revalidation runs in the background (stale-while-
    // revalidate). On claim we invalidate so the next entry refetches.

    func cachedContraband() -> ContrabandResponse? {
        return contrabandResponse
    }

    func cacheContraband(_ data: ContrabandResponse) {
        contrabandResponse = data
        contrabandFetchedAt = Date()
    }

    func invalidateContraband() {
        contrabandResponse = nil
        contrabandFetchedAt = nil
    }

    // MARK: - Reset

    /// Drop everything that belongs to one hero. Called when the player goes
    /// back to character select, so the next hero never sees the previous
    /// one's gold mine, quests or opponents — not even for a frame.
    /// Account-level data (skins, config, flags, leaderboard, dungeon list)
    /// stays.
    func invalidateCharacterScoped() {
        opponents = []
        opponentsFetchedAt = nil
        shopItems = []
        shopFetchedAt = nil
        achievements = []
        achievementsFetchedAt = nil
        battlePassData = nil
        battlePassFetchedAt = nil
        dungeonProgress = [:]
        dungeonProgressFetchedAt = nil
        goldMineSlots = []
        goldMineFetchedAt = nil
        goldMineEconomy = nil
        goldMineExpedition = nil
        dailyQuests = []
        dailyBonusClaimed = false
        dailyQuestsFetchedAt = nil
        revengeList = []
        revengeFetchedAt = nil
        revengeEverFetched = false
        matchHistory = []
        historyFetchedAt = nil
        historyEverFetched = false
        socialStatus = nil
        socialStatusFetchedAt = nil
        incomingChallenges = []
        incomingChallengesFetchedAt = nil
        contrabandResponse = nil
        contrabandFetchedAt = nil
    }

    func invalidateAll() {
        skins = []
        skinsByKey = [:]
        opponents = []
        opponentsFetchedAt = nil
        leaderboardEntries = [:]
        leaderboardFetchedAt = nil
        shopItems = []
        shopFetchedAt = nil
        achievements = []
        achievementsFetchedAt = nil
        battlePassData = nil
        battlePassFetchedAt = nil
        dungeonProgress = [:]
        dungeonProgressFetchedAt = nil
        dungeonList = []
        dungeonListFetchedAt = nil
        goldMineSlots = []
        goldMineFetchedAt = nil
        goldMineEconomy = nil
        goldMineExpedition = nil
        dailyQuests = []
        dailyBonusClaimed = false
        dailyQuestsFetchedAt = nil
        revengeList = []
        revengeFetchedAt = nil
        revengeEverFetched = false
        matchHistory = []
        historyFetchedAt = nil
        historyEverFetched = false
        socialStatus = nil
        socialStatusFetchedAt = nil
        incomingChallenges = []
        incomingChallengesFetchedAt = nil
        contrabandResponse = nil
        contrabandFetchedAt = nil
        opponentProfiles = [:]
        opponentProfilesFetchedAt = [:]
        featureFlags = [:]
        gameConfig = nil
        Item.fallbackUpgradeStatBonusPerLevel = 1
        // Server-authored ladder goes back to the bundled one on sign-out, so a
        // ladder fetched for one account cannot classify the next account's
        // ratings before its own /game/init lands.
        PvPLadder.current = .fallback
        isInitLoaded = false
    }
}

// MARK: - Game Config Model

struct GameConfig {
    let staminaMax: Int
    let staminaRegenMinutes: Int
    let pvpStaminaCost: Int
    let freePvpPerDay: Int
    let upgradeChances: [Int]
    let upgradeStatBonusPerLevel: Int
    let maxLevel: Int
    let statPointsPerLevel: Int
    let pvpWinGold: Int
    let pvpLossGold: Int
    let pvpWinXp: Int
    let pvpLossXp: Int
    let critMultiplier: Double
    let maxCritChance: Int
    let maxDodgeChance: Int

    /// Daily login reward table, 7 entries (Day 1 → Day 7).
    ///
    /// W1.D3 SSoT (2026-04-10): populated from `/api/game/init` →
    /// `config.dailyLoginRewards`. When the init payload is missing or
    /// malformed, `GameConfig.fallbackDailyRewards` is used instead so the
    /// UI always has exactly 7 entries.
    let dailyLoginRewards: [DailyLoginRewardDef]

    // Gem costs (from live-config, configurable server-side)
    let goldMineSlotCostGems: Int
    let goldMineBoostGems: Int
    let staminaRefillGems: Int
    let extraPvpCombatGems: Int

    // Interactive Combat v1 — when true, Fight button routes to /pvp/match/start
    // lifecycle; when false, classic /pvp/prepare → /pvp/resolve flow is used.
    // Sourced from `INTERACTIVE_COMBAT_V1` env flag on server.
    let interactiveCombatEnabled: Bool

    /// Bundled fallback mirror of `backend/src/lib/game/balance.ts`
    /// `DAILY_LOGIN_REWARDS`. Used only when:
    /// - App cold-starts offline (no successful `/api/game/init` yet), OR
    /// - The init payload omits `dailyLoginRewards`, OR
    /// - Decoding fails (count ≠ 7, malformed JSON, etc.).
    ///
    /// Keep in sync with the backend table. CRIT-02 (2026-04-10) taught us
    /// that any drift here ships visible lies to the player.
    static let fallbackDailyRewards: [DailyLoginRewardDef] = [
        DailyLoginRewardDef(type: "gold",       amount: 150, itemId: nil,                    displayName: "150 Gold",     displayIcon: "icon-gold"),
        DailyLoginRewardDef(type: "consumable", amount: 1,   itemId: "stamina_potion_small", displayName: "1 Stamina Potion",  displayIcon: "icon-stamina-small"),
        DailyLoginRewardDef(type: "gold",       amount: 300, itemId: nil,                    displayName: "300 Gold",     displayIcon: "icon-gold"),
        DailyLoginRewardDef(type: "consumable", amount: 2,   itemId: "stamina_potion_small", displayName: "2 Stamina Potions", displayIcon: "icon-stamina-small"),
        DailyLoginRewardDef(type: "gold",       amount: 500, itemId: nil,                    displayName: "500 Gold",     displayIcon: "icon-gold"),
        DailyLoginRewardDef(type: "consumable", amount: 1,   itemId: "stamina_potion_large", displayName: "1 Large Stamina Potion",  displayIcon: "icon-stamina-large"),
        DailyLoginRewardDef(type: "gems",       amount: 25,  itemId: nil,                    displayName: "25 Gems",      displayIcon: "icon-gems"),
    ]
}
