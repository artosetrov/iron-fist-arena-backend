import SwiftUI

// MARK: - NPC Hint Manager

/// Manages one-time NPC guide hints shown on first visit to each screen.
/// Persists seen hints in UserDefaults — each hint shows only once per character.
@MainActor @Observable
final class NPCHintManager {
    static let shared = NPCHintManager()

    /// Currently visible hint (nil = no hint showing)
    var activeHint: NPCHint?

    private let defaults = UserDefaults.standard
    private let prefix = "npc_hint_seen_"
    /// Separate namespace for "compact bar also dismissed forever" flag.
    /// When the player dismisses the compact ContextualHintBar on a repeat
    /// visit (or hits "Don't show again" on the first-visit widget), this
    /// flag is written so neither form of the hint ever reappears.
    private let compactPrefix = "npc_hint_compact_seen_"

    private init() {}

    // MARK: - Show / Dismiss

    /// Attempts to show a hint. Returns true if shown, false if already seen.
    @discardableResult
    func tryShow(_ hint: NPCHint, for characterId: String) -> Bool {
        // One guide at a time: the Arena Master's card opened under the guided
        // tutorial's veil and covered the FIGHT it pointed at (QA 2026-12-22).
        guard !GuideManager.shared.isRunning else { return false }
        let key = "\(prefix)\(characterId)_\(hint.id)"
        guard !defaults.bool(forKey: key) else { return false }
        withAnimation(.easeInOut(duration: 0.3)) {
            activeHint = hint
        }
        return true
    }

    /// Dismiss current hint and mark as seen. Also locks the compact bar
    /// so "Don't show again" on the first-visit widget is a true "forever".
    func dismiss(for characterId: String) {
        guard let hint = activeHint else { return }
        let key = "\(prefix)\(characterId)_\(hint.id)"
        defaults.set(true, forKey: key)
        // Bug #17: also mark compact-bar dismissed so it never auto-appears.
        let compactKey = "\(compactPrefix)\(characterId)_\(hint.id)"
        defaults.set(true, forKey: compactKey)
        withAnimation(.easeInOut(duration: 0.25)) {
            activeHint = nil
        }
    }

    /// Takes a card down without marking it seen: the screen stopped wanting it.
    func withdraw(_ hintId: String) {
        guard activeHint?.id == hintId else { return }
        activeHint = nil
    }

    /// The guided tutorial already said it: the hero never sees these cards.
    func markSeen(_ hints: [NPCHint], for characterId: String) {
        for hint in hints {
            defaults.set(true, forKey: "\(prefix)\(characterId)_\(hint.id)")
        }
    }

    /// Dismiss and skip ALL remaining hints for this character
    func skipAll(for characterId: String) {
        // Mark all defined hints as seen (both main + compact)
        for hint in NPCHint.allHints {
            let key = "\(prefix)\(characterId)_\(hint.id)"
            defaults.set(true, forKey: key)
            let compactKey = "\(compactPrefix)\(characterId)_\(hint.id)"
            defaults.set(true, forKey: compactKey)
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            activeHint = nil
        }
    }

    /// Check if a specific hint has been seen
    func hasSeen(_ hintId: String, for characterId: String) -> Bool {
        let key = "\(prefix)\(characterId)_\(hintId)"
        return defaults.bool(forKey: key)
    }

    /// Bug #17: Has the compact ContextualHintBar been permanently dismissed
    /// for this hint? Returns true once the player taps X on the compact bar
    /// OR hits "Don't show again" on the first-visit widget.
    func hasCompactBeenDismissed(_ hintId: String, for characterId: String) -> Bool {
        let key = "\(compactPrefix)\(characterId)_\(hintId)"
        return defaults.bool(forKey: key)
    }

    /// Bug #17: Mark the compact bar as dismissed forever for this hint.
    /// Called from `ContextualHintOverlay` when the player dismisses the
    /// compact repeat-visit bar.
    func dismissCompact(_ hintId: String, for characterId: String) {
        let key = "\(compactPrefix)\(characterId)_\(hintId)"
        defaults.set(true, forKey: key)
    }

}

// MARK: - Hint Category

/// Visual category for contextual hint bars — determines icon and accent color
enum HintCategory: String {
    case health    // ❤️ Low HP, potions, heal
    case stamina   // ⚡ No stamina, recharge
    case combat    // ⚔️ Arena, fights, strategy
    case quest     // 📜 Active quests, tasks
    case reward    // 🎁 Unclaimed rewards
    case gear      // 🛡️ Equipment, upgrades, repair
    case navigate  // 🗺️ Go to location
    case onboard   // 🏰 First visit intro
    case economy   // 💰 Gold, spending
    case status    // ℹ️ Informational

