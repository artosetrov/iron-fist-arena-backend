import SwiftUI

// MARK: - Boss Info

struct BossInfo: Identifiable, Hashable {
    let id: Int          // 1–10 boss number
    let name: String
    let level: Int
    let hp: Int
    let description: String
    let portraitImage: String   // Asset name for portrait (head & shoulders)
    let fullImage: String       // Asset name for full body (combat pose)
    /// Gold, this boss's own items, the random gear, XP. The built-in list holds
    /// only the pay: items come from the server (`DungeonInfo.withLoot`), so a
    /// card never names one the server does not drop.
    var loot: [LootPreview]
    /// Bug #14: Training Camp floors 1–9 are practice enemies, not real bosses.
    /// Only the floor-10 culmination (Bragg Bonebreaker) should wear the BOSS label.
    /// Defaults to true so every other dungeon keeps existing behaviour.
    var isRealBoss: Bool = true
    /// Authored one-sentence hook for the stage and the teaser (`hookLine`).
    /// Backend column `dungeon_bosses.tagline` (nullable). When absent, the
    /// hook falls back to `description` or its first sentence.
    /// Keep short (≤110 chars); `BossDetailSheet` uses `description`/`lore`
    /// for longer text.
    var tagline: String? = nil
    /// The dice nest he may leave (`DungeonInfo.withNests`).
    var nest: BossNest? = nil
    /// The finger of the Right Hand he holds (`DungeonInfo.withFingers`).
    var finger: FingerHolder? = nil
    /// What stands on his door: his pay and what the hero's level weighs against
    /// him (`DungeonInfo.withDoors`). Nil until the server's list has come.
    var door: BossDoor? = nil

    /// The boss's tale is the server's. The app used to add stories of its own to a short one,
    /// and they told of another world (a volcano's child, an elven druid, "Stray City").
    var extendedLore: String {
        description.isEmpty ? tr("A fearsome dungeon guardian.", "Грозный страж подземелья.") : description
    }

    var emoji: String {
        switch id {
        case 1: return GameIcon.battle
        case 2: return "gearshape.fill"
        case 3: return "ant.fill"
        case 4: return "skull.fill"
        case 5: return "flame.fill"
        case 6: return "sparkles"
        case 7: return "snake.fill"
        case 8: return "icon-training"
        case 9: return "skull.fill"
        case 10: return "crown.fill"
        default: return "sparkles"
        }
    }
}

// MARK: - Loot Preview

struct LootPreview: Identifiable, Hashable {
    let id = UUID()
    let icon: String
    let name: String
    let detail: String    // "120+" or "Rare · 15%"
    var imageUrl: String? = nil
    var imageKey: String? = nil
    var rarity: ItemRarity = .common
    /// Raw item type string from server (e.g. "weapon", "boots", "helmet")
    var itemTypeRaw: String = "weapon"
    /// How often it drops, in percent, the number the server rolls against.
    /// nil for gold and XP: they always come.
    var chance: Int? = nil
    var level: Int? = nil
    var stats: [String: Int] = [:]
    var classRestriction: String? = nil
    var blurb: String? = nil
    var catalogId: String? = nil
    /// Any gear for the hero's level instead of a named item.
    var isRandomGear: Bool = false

    /// One of this boss's own items.
    var isTrophy: Bool { chance != nil && !isRandomGear }
    /// "15%"; luck adds to the random gear, so its number is a floor.
    var chanceText: String? { chance.map { isRandomGear ? "\($0)%+" : "\($0)%" } }

    /// What the server pays for this boss, before the Charisma and Premium
    /// bonuses — hence the plus. The number is the server's own
    /// (`BossDoor`, lib/game/dungeon-pay.ts): a share of an arena win at the
    /// boss's level. Until the list has come, the least any boss of that floor
    /// pays. The cards used to promise up to 1,200 for a boss that paid 130
    /// (QA 2026-12-24).
    static func bossGold(_ boss: BossInfo) -> String { "\(boss.door?.gold ?? 30 + boss.id * 10)+" }
    /// The same for XP. Bosses pay no gems.
    static func bossXP(_ boss: BossInfo) -> String { "\(boss.door?.xp ?? 20 + boss.id * 8)+" }

    static func pay(_ boss: BossInfo) -> [LootPreview] {
        pay(gold: bossGold(boss), xp: bossXP(boss))
    }

