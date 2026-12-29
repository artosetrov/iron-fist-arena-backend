import SwiftUI

/// A drop opens on the shop's own card (Art, 2026-12-26: "the item's window is not
/// the one in the shop, there must be one style everywhere"). `ItemDetailSheet`
/// draws it; here are only the facts: who holds it, how often it falls.
struct LootPreviewSheet: View {
    let loot: LootPreview
    /// The boss that holds it.
    var boss: BossInfo? = nil
    let onClose: () -> Void

    @Environment(AppState.self) private var appState

    var body: some View {
        let judge = loot.isTrophy ? LootJudge(appState) : nil
        DropCard(item: loot.toItem(), worn: judge?.worn(for: loot),
                 drop: context(fit: judge?.fit(of: loot)), onClose: onClose)
    }

    private func context(fit: LootFit?) -> ItemDetailSheet.DropContext {
        var drop = ItemDetailSheet.DropContext(fit: fit)
        if let boss { drop.facts.append(.init(label: "Held by", value: boss.name)) }
        drop.facts.append(.init(label: loot.chance == nil ? "Amount" : "Chance",
                                value: loot.chanceText ?? loot.detail, isGold: true))
        if loot.isRandomGear {
            drop.headline = .init(kind: "Second roll", name: "Any Gear", line: "Always for your level and class")
            drop.note = "Luck raises the chance. When nothing suits you, a shard drops instead."
        } else if !loot.isTrophy {
            drop.headline = .init(kind: "Always paid", name: loot.name, line: "For every win")
        }
        return drop
    }
}

/// The shop's card for a thing that is only looked at.
struct DropCard: View {
    let item: Item
    /// What the hero wears in its slot.
    var worn: Item? = nil
    let drop: ItemDetailSheet.DropContext
    let onClose: () -> Void

    @Environment(AppState.self) private var appState

    var body: some View {
        let hero = appState.currentCharacter
        ItemDetailSheet(
            item: item,
            comparedItem: worn,
            playerGems: 0,
            upgradeChances: [],
            onEquip: {},
            onUnequip: {},
            onSell: {},
            onUse: {},
            onUpgrade: { _ in },
            onRepair: {},
            onClose: onClose,
            playerLevel: hero?.gearLevel ?? 1,
            playerClass: hero?.characterClass,
            currentMaxHp: hero?.maxHp,
            dropMode: drop
        )
    }
}

/// The spoils of a fight on the same card. They are in the bag already.
struct SpoilsCard: View {
    let loot: PendingLootItem
    let onClose: () -> Void

    @Environment(AppState.self) private var appState

    private var type: ItemType? { ItemType(rawValue: loot.resolvedTypeKey) }
    private var isThing: Bool { !loot.isGoldLike && !loot.isShard }

    private var item: Item {
        Item(
            id: loot.identifier,
            itemName: loot.displayName,
            itemType: type ?? .relic,
            rarity: ItemRarity(rawValue: loot.rarityKey) ?? .common,
            itemLevel: loot.resolvedLevel,
            upgradeLevel: loot.upgradeLevel,
            baseStats: isThing ? loot.baseStats ?? loot.stats : nil,
            specialEffect: loot.specialEffect,
            description: loot.description,
            imageUrl: loot.imageUrl,
            imageKey: loot.imageKey ?? (loot.isGoldLike ? "icon-gold" : loot.isShard ? GameIcon.shard : nil),
            quantity: isThing ? loot.resolvedQuantity : nil,
            consumableType: loot.consumableType,
            authoritativeEffectiveStats: isThing ? loot.stats : nil
        )
    }

    private var drop: ItemDetailSheet.DropContext {
        var drop = ItemDetailSheet.DropContext()
        if loot.isGoldLike {
            drop.headline = .init(kind: "Spoils", name: "\(loot.resolvedQuantity ?? 0) Gold", line: "Already in your purse")
        } else if loot.isShard {
            drop.headline = .init(kind: "\(item.rarity.displayName.capitalized) shard", name: loot.displayName, line: "Already in your bag")
        } else if loot.resolvedSellPrice > 0 {
            drop.facts.append(.init(label: "Sells for", value: "\(loot.resolvedSellPrice) gold", isGold: true))
        }
        return drop
    }

    var body: some View {
        DropCard(
            item: item,
            // Not the thing itself, should he have put it on already.
            worn: isThing ? appState.cachedInventory?.first {
                $0.isEquipped == true && $0.itemType == type && $0.id != loot.id
            } : nil,
            drop: drop,
            onClose: onClose
        )
    }
}

// MARK: - Does it suit the hero

/// The answer to "is it any good to me" for a drop.
enum LootFit: Equatable {
    /// Another class's gear, by its lock or by its stats.
    case foreign(String)
    /// The hero is below its level.
    case later(level: Int, isUpgrade: Bool)
    case upgrade
    case weaker

    /// Wearable now or later, and better than what is worn.
    var isUpgrade: Bool {
        switch self {
        case .upgrade: return true
        case .later(_, let isUpgrade): return isUpgrade
        case .foreign, .weaker: return false
        }
    }

    var short: String {
        switch self {
        case .foreign(let why): return why
        case .later(let level, let isUpgrade): return "\(isUpgrade ? "Suits you" : "Wearable") from level \(level)"
        case .upgrade: return "Better than yours"
        case .weaker: return "Weaker than yours"
        }
    }

    var ink: Color {
        switch self {
        case .foreign: return DarkFantasyTheme.textDanger
        case .later: return DarkFantasyTheme.textWarning
        case .upgrade: return DarkFantasyTheme.textStatusGood
        case .weaker: return DarkFantasyTheme.textSecondary
        }
    }
}