    /// SF Symbol icon for compact hint bar
    var sfSymbol: String {
        switch self {
        case .health:   return "heart.fill"
        case .stamina:  return "bolt.fill"
        case .combat:   return GameIcon.battle
        case .quest:    return "scroll.fill"
        case .reward:   return "gift.fill"
        case .gear:     return "shield.lefthalf.filled"
        case .navigate: return "map.fill"
        case .onboard:  return "book.closed.fill"
        case .economy:  return "banknote.fill"
        case .status:   return "info.circle.fill"
        }
    }

    /// Accent color for the category icon background
    var accentColor: SwiftUI.Color {
        switch self {
        case .health:   return DarkFantasyTheme.danger
        case .stamina:  return DarkFantasyTheme.stamina
        case .combat:   return .orange
        case .quest:    return DarkFantasyTheme.info
        case .reward:   return DarkFantasyTheme.gold
        case .gear:     return DarkFantasyTheme.goldDim
        case .navigate: return DarkFantasyTheme.info
        case .onboard:  return DarkFantasyTheme.gold
        case .economy:  return DarkFantasyTheme.gold
        case .status:   return DarkFantasyTheme.textSecondary
        }
    }
}

// MARK: - Hint Definitions

struct NPCHint: Identifiable, Equatable {
    let id: String
    let npcName: String
    let message: String
    var ctaLabel: String? = nil
    var compactText: String? = nil
    /// Sublabel shown under compact text (e.g. "3 potions in inventory")
    var compactSublabel: String? = nil
    /// Visual category for compact hint bar icon & color
    var category: HintCategory = .onboard
    /// Optional asset name that overrides the category SF Symbol icon
    /// in the compact ContextualHintBar. Rendered as a rounded square thumbnail.
    var iconAsset: String? = nil

    /// The NPC who speaks (and voices) this hint — one face per voice.
    var speaker: NPCSpeaker { NPCSpeaker(npcName: npcName) ?? .tavern }
    /// Waist-up portrait for the guide widget.
    var npcImage: String { speaker.portrait }

    static func == (lhs: NPCHint, rhs: NPCHint) -> Bool {
        lhs.id == rhs.id
    }

    // MARK: - All Hints Catalog

    static let hub = NPCHint(
        id: "hub_welcome",
        npcName: "Tavern Keeper",
        message: "This is the last city. Tap a building to go in. Start with the arena: everyone starts there.",
        category: .onboard
    )

    static let arena = NPCHint(
        id: "arena_intro",
        npcName: "Arena Master",
        message: "Choose a rival. The ring on the card is your chance to win: the greener, the better. How many free fights you have left today is written at the top.",
        category: .onboard
    )

    static let hero = NPCHint(
        id: "hero_stats",
        npcName: "Sage",
        message: "You have points to spend. Open STATUS and choose what makes you stronger. It is one of the few things here you do choose.",
        category: .onboard
    )

    static let shop = NPCHint(
        id: "shop_intro",
        npcName: "Merchant",
        message: "Come in. Potions restore health and stamina, gear makes you stronger. Everything belonged to somebody. No complaints so far.",
        category: .onboard
    )

    static let dungeon = NPCHint(
        id: "dungeon_intro",
        npcName: "Dungeon Guide",
        message: "Each trial has its own bosses, and each is worse than the last. They drop things. Mostly not their own.",
        category: .onboard
    )

    static let goldMine = NPCHint(
        id: "gold_mine_intro",
        npcName: "Mine Foreman",
        message: "Start a dig, and in four hours there is gold. Come back and collect it. Quota is quota.",
        category: .onboard
    )

    static let battlePass = NPCHint(
        id: "battlepass_intro",
        npcName: "Herald",
        message: "The king has declared a season! Fight and do daily quests, climb the ladder, take the rewards. The premium side has more of them. I am very happy for you.",
        category: .onboard
    )

    static let achievements = NPCHint(
        id: "achievements_intro",
        npcName: "Chronicler",
        message: "I write down everything you do. When a page is full, you are paid for it. Collect your rewards here.",
        category: .onboard
    )

    static let usePotion = NPCHint(
        id: "use_potion",
        npcName: "Healer",
        message: "You are low on health. Drink a health potion from your bag before the next fight.",
        category: .health
    )

