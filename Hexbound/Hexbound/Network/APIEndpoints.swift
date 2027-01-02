import Foundation

enum APIEndpoints {
    // MARK: - Auth
    static let authLogin = "/api/auth/login"
    static let authRegister = "/api/auth/register"
    static let authGuestLogin = "/api/auth/guest-login"
    static let authForgotPassword = "/api/auth/forgot-password"
    static let authApple = "/api/auth/apple"
    static let authGoogle = "/api/auth/google"
    static let authUpgradeGuest = "/api/auth/upgrade-guest"
    static let authUpgradeGuestOAuth = "/api/auth/upgrade-guest-oauth"

    // MARK: - Characters
    static let characters = "/api/characters"
    static let checkName = "/api/characters/check-name"
    static let creationOptions = "/api/characters/creation-options"
    static func character(_ id: String) -> String { "/api/characters/\(id)" }
    static func characterProfile(_ id: String) -> String { "/api/characters/\(id)/profile" }
    static func allocateStats(_ id: String) -> String { "/api/characters/\(id)/allocate-stats" }
    static func respecStats(_ id: String) -> String { "/api/characters/\(id)/respec-stats" }
    static func buyStatPoints(_ id: String) -> String { "/api/characters/\(id)/buy-stat-points" }
    static func statPurchaseStatus(_ id: String) -> String { "/api/characters/\(id)/buy-stat-points" }
    static func setStance(_ id: String) -> String { "/api/characters/\(id)/stance" }
    static func changeAppearance(_ id: String) -> String { "/api/characters/\(id)/appearance" }
    /// GET the portrait frame catalog + ownership; PATCH { frame } to wear / buy one.
    static func characterFrame(_ id: String) -> String { "/api/characters/\(id)/frame" }
    /// GET the hero hall catalog + ownership; PATCH { hall } to wear / buy one.
    static func characterHall(_ id: String) -> String { "/api/characters/\(id)/hall" }
    static func characterNest(_ id: String) -> String { "/api/characters/\(id)/nest" }

    // MARK: - Combat
    static let combatStatus = "/api/combat/status"
    static let staminaRefill = "/api/stamina/refill"
    static let prestige = "/api/prestige"

    // MARK: - PvP
    static let pvpFight = "/api/pvp/fight"
    static let pvpPrepare = "/api/pvp/prepare"
    static let pvpResolve = "/api/pvp/resolve"
    static let pvpOpponents = "/api/pvp/opponents"
    static let pvpRevenge = "/api/pvp/revenge"
    static let pvpHistory = "/api/pvp/history"
    // Interactive Combat v1 — feature-flagged on server (INTERACTIVE_COMBAT_V1)
    static let pvpMatchStart = "/api/pvp/match/start"
    static let pvpStrike = "/api/pvp/strike"
    static let pvpMatchComplete = "/api/pvp/match/complete"
    static let pvpMatchForfeit = "/api/pvp/match/forfeit"
    // Dice combat (DICE_RUNES_DESIGN.md)
    static let pvpDiceAct = "/api/pvp/dice/act"
    static let pvpDiceFocusPotion = "/api/pvp/dice/focus-potion"
    static let pvpDiceSkip = "/api/pvp/dice/skip"
    static let pvpDiceResolve = "/api/pvp/dice/resolve"
    // Live duels: both players throw for themselves (docs/06_game_systems/LIVE_DUELS.md)
    static let pvpLivePresence = "/api/pvp/live/presence"
    static let pvpLiveJoin = "/api/pvp/live/join"
    static let pvpLiveDecline = "/api/pvp/live/decline"
    static let pvpLiveSolo = "/api/pvp/live/solo"
    static let pvpLiveReady = "/api/pvp/live/ready"
    static let pvpLiveState = "/api/pvp/live/state"
    static let pvpLiveAct = "/api/pvp/live/act"
    static let pvpLiveLock = "/api/pvp/live/lock"
    static let pvpLiveRound = "/api/pvp/live/round"
    static let pvpLiveLeave = "/api/pvp/live/leave"
    static let pvpLiveResult = "/api/pvp/live/result"
    static let dice = "/api/dice"
    static let diceSocket = "/api/dice/socket"