    /// For the built-in tables below, before the server's list has come: the
    /// least a boss of that floor pays in any dungeon.
    static func pay(floor: Int) -> [LootPreview] {
        pay(gold: "\(30 + floor * 10)+", xp: "\(20 + floor * 8)+")
    }

    private static func pay(gold: String, xp: String) -> [LootPreview] {
        [
            LootPreview(icon: "coloncurrencysign.circle.fill", name: "Gold", detail: gold, imageKey: "loot-gold"),
            LootPreview(icon: "star.fill", name: "XP", detail: xp, imageKey: "loot-xp"),
        ]
    }

    /// The second roll of every boss: gear for the hero's level and class.
    static func randomGear(chance: Int) -> LootPreview {
        LootPreview(icon: "shippingbox.fill", name: "Random Gear", detail: "\(chance)%+",
                    imageKey: "rush2-chest-iron-closed", chance: chance, isRandomGear: true)
    }

    /// Fallback image asset key by item type — picks a real asset that exists in the catalog.
    /// Used when the server doesn't provide a specific imageKey for the item.
    var fallbackImageKey: String? {
        switch itemTypeRaw {
        case "weapon":     return "wpn_rusty_sword"
        case "helmet":     return "helm_leather_cap"
        case "chest":      return "chest_cloth_robe"
        case "gloves":     return "glove_cloth_wraps"
        case "legs":       return "legs_cloth_pants"
        case "boots":      return "boot_sandals"
        case "belt":       return "belt_leather"
        case "amulet":     return "amu_copper_chain"
        case "necklace":   return "neck_bone_charm"
        case "ring":       return "ring_copper"
        case "relic":      return "relic_old_coin"
        case "accessory":  return "acc_wooden_shield"
        case "consumable": return "health_potion_small"
        default:           return nil
        }
    }

    /// Resolved imageKey — remaps placeholder loot-* keys to real assets,
    /// then falls back to type-based generic asset.
    var resolvedImageKey: String? {
        if let key = imageKey {
            // Known currency icon mappings (loot-gold etc. don't exist in xcassets)
            switch key {
            case "loot-gold":  return "icon-gold"
            case "loot-xp":    return "icon-xp"
            case "loot-gems":  return "icon-gems"
            default:
                // 2026-10-14: named dungeon loot now ships its own art
                // (Assets.xcassets/Items/loot-*.imageset); use it when bundled.
                if key.hasPrefix("loot-"), UIImage(named: key) != nil { return key }
                // Real asset key from server (e.g. "wpn_excalibur") — use as-is
                if !key.hasPrefix("loot-") { return key }
            }
        }
        // Placeholder loot-* keys or nil — fall through to type-based fallback
        return fallbackImageKey
    }

    /// Convert to a lightweight Item for the detail sheet
    func toItem() -> Item {
        Item(
            id: id.uuidString,
            itemName: name,
            itemType: ItemType(rawValue: itemTypeRaw) ?? .weapon,
            rarity: rarity,
            itemLevel: level ?? 1,
            baseStats: stats,
            description: isRandomGear ? nil : blurb,
            catalogId: catalogId,
            classRestriction: classRestriction,
            imageUrl: imageUrl,
            imageKey: resolvedImageKey
        )
    }
}

// MARK: - Boss State

enum BossState {
    case defeated
    case current
    case locked
}

// MARK: - Dungeon State

enum DungeonState {
    case locked(requirement: String)
    case inProgress(defeated: Int)
    case completed
}

// MARK: - Dungeon Info

struct DungeonInfo: Identifiable {
    let id: String
    let name: String
    let icon: String
    let description: String
    let minLevel: Int
    let maxLevel: Int
    /// Stamina to open a run. The server sends the real price (`/dungeons/list`);
    /// the built-in dungeons carry the same default.
    let energyCost: Int
    /// `STAMINA.DUNGEON_NORMAL` in backend/src/lib/game/balance.ts.
    static let defaultRunCost = 20
    var bosses: [BossInfo]
    let themeColor: Color
    let rewardIcons: [String]    // Quick preview icons for dungeon card

    var totalBosses: Int { bosses.count }

    // MARK: - Static Fallback Data

    static let fallback: [DungeonInfo] = [
        trainingCamp,
        desecratedCatacombs,
        volcanicForge,
    ]

    /// Deprecated — use dynamic loading. Kept as fallback only.
    static let all: [DungeonInfo] = fallback