    static let levelUp = NPCHint(
        id: "level_up_stats",
        npcName: "Sage",
        message: "A new level. You have been given points: spend them in STATUS, on the hero’s page.",
        category: .onboard
    )

    static let inventory = NPCHint(
        id: "inventory_empty",
        npcName: "Sage",
        message: "Your bag is empty. Go to the shop: without gear the arena is short.",
        category: .gear
    )

    // MARK: - Contextual Hints (33 new)

    // HERO screen (8 hints)
    static let heroNoGear = NPCHint(
        id: "hero_no_gear",
        npcName: "Sage",
        message: "You are going out there with nothing on. I have read how that ends. Go to the shop.",
        ctaLabel: tr("GO TO SHOP", "В ЛАВКУ"),
        compactText: "Equip gear first",
        compactSublabel: "Visit the Shop for equipment",
        category: .gear
    )

    static let heroLowHpPotions = NPCHint(
        id: "hero_low_hp_potions",
        npcName: "Healer",
        message: "You are barely standing, and there is a potion in your bag. Drink it. Mort is busy enough.",
        ctaLabel: tr("HEAL", "ЛЕЧИТЬСЯ"),
        compactText: "Low HP — Drink potion",
        compactSublabel: "You have potions in inventory",
        category: .health
    )

    static let heroLowHpNoPotions = NPCHint(
        id: "hero_low_hp_no_potions",
        npcName: "Healer",
        message: "Barely alive and no potions. The shop is over there. Do not run: you will spill.",
        ctaLabel: tr("GO TO SHOP", "В ЛАВКУ"),
        compactText: "Critical HP — Buy potions",
        compactSublabel: "No potions left",
        category: .health
    )

    static let heroDamagedGear = NPCHint(
        id: "hero_damaged_gear",
        npcName: "Blacksmith",
        message: "Is that a sword or a butter knife? Your gear is falling apart. Tap it and choose Repair.",
        compactText: "Repair your gear",
        compactSublabel: "Tap an item to repair",
        category: .gear
    )

    static let heroUpgradeQuest = NPCHint(
        id: "hero_upgrade_quest",
        npcName: "Blacksmith",
        message: "Need to upgrade something? Choose a thing, tap Upgrade and do not breathe. Sometimes it does not work. Warriors have cried here.",
        compactText: "Upgrade an item",
        compactSublabel: "Active quest requirement",
        category: .quest
    )

    static let heroUpgradeNoItem = NPCHint(
        id: "hero_upgrade_no_item",
        npcName: "Blacksmith",
        message: "You have nothing to upgrade. Buy something in the shop and come back. The forge will wait.",
        ctaLabel: tr("GO TO SHOP", "В ЛАВКУ"),
        compactText: "Buy gear to upgrade",
        compactSublabel: "No upgradeable items",
        category: .gear
    )

    static let heroStatPoints = NPCHint(
        id: "hero_stat_points",
        npcName: "Sage",
        message: "Your points are lying unspent. Open STATUS. Later you may not have a later.",
        compactText: "Allocate stat points",
        compactSublabel: "Switch to STATUS tab",
        category: .reward
    )

    static let heroConsumableQuest = NPCHint(
        id: "hero_consumable_quest",
        npcName: "Healer",
        message: "The quest asks you to use something from your bag. Any potion will do.",
        compactText: "Use a consumable",
        compactSublabel: "Active quest requirement",
        category: .quest
    )

    // HUB screen (6 hints)
    static let hubNoStamina = NPCHint(
        id: "hub_no_stamina",
        npcName: "Tavern Keeper",
        message: "Out of stamina? Go to sleep, it gathers overnight. If you cannot wait, buy a vial in the shop.",
        compactText: "Stamina empty",
        compactSublabel: "Wait to recharge or visit Shop",
        category: .stamina
    )

    static let hubFirstPvp = NPCHint(
        id: "hub_first_pvp",
        npcName: "Arena Master",
        message: "You have not been in the arena yet. The dragon has to be fed today too. Choose a weak one and start.",
        ctaLabel: tr("FIGHT", "В БОЙ"),
        compactText: "Try the Arena!",
        compactSublabel: "Earn gold and climb ranks",
        category: .combat,
        iconAsset: "building-arena"
    )

    static let hubFirstDungeon = NPCHint(
        id: "hub_first_dungeon",
        npcName: "Dungeon Guide",
        message: "You have not been beyond the wall yet. The gates are not locked. Come back, if you can.",
        ctaLabel: tr("FIGHT", "В БОЙ"),
        compactText: "Try a Dungeon!",
        compactSublabel: "Clear monsters for rare loot",
        category: .combat,
        iconAsset: "boss-arena-warden-portrait"
    )