    // MARK: - Inventory
    static let inventory = "/api/inventory"
    static let inventoryEquip = "/api/inventory/equip"
    static let inventoryUnequip = "/api/inventory/unequip"
    /// The story of a thing (`catalog_id`, `lang`), and every thing by origin.
    static let itemsLore = "/api/items/lore"
    static let itemsCollection = "/api/items/collection"
    static let inventorySell = "/api/inventory/sell"
    static let inventoryUse = "/api/inventory/use"
    static let consumablesUse = "/api/consumables/use"
    static let inventoryExpand = "/api/inventory/expand"
    // The bag as a grid (server flag `bag_grid`)
    static let inventoryBagMove = "/api/inventory/bag/move"
    static let inventoryBagSort = "/api/inventory/bag/sort"
    static let inventoryBagRow = "/api/inventory/bag/row"
    static let inventoryBagSellJunk = "/api/inventory/bag/sell-junk"
    static let inventoryBagLeave = "/api/inventory/bag/leave"

    // MARK: - Stash
    static let stash = "/api/stash"
    static let stashDeposit = "/api/stash/deposit"
    static let stashWithdraw = "/api/stash/withdraw"
    static let stashBuy = "/api/stash/buy"
    /// The tavern's daily gifts: Grotmund's vial, the Thief's find (once per account per UTC day).
    static let tavern = "/api/tavern"
    static let tavernVial = "/api/tavern/vial"
    static let tavernFind = "/api/tavern/find"
    static let tavernGlove = "/api/tavern/glove"
    /// Grotmund's drinks for the next boss or beast (ECONOMY_RULES R22.1).
    static let tavernDrink = "/api/tavern/drink"
    /// The door with a face: GET where the quest stands, POST its next step.
    static let faceDoor = "/api/quests/face-door"
    /// The quest book: where the hero stands in the story.
    static let story = "/api/quests/story"
    /// The Brood sets of the hero's class: pieces, bonuses, who drops them.
    static let sets = "/api/sets"

    // MARK: - Shop
    static let shopItems = "/api/shop/items"
    static let shopBuy = "/api/shop/buy"
    static let shopBuyConsumable = "/api/shop/buy-consumable"
    static let shopBuyGold = "/api/shop/buy-gold"
    static let shopBuyGems = "/api/shop/buy-gems"
    static let shopOffers = "/api/shop/offers"
    static let shopContraband = "/api/shop/contraband"
    static let shopRepair = "/api/shop/repair"
    static let shopUpgrade = "/api/shop/upgrade"
    static let shopUpgradeMove = "/api/shop/upgrade/move"

    // MARK: - Quests
    static let questsDaily = "/api/quests/daily"
    static let questsDailyBonus = "/api/quests/daily/bonus"

    // MARK: - Achievements
    static let achievements = "/api/achievements"
    static let achievementsClaim = "/api/achievements/claim"

    // MARK: - Battle Pass
    static let battlePass = "/api/battle-pass"
    static func battlePassClaim(_ level: Int) -> String { "/api/battle-pass/claim/\(level)" }
    static let battlePassBuyPremium = "/api/battle-pass/buy-premium"

    // MARK: - Dungeons
    static let dungeons = "/api/dungeons"
    static let dungeonsList = "/api/dungeons/list"
    static let worldBeasts = "/api/world/beasts"
    static let worldDeeds = "/api/world/deeds"
    static let worldDeedsStart = "/api/world/deeds/start"
    static let worldDeedsFinish = "/api/world/deeds/finish"
    static let skargathLair = "/api/world/skargath"
    static let skargathHand = "/api/world/skargath/hand"
    static let skargathStart = "/api/world/skargath/start"
    static let skargathAct = "/api/world/skargath/act"
    static let worldFinds = "/api/world/finds"
    static let worldFindsTake = "/api/world/finds/take"
    static let dungeonsStart = "/api/dungeons/start"
    static let dungeonsFight = "/api/dungeons/fight"
    static let dungeonsAbandon = "/api/dungeons/abandon"
    /// GET: what waking a cleared dungeon costs; POST: wake it.
    static let dungeonsWake = "/api/dungeons/wake"
    /// POST: pick up the small thing hidden at a place.
    static let dungeonsFind = "/api/dungeons/find"