    static let difficultyCosts: [String: Int] = [
        "easy": 15, "normal": 20, "hard": 25
    ]

    // MARK: - Training Camp

    static let trainingCamp = DungeonInfo(
        id: "training_camp",
        name: "Training Camp",
        icon: GameIcon.battle,
        description: tr("On the outskirts of the Stray City lies an old training ground, built by the first Arena fighters.", "За стеной Дрегмара лежит старый двор, где учились первые бойцы арены."),
        minLevel: 1, maxLevel: 10, energyCost: DungeonInfo.defaultRunCost,
        bosses: [
            // BUG-44/45/46 (QA 2026-04-10): HP lowered 250 → 120 and description
            // now says "won't fight back" to match the new server-side passive
            // behaviour. Straw Dummy is a tutorial target, not a boss fight.
            BossInfo(id: 1, name: "Straw Dummy", level: 1, hp: 120,
                     description: tr("A lifeless training target. It barely swings back — a safe place to learn the dice.", "Мёртвая мишень. Сдачи почти не даёт: на ней спокойно учатся бросать кости."),  // B36 (QA 2026-12-20): the dice duel does show its strikes
                     portraitImage: "boss-straw-dummy-portrait",
                     fullImage: "boss-straw-dummy-full",
                     loot: LootPreview.pay(floor: 1),
                     isRealBoss: false),
            BossInfo(id: 2, name: "Rusty Golem", level: 2, hp: 187,
                     description: tr("Gears grind. Rust crumbles. It still hits hard.", "Шестерни скрипят. Ржавчина сыплется. Бьёт всё равно больно."),
                     portraitImage: "boss-rusty-golem-portrait",
                     fullImage: "boss-rusty-golem-full",
                     loot: LootPreview.pay(floor: 2),
                     isRealBoss: false),
            BossInfo(id: 3, name: "Cave Spider", level: 3, hp: 222,
                     description: tr("Eight legs, venomous fangs, zero mercy.", "Восемь ног, ядовитые клыки, жалости ноль."),
                     portraitImage: "boss-cave-spider-portrait",
                     fullImage: "boss-cave-spider-full",
                     loot: LootPreview.pay(floor: 3),
                     isRealBoss: false),
            BossInfo(id: 4, name: "Bone Warrior", level: 4, hp: 262,
                     description: tr("Reassembled from fallen fighters. Sworn to guard.", "Собран из павших бойцов. Поклялся сторожить."),
                     portraitImage: "boss-bone-warrior-portrait",
                     fullImage: "boss-bone-warrior-full",
                     loot: LootPreview.pay(floor: 4),
                     isRealBoss: false),
            BossInfo(id: 5, name: "Fire Imp", level: 5, hp: 292,
                     description: tr("Small, fast, and loves setting things on fire.", "Мелкий, быстрый и обожает всё поджигать."),
                     portraitImage: "boss-fire-imp-portrait",
                     fullImage: "boss-fire-imp-full",
                     loot: LootPreview.pay(floor: 5),
                     isRealBoss: false),
            BossInfo(id: 6, name: "Scarecrow Mage", level: 6, hp: 338,
                     description: tr("Waves a stick. Sparks occasionally fly.", "Машет палкой. Иногда летят искры."),
                     portraitImage: "boss-scarecrow-mage-portrait",
                     fullImage: "boss-scarecrow-mage-full",
                     loot: LootPreview.pay(floor: 6),
                     isRealBoss: false),
            BossInfo(id: 7, name: "Shadow Stalker", level: 7, hp: 379,
                     description: tr("You won't see it coming. Literally.", "Ты его не увидишь. Буквально."),
                     portraitImage: "boss-shadow-stalker-portrait",
                     fullImage: "boss-shadow-stalker-full",
                     loot: LootPreview.pay(floor: 7),
                     isRealBoss: false),
            BossInfo(id: 8, name: "Iron Guardian", level: 8, hp: 438,
                     description: tr("Built to protect. Refuses to fall.", "Создан защищать. Падать отказывается."),
                     portraitImage: "boss-iron-guardian-portrait",
                     fullImage: "boss-iron-guardian-full",
                     loot: LootPreview.pay(floor: 8),
                     isRealBoss: false),
            BossInfo(id: 9, name: "Plague Bearer", level: 9, hp: 496,
                     description: tr("Its breath alone can fell a kingdom.", "Одним выдохом кладёт королевство."),
                     portraitImage: "boss-plague-bearer-portrait",
                     fullImage: "boss-plague-bearer-full",
                     loot: LootPreview.pay(floor: 9),
                     isRealBoss: false),
            BossInfo(id: 10, name: "Bragg Bonebreaker", level: 10, hp: 583,
                     description: tr("The final test. Only the worthy may pass.", "Последняя проверка. Пройдёт только достойный."),
                     portraitImage: "boss-arena-warden-portrait",
                     fullImage: "boss-arena-warden-full",
                     loot: LootPreview.pay(floor: 10)),
        ],
        themeColor: DarkFantasyTheme.glowArena,
        rewardIcons: ["coloncurrencysign.circle.fill", "sword", "scroll.fill", "diamond.fill"]
    )