    static let hubFirstMine = NPCHint(
        id: "hub_first_mine",
        npcName: "Mine Foreman",
        message: "You have not been to the mine. It digs without you. Start it and go fight.",
        ctaLabel: tr("MINE", "В ШАХТУ"),
        compactText: "Visit the Gold Mine",
        compactSublabel: "Earn gold passively",
        category: .economy,
        iconAsset: "building-gold-mine"
    )

    static let hubMineReady = NPCHint(
        id: "hub_mine_ready",
        npcName: "Mine Foreman",
        message: "The gold is up. Collect it before somebody else does.",
        ctaLabel: tr("COLLECT", "ЗАБРАТЬ"),
        compactText: "Gold ready at the mine",
        compactSublabel: "Tap to collect your gains",
        category: .reward,
        iconAsset: "building-gold-mine"
    )

    static let hubUnclaimedRewards = NPCHint(
        id: "hub_unclaimed_rewards",
        npcName: "Herald",
        message: "You have a finished quest and an uncollected reward! Collect it. I have to announce this until you do.",
        compactText: "Claim quest rewards",
        compactSublabel: "Completed quests waiting",
        category: .reward
    )

    // ARENA screen (7 hints)
    static let arenaLowHpPotions = NPCHint(
        id: "arena_low_hp_potions",
        npcName: "Field Medic",
        message: "You want to fight in that state? Drink a potion first. I stitch, I do not raise the dead. That is Mort’s problem.",
        ctaLabel: tr("HEAL", "ЛЕЧИТЬСЯ"),
        compactText: "Heal before fighting",
        compactSublabel: "You have potions available",
        category: .health
    )

    static let arenaLowHpNoPotions = NPCHint(
        id: "arena_low_hp_no_potions",
        npcName: "Field Medic",
        message: "No health, no potions, and still going. Brave. Go to the shop first.",
        ctaLabel: tr("GO TO SHOP", "В ЛАВКУ"),
        compactText: "Buy potions first",
        compactSublabel: "No potions left",
        category: .health
    )

    static let arenaFirstFight = NPCHint(
        id: "arena_first_fight",
        npcName: "Arena Master",
        message: "Your first fight. Take the greenest ring: that is the weakest rival. Greed comes later.",
        compactText: "Pick your first fight!",
        compactSublabel: "Choose a weaker opponent to start",
        category: .combat
    )

    static let arenaLossStreak = NPCHint(
        id: "arena_loss_streak",
        npcName: "Arena Master",
        message: "Losing? Take a rival with a lower rating, or change your stance. I lost for a year. Then I got up.",
        compactText: "Try a weaker opponent",
        compactSublabel: "Switch Combat Stance for advantage",
        category: .combat
    )

    static let arenaLowStamina = NPCHint(
        id: "arena_low_stamina",
        npcName: "Arena Master",
        message: "You have nothing left to fight with. Rest, or buy a vial in the shop.",
        compactText: "Not enough stamina",
        compactSublabel: "Wait to recharge or visit Shop",
        category: .stamina
    )

    static let arenaFirstWin = NPCHint(
        id: "arena_first_win",
        npcName: "Arena Master",
        message: "The first win of the day pays extra. Only the first. Do not waste it.",
        compactText: "First Win Bonus available!",
        compactSublabel: "Extra rewards for today's first victory",
        category: .reward
    )

    // SHOP screen (5 hints)
    static let shopRedirectPotions = NPCHint(
        id: "shop_redirect_potions",
        npcName: "Merchant",
        message: "The healer sent you? Potions are in the Potions tab. Take two: one for now, one for later.",
        category: .navigate
    )

    static let shopRedirectGear = NPCHint(
        id: "shop_redirect_gear",
        npcName: "Merchant",
        message: "Need something to upgrade? Look in the Gear tab. Hargrim will do the rest, and swear.",
        category: .navigate
    )

    static let shopBroke = NPCHint(
        id: "shop_broke",
        npcName: "Merchant",
        message: "No money? Then we have nothing to talk about. Win a few fights or go to the mine.",
        compactText: "Earn gold first",
        compactSublabel: "Win fights or mine gold",
        category: .economy
    )

    static let shopGoldQuest = NPCHint(
        id: "shop_gold_quest",
        npcName: "Merchant",
        message: "A quest to spend gold? My favourite kind. Buy anything, it all counts.",
        compactText: "Spend gold for quest",
        compactSublabel: "Buy anything to complete quest",
        category: .quest
    )

