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

    /// Extended lore text for boss detail sheet.
    /// Uses server description if long enough, otherwise generates client-side lore.
    var extendedLore: String {
        // If server already sends a meaty description (2+ sentences), use it
        if description.count > 80 { return description }
        // Client-side extended lore keyed by boss name (fallback for short server descriptions)
        let tagline = description.isEmpty ? "A fearsome dungeon guardian." : description
        return tagline + "\n\n" + Self.clientLore(for: name)
    }

    private static func clientLore(for name: String) -> String {
        let loreLookup: [String: String] = [
            // Training Camp (Bug #15) — short, flavorful blurbs for the
            // practice enemies on floors 1–9 plus the Bragg Bonebreaker finale.
            // Tone: wry, grounded, a little tongue-in-cheek — these are
            // sparring targets, not legends.
            "Straw Dummy": "Built by the first Arena fighters from whatever they could nail together: burlap, straw, a prayer. Every trainee has left bruises on it, and it still stands. Some swear they've heard it sigh when the evening wind rolls off the Stray City walls.",
            "Rusty Golem": "An old quarry automaton that kept working for a decade after its masters died. The trainers dragged it here to teach recruits that slow doesn't mean harmless. One of its gears is a cart wheel. Another is reportedly a dinner plate.",
            "Cave Spider": "Hatched in the cellar of the training grounds and never left. It's learned every rafter, every blind spot, every place a rookie forgets to look up. The keepers feed it table scraps so it stays just hungry enough to be interesting.",
            "Bone Warrior": "Reassembled by a traveling necromancer as a favor — or a prank — nobody's quite sure. It holds a rusted gladius in one hand and a shield patched with burlap in the other. Its skull still wears the helm of whoever it used to be.",
            "Fire Imp": "A minor hellion bound to a brass bell by a drunk warlock on a lost bet. It can't leave the courtyard, but inside the ring it flickers and giggles and sets the straw bales alight with cheerful enthusiasm.",
            "Scarecrow Mage": "A straw dummy with ambitions. A passing apprentice crammed a cracked mana crystal into its chest as a joke, and now it throws sparks when struck. Nobody has the heart — or the clearance — to decommission it.",
            "Shadow Stalker": "Not a real shadow beast — just a trainer in a cloak with a knack for stepping on the creaky boards on purpose. The illusion is charmed to move on its own when the trainer's off duty. Trainees rarely guess the trick before graduation.",
            "Iron Guardian": "The Arena's original gate-keeper automaton, retired after it mistook a dignitary for an intruder. Still in working order, still grumpy, still refuses to fall. Fighting it is considered the first real test before the upper tiers.",
            "Plague Bearer": "A practice effigy steeped in bog water and wrapped in herb-soaked rags to teach trainees how to hold their breath and keep their stance. Smells exactly as bad as you'd expect. The trainers find this hilarious.",
            "Bragg Bonebreaker": "The last obstacle before the Stray City's true Arena. Once a champion, now a teacher — Bragg wears the mask of every rival they've ever beaten. Defeating them isn't graduation. It's an invitation.",

            "Tomb Rat King": "Once a common sewer rat, it gorged on cursed alchemical runoff until it grew to monstrous size. Now it commands legions of diseased vermin from its throne of bones, spreading plague through the tunnels. Adventurers who underestimate its swarm tactics rarely return.",
            "Iron Sentinel": "Forged in the dying embers of a forgotten war, this construct still follows its last order: destroy all intruders. Its rusted joints creak with every swing, but each blow carries the weight of enchanted steel. Some say a trapped soul still screams inside its hollow chest.",
            "Broodmother Arachne": "Deep in the silk-choked caverns, she tends her thousand eggs. Her venom dissolves armor and flesh alike, and her web traps have ensnared even seasoned knights. The clicking of her mandibles echoes through the dark — a sound that haunts survivors forever.",
            "Bone Colossus": "Assembled from the remains of a hundred fallen warriors by a mad necromancer, this skeletal giant towers above the crypt halls. Each bone remembers its former life, and the colossus fights with the combined fury of all the souls bound within it.",
            "Pyrox the Eternal": "Born from the heart of a volcanic eruption, Pyrox has burned for millennia. Its molten core radiates heat that melts stone, and its breath turns sand to glass. Only weapons quenched in dragon blood can pierce its obsidian hide.",
            "The Fungal Sovereign": "What was once an elven druid became one with the mycelium network spanning miles underground. It speaks through spores and controls every mushroom, vine, and root in its domain. Those who breathe its pollen become extensions of its will.",
            "Serpent Pharaoh": "An ancient king who traded his humanity for immortality through serpent magic. His cobra crown grants dominion over all reptiles, and his gaze can paralyze the bravest warriors. His tomb holds treasures from a civilization lost to time.",
            "Gorefang the Butcher": "A demon summoned during a failed ritual, Gorefang broke free of its binding circle and slaughtered the cultists who called it forth. Now it guards its lair with savage glee, decorating the walls with the remains of challengers.",
            "The Lich Sovereign": "Once the greatest archmage of the eastern kingdoms, she chose undeath over mortality. Her phylactery is hidden somewhere in the deepest vault, making her nearly impossible to destroy permanently. Her spells can shatter minds and rend reality itself.",
            "Abyssal Overlord": "The final guardian of the darkest dungeon, the Overlord commands all the horrors that lurk in the deep. It was ancient when the world was young, and its power grows with every soul that perishes in its domain. Few have seen its true form and lived to describe it.",
        ]
        return loreLookup[name] ?? "Legends speak of this creature in hushed tones. Its power is matched only by the treasures it guards. Many have sought to defeat it — few have succeeded."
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
        description: "On the outskirts of the Stray City lies an old training ground, built by the first Arena fighters.",
        minLevel: 1, maxLevel: 10, energyCost: DungeonInfo.defaultRunCost,
        bosses: [
            // BUG-44/45/46 (QA 2026-04-10): HP lowered 250 → 120 and description
            // now says "won't fight back" to match the new server-side passive
            // behaviour. Straw Dummy is a tutorial target, not a boss fight.
            BossInfo(id: 1, name: "Straw Dummy", level: 1, hp: 120,
                     description: "A lifeless training target. It barely swings back — a safe place to learn the dice.",  // B36 (QA 2026-12-20): the dice duel does show its strikes
                     portraitImage: "boss-straw-dummy-portrait",
                     fullImage: "boss-straw-dummy-full",
                     loot: LootPreview.pay(floor: 1),
                     isRealBoss: false),
            BossInfo(id: 2, name: "Rusty Golem", level: 2, hp: 187,
                     description: "Gears grind. Rust crumbles. It still hits hard.",
                     portraitImage: "boss-rusty-golem-portrait",
                     fullImage: "boss-rusty-golem-full",
                     loot: LootPreview.pay(floor: 2),
                     isRealBoss: false),
            BossInfo(id: 3, name: "Cave Spider", level: 3, hp: 222,
                     description: "Eight legs, venomous fangs, zero mercy.",
                     portraitImage: "boss-cave-spider-portrait",
                     fullImage: "boss-cave-spider-full",
                     loot: LootPreview.pay(floor: 3),
                     isRealBoss: false),
            BossInfo(id: 4, name: "Bone Warrior", level: 4, hp: 262,
                     description: "Reassembled from fallen fighters. Sworn to guard.",
                     portraitImage: "boss-bone-warrior-portrait",
                     fullImage: "boss-bone-warrior-full",
                     loot: LootPreview.pay(floor: 4),
                     isRealBoss: false),
            BossInfo(id: 5, name: "Fire Imp", level: 5, hp: 292,
                     description: "Small, fast, and loves setting things on fire.",
                     portraitImage: "boss-fire-imp-portrait",
                     fullImage: "boss-fire-imp-full",
                     loot: LootPreview.pay(floor: 5),
                     isRealBoss: false),
            BossInfo(id: 6, name: "Scarecrow Mage", level: 6, hp: 338,
                     description: "Waves a stick. Sparks occasionally fly.",
                     portraitImage: "boss-scarecrow-mage-portrait",
                     fullImage: "boss-scarecrow-mage-full",
                     loot: LootPreview.pay(floor: 6),
                     isRealBoss: false),
            BossInfo(id: 7, name: "Shadow Stalker", level: 7, hp: 379,
                     description: "You won't see it coming. Literally.",
                     portraitImage: "boss-shadow-stalker-portrait",
                     fullImage: "boss-shadow-stalker-full",
                     loot: LootPreview.pay(floor: 7),
                     isRealBoss: false),
            BossInfo(id: 8, name: "Iron Guardian", level: 8, hp: 438,
                     description: "Built to protect. Refuses to fall.",
                     portraitImage: "boss-iron-guardian-portrait",
                     fullImage: "boss-iron-guardian-full",
                     loot: LootPreview.pay(floor: 8),
                     isRealBoss: false),
            BossInfo(id: 9, name: "Plague Bearer", level: 9, hp: 496,
                     description: "Its breath alone can fell a kingdom.",
                     portraitImage: "boss-plague-bearer-portrait",
                     fullImage: "boss-plague-bearer-full",
                     loot: LootPreview.pay(floor: 9),
                     isRealBoss: false),
            BossInfo(id: 10, name: "Bragg Bonebreaker", level: 10, hp: 583,
                     description: "The final test. Only the worthy may pass.",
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
        description: "Beneath the old cemetery lies a labyrinth of crumbling tombs and forgotten kings.",
        minLevel: 10, maxLevel: 20, energyCost: DungeonInfo.defaultRunCost,
        bosses: [
            BossInfo(id: 1, name: "Tomb Rat King", level: 10, hp: 670,
                     description: "Leads a swarm of diseased vermin.",
                     portraitImage: "boss-tomb-rat-king-portrait",
                     fullImage: "boss-tomb-rat-king-full",
                     loot: LootPreview.pay(floor: 1)),
            BossInfo(id: 2, name: "Crypt Walker", level: 11, hp: 770,
                     description: "Shambles endlessly through the dark corridors.",
                     portraitImage: "boss-crypt-walker-portrait",
                     fullImage: "boss-crypt-walker-full",
                     loot: LootPreview.pay(floor: 2)),
            BossInfo(id: 3, name: "Ghoul Brute", level: 12, hp: 855,
                     description: "Feeds on the fallen. Grows stronger each bite.",
                     portraitImage: "boss-ghoul-brute-portrait",
                     fullImage: "boss-ghoul-brute-full",
                     loot: LootPreview.pay(floor: 3)),
            BossInfo(id: 4, name: "Banshee", level: 13, hp: 915,
                     description: "Her wail pierces flesh and soul alike.",
                     portraitImage: "boss-banshee-portrait",
                     fullImage: "boss-banshee-full",
                     loot: LootPreview.pay(floor: 4)),
            BossInfo(id: 5, name: "Skeleton Knight", level: 14, hp: 955,
                     description: "Once a king's champion. Now a hollow guard.",
                     portraitImage: "boss-skeleton-knight-portrait",
                     fullImage: "boss-skeleton-knight-full",
                     loot: LootPreview.pay(floor: 5)),
            BossInfo(id: 6, name: "Corpse Weaver", level: 15, hp: 1045,
                     description: "Stitches the dead into abominations.",
                     portraitImage: "boss-corpse-weaver-portrait",
                     fullImage: "boss-corpse-weaver-full",
                     loot: LootPreview.pay(floor: 6)),
            BossInfo(id: 7, name: "Wraith Assassin", level: 16, hp: 1135,
                     description: "Phases through walls. Strikes from nowhere.",
                     portraitImage: "boss-wraith-assassin-portrait",
                     fullImage: "boss-wraith-assassin-full",
                     loot: LootPreview.pay(floor: 7)),
            BossInfo(id: 8, name: "Bone Colossus", level: 17, hp: 1270,
                     description: "A tower of fused skeletons. Unstoppable.",
                     portraitImage: "boss-bone-colossus-portrait",
                     fullImage: "boss-bone-colossus-full",
                     loot: LootPreview.pay(floor: 8)),
            BossInfo(id: 9, name: "Necro Priest", level: 18, hp: 1400,
                     description: "Commands the dead with whispered curses.",
                     portraitImage: "boss-necro-priest-portrait",
                     fullImage: "boss-necro-priest-full",
                     loot: LootPreview.pay(floor: 9)),
            BossInfo(id: 10, name: "Lich King Verath", level: 20, hp: 1720,
                     description: "Death incarnate. The catacombs are his domain.",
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
        description: "Deep inside the molten mountain, ancient forges still burn with primal fire.",
        minLevel: 20, maxLevel: 30, energyCost: DungeonInfo.defaultRunCost,
        bosses: [
            BossInfo(id: 1, name: "Lava Crawler", level: 20, hp: 1030,
                     description: "Slithers through magma like water.",
                     portraitImage: "boss-lava-crawler-portrait",
                     fullImage: "boss-lava-crawler-full",
                     loot: LootPreview.pay(floor: 1)),
            BossInfo(id: 2, name: "Ember Sprite", level: 21, hp: 1185,
                     description: "A dancing flame with a violent temper.",
                     portraitImage: "boss-ember-sprite-portrait",
                     fullImage: "boss-ember-sprite-full",
                     loot: LootPreview.pay(floor: 2)),
            BossInfo(id: 3, name: "Slag Brute", level: 22, hp: 1415,
                     description: "Forged from cooling lava. Nearly indestructible.",
                     portraitImage: "boss-slag-brute-portrait",
                     fullImage: "boss-slag-brute-full",
                     loot: LootPreview.pay(floor: 3)),
            BossInfo(id: 4, name: "Flame Hound", level: 23, hp: 1600,
                     description: "Hunts by heat signature. Never loses prey.",
                     portraitImage: "boss-flame-hound-portrait",
                     fullImage: "boss-flame-hound-full",
                     loot: LootPreview.pay(floor: 4)),
            BossInfo(id: 5, name: "Molten Shaman", level: 24, hp: 1850,
                     description: "Channels the mountain's fury into deadly spells.",
                     portraitImage: "boss-molten-shaman-portrait",
                     fullImage: "boss-molten-shaman-full",
                     loot: LootPreview.pay(floor: 5)),
            BossInfo(id: 6, name: "Obsidian Knight", level: 25, hp: 2035,
                     description: "Glass-like armor that shatters and reforms.",
                     portraitImage: "boss-obsidian-knight-portrait",
                     fullImage: "boss-obsidian-knight-full",
                     loot: LootPreview.pay(floor: 6)),
            BossInfo(id: 7, name: "Furnace Worm", level: 26, hp: 2215,
                     description: "Burrows through solid rock. Leaves trails of fire.",
                     portraitImage: "boss-furnace-worm-portrait",
                     fullImage: "boss-furnace-worm-full",
                     loot: LootPreview.pay(floor: 7)),
            BossInfo(id: 8, name: "Cinderlord", level: 27, hp: 2450,
                     description: "A walking inferno. Turns air to ash.",
                     portraitImage: "boss-cinderlord-portrait",
                     fullImage: "boss-cinderlord-full",
                     loot: LootPreview.pay(floor: 8)),
            BossInfo(id: 9, name: "Magma Titan", level: 28, hp: 2520,
                     description: "The forge's greatest creation. Or its greatest mistake.",
                     portraitImage: "boss-magma-titan-portrait",
                     fullImage: "boss-magma-titan-full",
                     loot: LootPreview.pay(floor: 9)),
            BossInfo(id: 10, name: "Pyrox the Eternal", level: 30, hp: 2620,
                     description: "Born when the world was fire. Will burn until it ends.",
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

    var headline: String { "\(levels) level\(levels == 1 ? "" : "s") above you" }
    var blows: String { "Your blows \u{2212}\(abs(heroBlow))% \u{00B7} his +\(bossBlow)%" }
    /// "4 levels above you · your blows −15%, his +15%"
    var line: String {
        "\(levels) level\(levels == 1 ? "" : "s") above you · your blows \u{2212}\(abs(heroBlow))%, his +\(bossBlow)%"
    }
    var spoken: String {
        "\(levels) level\(levels == 1 ? "" : "s") above you. Your blows land \(abs(heroBlow)) percent weaker, his \(bossBlow) percent harder."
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