    // MARK: - Desecrated Catacombs

    static let desecratedCatacombs = DungeonInfo(
        id: "desecrated_catacombs",
        name: "Desecrated Catacombs",
        icon: "skull.fill",
        description: tr("Beneath the old cemetery lies a labyrinth of crumbling tombs and forgotten kings.", "Под старым кладбищем тянется лабиринт осыпающихся гробниц и забытых королей."),
        minLevel: 10, maxLevel: 20, energyCost: DungeonInfo.defaultRunCost,
        bosses: [
            BossInfo(id: 1, name: "Tomb Rat King", level: 10, hp: 670,
                     description: tr("Leads a swarm of diseased vermin.", "Ведёт за собой стаю заразных крыс."),
                     portraitImage: "boss-tomb-rat-king-portrait",
                     fullImage: "boss-tomb-rat-king-full",
                     loot: LootPreview.pay(floor: 1)),
            BossInfo(id: 2, name: "Crypt Walker", level: 11, hp: 770,
                     description: tr("Shambles endlessly through the dark corridors.", "Вечно шаркает по тёмным коридорам."),
                     portraitImage: "boss-crypt-walker-portrait",
                     fullImage: "boss-crypt-walker-full",
                     loot: LootPreview.pay(floor: 2)),
            BossInfo(id: 3, name: "Ghoul Brute", level: 12, hp: 855,
                     description: tr("Feeds on the fallen. Grows stronger each bite.", "Жрёт павших. С каждым куском сильнее."),
                     portraitImage: "boss-ghoul-brute-portrait",
                     fullImage: "boss-ghoul-brute-full",
                     loot: LootPreview.pay(floor: 3)),
            BossInfo(id: 4, name: "Banshee", level: 13, hp: 915,
                     description: tr("Her wail pierces flesh and soul alike.", "Её вой режет и плоть, и душу."),
                     portraitImage: "boss-banshee-portrait",
                     fullImage: "boss-banshee-full",
                     loot: LootPreview.pay(floor: 4)),
            BossInfo(id: 5, name: "Skeleton Knight", level: 14, hp: 955,
                     description: tr("Once a king's champion. Now a hollow guard.", "Когда-то первый боец короля. Теперь пустой страж."),
                     portraitImage: "boss-skeleton-knight-portrait",
                     fullImage: "boss-skeleton-knight-full",
                     loot: LootPreview.pay(floor: 5)),
            BossInfo(id: 6, name: "Corpse Weaver", level: 15, hp: 1045,
                     description: tr("Stitches the dead into abominations.", "Сшивает мертвецов в уродов."),
                     portraitImage: "boss-corpse-weaver-portrait",
                     fullImage: "boss-corpse-weaver-full",
                     loot: LootPreview.pay(floor: 6)),
            BossInfo(id: 7, name: "Wraith Assassin", level: 16, hp: 1135,
                     description: tr("Phases through walls. Strikes from nowhere.", "Ходит сквозь стены. Бьёт из ниоткуда."),
                     portraitImage: "boss-wraith-assassin-portrait",
                     fullImage: "boss-wraith-assassin-full",
                     loot: LootPreview.pay(floor: 7)),
            BossInfo(id: 8, name: "Bone Colossus", level: 17, hp: 1270,
                     description: tr("A tower of fused skeletons. Unstoppable.", "Башня из сросшихся скелетов. Не остановить."),
                     portraitImage: "boss-bone-colossus-portrait",
                     fullImage: "boss-bone-colossus-full",
                     loot: LootPreview.pay(floor: 8)),
            BossInfo(id: 9, name: "Necro Priest", level: 18, hp: 1400,
                     description: tr("Commands the dead with whispered curses.", "Командует мёртвыми шёпотом проклятий."),
                     portraitImage: "boss-necro-priest-portrait",
                     fullImage: "boss-necro-priest-full",
                     loot: LootPreview.pay(floor: 9)),
            BossInfo(id: 10, name: "Lich King Verath", level: 20, hp: 1720,
                     description: tr("Death incarnate. The catacombs are his domain.", "Сама смерть. Катакомбы его владения."),
                     portraitImage: "boss-lich-king-portrait",
                     fullImage: "boss-lich-king-full",
                     loot: LootPreview.pay(floor: 10)),
        ],
        themeColor: DarkFantasyTheme.glowMystic,
        rewardIcons: ["coloncurrencysign.circle.fill", "sword", "shield.fill", "diamond.fill"]
    )