    // DUNGEON screen (4 hints)
    static let dungeonLowStamina = NPCHint(
        id: "dungeon_low_stamina",
        npcName: "Dungeon Guide",
        message: "You have no stamina left. Rest or drink a vial. The monsters are not going anywhere.",
        compactText: "Need stamina",
        compactSublabel: "Wait to recharge or visit Shop",
        category: .stamina
    )

    static let dungeonLowHp = NPCHint(
        id: "dungeon_low_hp",
        npcName: "Dungeon Guide",
        message: "Half your health is gone, and you are going down. Drink a potion. I am the one who carries your things back.",
        compactText: "Heal before dungeon",
        compactSublabel: "Use a potion first",
        category: .health
    )

    static let dungeonQuest = NPCHint(
        id: "dungeon_quest",
        npcName: "Dungeon Guide",
        message: "A dungeon quest? Clear any floor. What it says about difficulty is not a joke.",
        compactText: "Complete dungeon for quest",
        compactSublabel: "Clear any floor to progress",
        category: .quest
    )

    // GOLD MINE (4 hints)
    static let mineReadyCollect = NPCHint(
        id: "mine_ready_collect",
        npcName: "Mine Foreman",
        message: "Done. Tap and collect. Do not ask who loaded it.",
        compactText: "Gold ready to collect!",
        compactSublabel: "Tap slot to claim",
        category: .reward
    )

    static let mineAllBusy = NPCHint(
        id: "mine_all_busy",
        npcName: "Mine Foreman",
        message: "Everyone is working. Go and fight, I will call you.",
        category: .status
    )

    static let mineCollectQuest = NPCHint(
        id: "mine_collect_quest",
        npcName: "Mine Foreman",
        message: "You need gold from the mine? Start a dig and come back when it is done.",
        compactText: "Collect for quest",
        compactSublabel: "Start mining if you haven't",
        category: .quest
    )

    // BATTLE PASS (1 hint)
    static let bpUnclaimedRewards = NPCHint(
        id: "bp_unclaimed_rewards",
        npcName: "Herald",
        message: "You have climbed the steps and left the rewards lying on them! Go and collect them.",
        compactText: "Claim BP rewards!",
        compactSublabel: "Tier rewards waiting",
        category: .reward
    )

    // ACHIEVEMENTS (1 hint)
    static let achievementUnclaimed = NPCHint(
        id: "achievement_unclaimed",
        npcName: "Chronicler",
        message: "Written down, but not collected. It spoils my page. Tap and collect.",
        compactText: "Claim achievement rewards!",
        compactSublabel: "Completed achievements waiting",
        category: .reward
    )

    // MINIGAMES (1 hint)
    static let shellGameQuest = NPCHint(
        id: "shell_game_quest",
        npcName: "Trickster",
        message: "A quest to play with me? Splendid. Three shells, one bone. Watch closely. It does not help, but watch.",
        compactText: "Play shell game for quest",
        compactSublabel: "Active quest requirement",
        category: .quest
    )

    static let allHints: [NPCHint] = [
        // Original 11 intro hints
        .hub, .arena, .hero, .shop, .dungeon, .goldMine,
        .battlePass, .achievements, .usePotion, .levelUp, .inventory,
        // HERO screen (8)
        .heroNoGear, .heroLowHpPotions, .heroLowHpNoPotions, .heroDamagedGear,
        .heroUpgradeQuest, .heroUpgradeNoItem, .heroStatPoints, .heroConsumableQuest,
        // HUB screen (7)
        .hubNoStamina, .hubFirstPvp, .hubFirstDungeon, .hubFirstMine,
        .hubMineReady, .hubUnclaimedRewards,
        // ARENA screen (7)
        .arenaLowHpPotions, .arenaLowHpNoPotions, .arenaFirstFight,
        .arenaLossStreak, .arenaLowStamina, .arenaFirstWin,
        // SHOP screen (5)
        .shopRedirectPotions, .shopRedirectGear, .shopBroke, .shopGoldQuest,
        // DUNGEON screen (4)
        .dungeonLowStamina, .dungeonLowHp, .dungeonQuest,
        // GOLD MINE (4)
        .mineReadyCollect, .mineAllBusy, .mineCollectQuest,
        // BATTLE PASS (1)
        .bpUnclaimedRewards,
        // ACHIEVEMENTS (1)
        .achievementUnclaimed,
        // MINIGAMES (1)
        .shellGameQuest
    ]
}