    // MARK: - Push Notifications
    static let pushRegister = "/api/push/register"
    static let pushUnregister = "/api/push/unregister"

    // MARK: - Dungeon Rush
    static let dungeonRushStart = "/api/dungeon-rush/start"
    static let dungeonRushFight = "/api/dungeon-rush/fight"
    static let dungeonRushStatus = "/api/dungeon-rush/status"
    static let dungeonRushAbandon = "/api/dungeon-rush/abandon"
    static let dungeonRushResolve = "/api/dungeon-rush/resolve"
    static let dungeonRushShopBuy = "/api/dungeon-rush/shop-buy"

    // MARK: - Dungeon Rush v2 "The Descent"
    static let descentStart = "/api/dungeon-rush/v2/start"
    static let descentState = "/api/dungeon-rush/v2/state"
    static let descentAct = "/api/dungeon-rush/v2/act"

    // MARK: - Shell Game
    static let shellGameStart = "/api/minigames/shell-game/start"
    static let shellGameGuess = "/api/minigames/shell-game/guess"
    static let shellGameStatus = "/api/minigames/shell-game/status"

    // MARK: - Fortune Wheel
    static let fortuneWheelSpin = "/api/minigames/fortune-wheel/spin"
    static let fortuneWheelStatus = "/api/minigames/fortune-wheel/status"

    // MARK: - Fortune's Table (jackpot wheel, 4–6 seats)
    static let fortuneTableStatus = "/api/minigames/fortune-table/status"
    static let fortuneTableJoin = "/api/minigames/fortune-table/join"
    static let fortuneTableTopUp = "/api/minigames/fortune-table/topup"
    static let fortuneTableState = "/api/minigames/fortune-table/state"

    // MARK: - Gold Mine
    static let goldMineStatus = "/api/minigames/gold-mine/status"
    static let goldMineStart = "/api/minigames/gold-mine/start"
    static let goldMineCollect = "/api/minigames/gold-mine/collect"
    static let goldMineCollectAll = "/api/minigames/gold-mine/collect-all"
    static let goldMineRideStart = "/api/minigames/gold-mine/ride/start"
    static let goldMineRideFinish = "/api/minigames/gold-mine/ride/finish"
    static let goldMineBoost = "/api/minigames/gold-mine/boost"
    static let goldMineBuySlot = "/api/minigames/gold-mine/buy-slot"

    // MARK: - Daily Login
    static let dailyLogin = "/api/daily-login"
    static let dailyLoginClaim = "/api/daily-login/claim"
    static let milestones = "/api/milestones"

    // MARK: - Leaderboard
    static let leaderboard = "/api/leaderboard"
    static let leaderboardSearch = "/api/leaderboard/search"

    // MARK: - Analytics
    static let analyticsEvents = "/api/analytics/events"

    // MARK: - Game Init
    static let gameInit = "/api/game/init"

    // MARK: - Appearances
    static let appearances = "/api/appearances"

    // MARK: - Events
    static let eventsActive = "/api/events/active"

    // MARK: - IAP
    static let iapVerify = "/api/iap/verify"
    static let iapProducts = "/api/iap/products"
    static let iapOffers = "/api/iap/offers"

    // MARK: - Passives (Talents)
    static let passivesTree = "/api/passives/tree"
    static let passivesCharacter = "/api/passives/character"
    static let passivesUnlock = "/api/passives/unlock"
    static let passivesRespec = "/api/passives/respec"
    static let passivesActiveSlots = "/api/passives/active-slots"
    static let passivesActiveSlotsBatch = "/api/passives/active-slots/batch"
    static let passivesActiveSlotsUnlockPremium = "/api/passives/active-slots/unlock-premium"

    // MARK: - Social
    static let socialFriends = "/api/social/friends"
    static let socialMessages = "/api/social/messages"
    static let socialStatus = "/api/social/status"
    static let socialChallenges = "/api/social/challenges"
    static let socialDuelLink = "/api/social/duel-link"
    static let socialRelationship = "/api/social/relationship"
    static let socialReport = "/api/social/report"

    // MARK: - Support
    static let support = "/api/support"

    // MARK: - Session
    static let sessionSummary = "/api/session-summary"
}