    // MARK: - Volcanic Forge

    static let volcanicForge = DungeonInfo(
        id: "volcanic_forge",
        name: "Volcanic Forge",
        icon: "flame.fill",
        description: tr("Deep inside the molten mountain, ancient forges still burn with primal fire.", "В глубине расплавленной горы до сих пор горят древние горны."),
        minLevel: 20, maxLevel: 30, energyCost: DungeonInfo.defaultRunCost,
        bosses: [
            BossInfo(id: 1, name: "Lava Crawler", level: 20, hp: 1030,
                     description: tr("Slithers through magma like water.", "Скользит по магме как по воде."),
                     portraitImage: "boss-lava-crawler-portrait",
                     fullImage: "boss-lava-crawler-full",
                     loot: LootPreview.pay(floor: 1)),
            BossInfo(id: 2, name: "Ember Sprite", level: 21, hp: 1185,
                     description: tr("A dancing flame with a violent temper.", "Пляшущее пламя со скверным нравом."),
                     portraitImage: "boss-ember-sprite-portrait",
                     fullImage: "boss-ember-sprite-full",
                     loot: LootPreview.pay(floor: 2)),
            BossInfo(id: 3, name: "Slag Brute", level: 22, hp: 1415,
                     description: tr("Forged from cooling lava. Nearly indestructible.", "Отлит из остывшей лавы. Почти не ломается."),
                     portraitImage: "boss-slag-brute-portrait",
                     fullImage: "boss-slag-brute-full",
                     loot: LootPreview.pay(floor: 3)),
            BossInfo(id: 4, name: "Flame Hound", level: 23, hp: 1600,
                     description: tr("Hunts by heat signature. Never loses prey.", "Охотится по теплу. Добычу не теряет."),
                     portraitImage: "boss-flame-hound-portrait",
                     fullImage: "boss-flame-hound-full",
                     loot: LootPreview.pay(floor: 4)),
            BossInfo(id: 5, name: "Molten Shaman", level: 24, hp: 1850,
                     description: tr("Channels the mountain's fury into deadly spells.", "Направляет ярость горы в смертельные чары."),
                     portraitImage: "boss-molten-shaman-portrait",
                     fullImage: "boss-molten-shaman-full",
                     loot: LootPreview.pay(floor: 5)),
            BossInfo(id: 6, name: "Obsidian Knight", level: 25, hp: 2035,
                     description: tr("Glass-like armor that shatters and reforms.", "Стеклянная броня: бьётся и срастается снова."),
                     portraitImage: "boss-obsidian-knight-portrait",
                     fullImage: "boss-obsidian-knight-full",
                     loot: LootPreview.pay(floor: 6)),
            BossInfo(id: 7, name: "Furnace Worm", level: 26, hp: 2215,
                     description: tr("Burrows through solid rock. Leaves trails of fire.", "Роет сплошной камень. За ним остаётся огонь."),
                     portraitImage: "boss-furnace-worm-portrait",
                     fullImage: "boss-furnace-worm-full",
                     loot: LootPreview.pay(floor: 7)),
            BossInfo(id: 8, name: "Cinderlord", level: 27, hp: 2450,
                     description: tr("A walking inferno. Turns air to ash.", "Ходячее пекло. Превращает воздух в пепел."),
                     portraitImage: "boss-cinderlord-portrait",
                     fullImage: "boss-cinderlord-full",
                     loot: LootPreview.pay(floor: 8)),
            BossInfo(id: 9, name: "Magma Titan", level: 28, hp: 2520,
                     description: tr("The forge's greatest creation. Or its greatest mistake.", "Лучшее творение кузни. Или худшая её ошибка."),
                     portraitImage: "boss-magma-titan-portrait",
                     fullImage: "boss-magma-titan-full",
                     loot: LootPreview.pay(floor: 9)),
            BossInfo(id: 10, name: "Pyrox the Eternal", level: 30, hp: 2620,
                     description: tr("Born when the world was fire. Will burn until it ends.", "Родился, когда мир был огнём. Будет гореть, пока мир не кончится."),
                     portraitImage: "boss-pyrox-portrait",
                     fullImage: "boss-pyrox-full",
                     loot: LootPreview.pay(floor: 10)),
        ],
        themeColor: DarkFantasyTheme.glowForge,
        rewardIcons: ["coloncurrencysign.circle.fill", "sword", "shield.fill", "diamond.fill"]
    )
}