/// Weighs a drop for the hero on screen. Same class matrix and level rule as
/// the server's equip; a stat that does nothing for the class counts for
/// nothing, so a wand is no upgrade for a warrior however big its numbers.
@MainActor
struct LootJudge {
    private let hero: Character
    private let inventory: [Item]

    /// nil until the hero and his bag are loaded.
    init?(_ appState: AppState) {
        guard let hero = appState.currentCharacter, let inventory = appState.cachedInventory else { return nil }
        self.hero = hero
        self.inventory = inventory
    }

    func worn(for loot: LootPreview) -> Item? {
        inventory.first { $0.isEquipped == true && $0.itemType.rawValue == loot.itemTypeRaw }
    }

    func fit(of loot: LootPreview) -> LootFit {
        if !Character.canWear(characterClass: hero.characterClass.rawValue, restriction: loot.classRestriction) {
            return .foreign("Only a \(Self.className(loot.classRestriction)) can wear it")
        }
        // Its biggest number does nothing for him; a weapon has to hit with his stat.
        if let top = loot.stats.max(by: { $0.value < $1.value })?.key,
           idleStats.contains(top) || (loot.itemTypeRaw == "weapon" && Self.damageStats.contains(top) && top != damageStat) {
            switch top {
            case "int": return .foreign("Made for a Warlock")
            case "agi": return .foreign("Made for an Assassin")
            default: return .foreign("Made for a Warrior or a Guardian")
            }
        }
        let isUpgrade = power(loot.stats) > power(worn(for: loot)?.effectiveStats ?? [:])
        if let level = loot.level, hero.gearLevel < level { return .later(level: level, isUpgrade: isUpgrade) }
        return isUpgrade ? .upgrade : .weaker
    }

    /// What to save for: for every slot with nothing worn and nothing in the bag,
    /// the best piece the shop sells this hero today.
    func goals(in shop: [ShopItem], slots: [String]) -> [String: SlotGoal] {
        var best: [String: (item: ShopItem, power: Double)] = [:]
        for item in shop where !item.isConsumable && !item.isGemPurchase && item.requiredLevel <= hero.gearLevel {
            // The off hand takes a weapon too; what it is empty of is a relic.
            let homes = slots.filter { slot in
                let kinds: [String] = EquipmentViewModel.slotAccepts[slot] ?? [slot]
                return kinds.contains(item.itemType) && (slot == "weapon" || item.itemType != "weapon")
            }
            guard !homes.isEmpty, fit(of: item.asLoot) == .upgrade else { continue }
            let worth = power(item.baseStats ?? [:])
            for slot in homes {
                if let rival = best[slot] {
                    let isCheaper = worth == rival.power && item.goldPrice < rival.item.goldPrice
                    guard worth > rival.power || isCheaper else { continue }
                }
                best[slot] = (item, worth)
            }
        }
        return best.mapValues { pick in
            SlotGoal(itemId: pick.item.id, name: pick.item.itemName, price: pick.item.goldPrice,
                     missing: max(0, pick.item.goldPrice - hero.gold))
        }
    }

    /// The class as the game names it: "Assassin" for rogue.
    private static func className(_ raw: String?) -> String {
        CharacterClass(rawValue: (raw ?? "").lowercased())?.displayName ?? (raw ?? "").capitalized
    }

    private static let damageStats: Set<String> = ["str", "agi", "int"]

    private var damageStat: String {
        switch hero.characterClass {
        case .warrior, .tank: return "str"
        case .rogue: return "agi"
        case .mage: return "int"
        }
    }

    /// Damage stats of other classes (backend combat.ts: warrior and tank hit
    /// with STR, rogue with AGI, mage with INT). AGI also dodges and crits, so
    /// it is never idle.
    private var idleStats: Set<String> {
        switch hero.characterClass {
        case .warrior, .tank: return ["int"]
        case .rogue: return ["str", "int"]
        case .mage: return ["str"]
        }
    }

    /// The server's weights (item-balance.ts, DEFAULT_POWER_STAT_WEIGHTS).
    private static let weights: [String: Double] = [
        "str": 1, "agi": 1, "int": 1, "vit": 0.8, "end": 0.7, "wis": 0.7, "luk": 0.5, "cha": 0.3,
    ]

    private func power(_ stats: [String: Int]) -> Double {
        stats.reduce(0) { sum, stat in
            idleStats.contains(stat.key) ? sum : sum + Double(stat.value) * (Self.weights[stat.key] ?? 0)
        }
    }
}

/// The piece an empty slot waits for.
struct SlotGoal: Equatable {
    let itemId: String
    let name: String
    let price: Int
    /// Gold short of it; 0 when it can be bought now.
    let missing: Int

    var spoken: String {
        missing > 0 ? "\(name), \(missing) gold to go" : "\(name) for \(price) gold"
    }
}

extension ShopItem {
    /// The same piece as the judge reads it.
    var asLoot: LootPreview {
        LootPreview(icon: "", name: itemName, detail: "", rarity: rarity, itemTypeRaw: itemType,
                    level: requiredLevel, stats: baseStats ?? [:], classRestriction: classRestriction)
    }
}

extension LootPreview {
    /// "Weapon · Level 6"
    var kindLine: String? {
        guard isTrophy else { return nil }
        return [itemTypeRaw.capitalized, level.map { "Level \($0)" }].compactMap { $0 }.joined(separator: " · ")
    }
}