// MARK: - What a boss can do

/// The powers the dice duel really gives a boss (backend/src/lib/game/dice.ts,
/// `rollRound`). Every dungeon boss has these two and no others: say no more
/// than the fight does.
struct BossPower: Identifiable {
    let name: (en: String, ru: String)
    let text: (en: String, ru: String)
    /// The blank die face that stood here had nothing on it: a pale empty square.
    let icon: String
    var id: String { name.en }

    static let all: [BossPower] = [
        BossPower(name: ("Shown Hand", "Открытый замах"),
                  text: ("His next attack die glows a round early. Guard that spot.",
                         "Его следующий кубик атаки светится за раунд. Прикрой это место."),
                  icon: "dice-showcase-attack"),
        BossPower(name: ("Second Strike", "Второй удар"),
                  text: ("At half health he rolls a second attack die. It hits weaker.",
                         "На половине здоровья он бросает второй кубик атаки. Бьёт слабее."),
                  icon: "icon-fights"),
    ]
}

// MARK: - Loot from the server

/// One dungeon's drops as `/api/dungeons/list` sends them: the same table the
/// server rolls when a boss falls (backend/src/lib/game/dungeon-loot.ts).
struct DungeonLootTable: Decodable {
    struct Drop: Decodable {
        let floor: Int
        let chance: Int
        /// Opens its tale; an older server does not send it.
        let catalogId: String?
        let name: String
        let type: String
        let rarity: String
        let level: Int
        let baseStats: [String: Int]?
        let classRestriction: String?
        let imageUrl: String?
        let imageKey: String?
        let description: String?
    }

    let dungeonId: String
    let gearChance: Int
    let finalGearChance: Int
    let drops: [Drop]
}

extension LootPreview {
    init(_ drop: DungeonLootTable.Drop) {
        let rarity = ItemRarity(rawValue: drop.rarity) ?? .common
        self.init(
            icon: "shippingbox.fill",
            name: drop.name,
            detail: "\(rarity.rawValue.capitalized) · \(drop.chance)%",
            imageUrl: drop.imageUrl,
            imageKey: drop.imageKey,
            rarity: rarity,
            itemTypeRaw: drop.type,
            chance: drop.chance,
            level: drop.level,
            stats: drop.baseStats ?? [:],
            classRestriction: drop.classRestriction,
            blurb: drop.description,
            catalogId: drop.catalogId
        )
    }
}

extension BossInfo {
    /// This boss's own items.
    var trophies: [LootPreview] { loot.filter(\.isTrophy) }
    var randomGear: LootPreview? { loot.first(where: \.isRandomGear) }
}

extension DungeonInfo {
    /// Puts the server's drops on the bosses that hold them.
    func withLoot(_ table: DungeonLootTable?) -> DungeonInfo {
        guard let table else { return self }
        var copy = self
        copy.bosses = bosses.map { boss in
            var boss = boss
            let pay = LootPreview.pay(boss)
            let gear = boss.id == totalBosses ? table.finalGearChance : table.gearChance
            var loot = [pay[0]]
            loot += table.drops.filter { $0.floor == boss.id }.map { LootPreview($0) }
            loot += [LootPreview.randomGear(chance: gear), pay[1]]
            boss.loot = loot
            return boss
        }
        return copy
    }
}

/// The dice nest one boss leaves, once (backend/src/lib/game/dice-nests.ts).
/// A boss above the hero's level: his blows land weaker and the boss's harder
/// by the same share. Counted by the server (lib/game/level-gap.ts); the app
/// only shows it.
struct LevelGapLine: Decodable, Hashable {
    let levels: Int
    /// Percent, negative: -15.
    let heroBlow: Int
    /// Percent: 15.
    let bossBlow: Int
    /// The hero level at which the gap costs nothing; nil on an older server.
    var evenLevel: Int? = nil

    var headline: String { tr("\(levels) level\(levels == 1 ? "" : "s") above you", "На \(levels) \(ruPlural(levels, "уровень", "уровня", "уровней")) выше тебя") }
    var blows: String { tr("Your blows \u{2212}\(abs(heroBlow))% \u{00B7} his +\(bossBlow)%", "Твои удары \u{2212}\(abs(heroBlow))% \u{00B7} его +\(bossBlow)%") }
    /// "4 levels above you · your blows −15%, his +15%"
    var line: String {
        tr("\(levels) level\(levels == 1 ? "" : "s") above you · your blows \u{2212}\(abs(heroBlow))%, his +\(bossBlow)%", "На \(levels) \(ruPlural(levels, "уровень", "уровня", "уровней")) выше тебя · твои удары \u{2212}\(abs(heroBlow))%, его +\(bossBlow)%")
    }
    var spoken: String {
        tr("\(levels) level\(levels == 1 ? "" : "s") above you. Your blows land \(abs(heroBlow)) percent weaker, his \(bossBlow) percent harder.", "На \(levels) \(ruPlural(levels, "уровень", "уровня", "уровней")) выше тебя. Твои удары слабее на \(abs(heroBlow)) процентов, его сильнее на \(bossBlow).")
    }
}

/// What stands on a boss's door before the fight (`doors` of /api/dungeons/list).
struct BossDoor: Decodable, Hashable {
    let floor: Int
    let level: Int
    let gold: Int
    let xp: Int
    let levelGap: LevelGapLine?
}

struct DungeonDoors: Decodable {
    let dungeonId: String
    let bosses: [BossDoor]
}

extension DungeonInfo {
    /// Every boss gets his door; the pay rows of his loot take its numbers.
    func withDoors(_ doors: [DungeonDoors]) -> DungeonInfo {
        guard let own = doors.first(where: { $0.dungeonId == id }) else { return self }
        var copy = self
        copy.bosses = bosses.map { boss in
            var boss = boss
            boss.door = own.bosses.first { $0.floor == boss.id }
            let pay = LootPreview.pay(boss)
            boss.loot = boss.loot.map { row in pay.first { $0.name == row.name && row.chance == nil } ?? row }
            return boss
        }
        return copy
    }
}

struct BossNest: Decodable, Hashable {
    let dungeonId: String
    let floor: Int
    let key: String
    let name: String
    let rarity: String
    let lore: String
    let chance: Int

    var itemRarity: ItemRarity { ItemRarity(rawValue: rarity) ?? .rare }
}

extension DungeonInfo {
    /// Puts the server's nests on the bosses that keep them, if this build can draw them.
    func withNests(_ nests: [BossNest]) -> DungeonInfo {
        let own = nests.filter { $0.dungeonId == id && DiceNest.canDraw($0.key) }
        guard !own.isEmpty else { return self }
        var copy = self
        copy.bosses = bosses.map { boss in
            var keeper = boss
            keeper.nest = own.first { $0.floor == boss.id }
            return keeper
        }
        return copy
    }
}

// MARK: - Server list merge

extension DungeonInfo {
    /// The server's dungeon list merged with the hand-written ones: known
    /// dungeons keep their richer client data (portraits, lore), and the
    /// three starters (levels 1–29, code-only on the backend) are always
    /// present — replacing the list wholesale made a fresh DB show zero
    /// low-level dungeons (AUDIT-2026-10-13 H11).
    static func merged(withServer serverList: [DungeonInfo]) -> [DungeonInfo] {
        var merged = serverList.map { serverDungeon in
            fallback.first { $0.id == serverDungeon.id } ?? serverDungeon
        }
        let serverIds = Set(serverList.map(\.id))
        let starters = fallback.filter { !serverIds.contains($0.id) }
        if !starters.isEmpty {
            merged = (starters + merged).sorted { $0.minLevel < $1.minLevel }
        }
        return merged
    }
}
