#if DEBUG
import SwiftUI

// MARK: - The tale and the collection without a server

/// Shows the item card, its tale and the collection on answers of the real rules, for the
/// pictures of `.github/workflows/item-pictures.yml`:
///
///     ITEM_PREVIEW=/path/to/item_preview.json
///
/// The file is written by `backend/scripts/item-preview.ts`. `[tour] <name>` marks a picture.
struct ItemTalePreviewView: View {
    static var path: String? { ProcessInfo.processInfo.environment["ITEM_PREVIEW"].flatMap { $0.isEmpty ? nil : $0 } }

    private struct Answers: Decodable {
        let item: Item
        let pages: [String: ItemLorePage]
        let pagesRu: [String: ItemLorePage]
        let collection: ItemCollection
        let cards: [Card]
        let bag: [Item]
        let sets: [BroodSet]
        let chests: [ChestStore.Offer]
    }

    /// One state of the item card.
    private struct Card: Decodable {
        let name: String
        let item: Item
        let worn: Item?
        var level: Int? = nil
        /// "bag", "shop", "chest", "drop", "rival".
        var mode: String? = nil
        /// Put on besides the bag: catalog ids.
        var wearing: [String]? = nil
        var outcome: String? = nil
        var asks: String? = nil
    }

    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .en
    @State private var item: Item?
    @State private var tale: String?
    @State private var showsCollection = false
    @State private var card: Card?
    @State private var set: BroodSet?
    @State private var screen: String?

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let tale {
                ItemTaleView(catalogId: tale).id("\(tale)-\(language.rawValue)")
            } else if showsCollection {
                ItemCollectionView()
            } else if let screen {
                switch screen {
                case "hunts": SetHuntsView()
                case "chest shop": ChestShop(waiting: item, onClose: {})
                case "tavern chest": NavigationStack { StashDetailView() }
                case "sets": NavigationStack { HeroDetailView(shelf: .sets) }.defaultScrollAnchor(.bottom).id(screen)
                case "chest offer":
                    ZStack { ScreenBackdrop(image: "bg-armory"); ChestSection(vm: StashViewModel(appState: appState)) }
                case "chest": NavigationStack { HeroDetailView(shelf: .chest) }.defaultScrollAnchor(.bottom).id(screen)
                default: NavigationStack { HeroDetailView() }.defaultScrollAnchor(.bottom).id(screen)
                }
            } else if let set {
                SetPageView(set: set).id(set.id)
            } else if let card {
                sheet(card).id(card.name)
            } else if let item {
                ItemDetailSheet(
                    item: item, comparedItem: nil, playerGems: 0, upgradeChances: [],
                    onEquip: {}, onUnequip: {}, onSell: {}, onUse: {}, onUpgrade: { _ in }, onRepair: {}, onClose: {},
                    playerLevel: 50
                )
            }
        }
        .task { await walk() }
    }

    private func sheet(_ card: Card) -> some View {
        let mode = card.mode ?? "bag"
        let price = card.item.buyPrice ?? 0
        return ItemDetailSheet(
            item: card.item, comparedItem: card.worn, playerGems: 100, upgradeChances: [100, 100, 100, 100, 100, 80, 60, 40, 30, 20],
            onEquip: {}, onUnequip: {}, onSell: {}, onUse: {}, onUpgrade: { _ in }, onRepair: {}, onClose: {},
            shopMode: mode == "shop" ? .init(
                price: price, isGemPurchase: false, canAfford: price <= 9740, meetsLevel: (card.level ?? 50) >= card.item.itemLevel,
                isBuying: false, requiredLevel: card.item.itemLevel, isConsumable: card.item.itemType == .consumable, playerGold: 9740,
                onBuy: { _ in }, onBuyAndEquip: card.item.itemType == .consumable ? nil : {}
            ) : nil,
            playerLevel: card.level ?? 50, playerClass: .warrior, viewMode: mode == "rival",
            onDeposit: mode == "bag" && card.item.isEquipped != true && card.item.itemType != .consumable ? {} : nil,
            currentMaxHp: 933, onWithdraw: mode == "chest" ? {} : nil, heroStamina: (current: 72, max: 180), heroHealth: (current: 212, max: 933),
            upgradeOutcome: card.outcome == "success" ? .success(level: card.item.upgradeLevel ?? 1)
                : card.outcome == "dropped" ? .dropped(level: card.item.upgradeLevel ?? 1) : nil,
            dropMode: mode == "drop" ? .init(facts: [.init(label: "Light Sprite", value: "15%", isGold: true)],
                                            fit: .foreign("Made for a Warlock")) : nil,
            showUpgradeConfirm: card.asks == "upgrade", showSellConfirm: card.asks == "sell"
        )
    }

    /// The hero's own potions: two, many, the last one; and one on the shop's shelf.
    private var potions: [Card] {
        [("health_potion_large", 2, "bag"), ("health_potion_small", 12, "bag"), ("stamina_potion_medium", 1, "bag"),
         ("health_potion_medium", 1, "shop")].map { (key: String, count: Int, mode: String) -> Card in
            Card(name: "potion \(mode) x\(count)", item: Item(
                id: key, itemName: ConsumableCatalog.displayName(for: key), itemType: .consumable,
                rarity: ConsumableCatalog.rarity(for: key) ?? .common, itemLevel: 1, buyPrice: 150,
                catalogId: key, imageKey: key, quantity: count, consumableType: key
            ), worn: nil, mode: mode)
        }
    }

    private func walk() async {
        MockData.injectIntoAppState(appState)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let answers: Answers
        do {
            answers = try decoder.decode(Answers.self, from: Data(contentsOf: URL(fileURLWithPath: Self.path ?? "")))
        } catch {
            print("[item] \(error)")
            return say("broken")
        }
        ItemLoreSource.use(owner: appState.currentCharacter?.id)
        for page in answers.pages.values { if let id = page.item?.catalogId { ItemLoreSource.preload(page: page, for: id, .en) } }
        for page in answers.pagesRu.values { if let id = page.item?.catalogId { ItemLoreSource.preload(page: page, for: id, .ru) } }
        ItemLoreSource.preload(collection: answers.collection, .en)

        SetBookStore.shared.preload(answers.sets, for: appState.currentCharacter?.id)
        ChestStore.shared.bought(tier: 0, slots: 0, offers: answers.chests)
        for one in potions + answers.cards {
            let wearing = Set(one.wearing ?? [])
            appState.cachedInventory = answers.bag.map { thing in
                var thing = thing
                thing.isEquipped = wearing.contains(thing.catalogId ?? "")
                return thing
            }
            card = one
            // Never the bare name: "broken" is the word that ends the walk.
            await stop("card \(one.name)")
        }
        card = nil
        for one in answers.sets {
            set = one
            await stop("set \(one.name)")
        }
        set = nil
        item = answers.cards.first?.item
        for name in ["hunts", "chest offer", "chest shop", "chest shop owned", "bag", "sets", "chest", "tavern chest"] {
            if name == "chest offer" {
                StashViewModel.preview = []
                ChestStore.shared.previewLoaded()
            }
            if name == "chest shop owned" {
                ChestStore.shared.bought(tier: 1, slots: 20, offers: answers.chests.map {
                    .init(tier: $0.tier, key: $0.key, name: $0.name, slots: $0.slots, cost: $0.tier == 1 ? nil : ($0.cost ?? 0) - 1500)
                })
                StashViewModel.preview = Array(answers.bag.prefix(5))
                ChestStore.shared.moved(5)
                ChestStore.shared.previewLoaded()
            }
            screen = name == "chest shop owned" ? "chest shop" : name
            await stop(name)
        }
        screen = nil

        item = answers.item
        await stop("card")
        for id in answers.pages.values.compactMap({ $0.item?.catalogId }).sorted() {
            language = .en
            tale = id
            await stop("tale-\(id)")
        }
        language = .ru
        await stop("tale-ru")
        language = .en
        tale = nil
        showsCollection = true
        await stop("collection")
        say("end")
    }

    /// The photographer's note of the last picture it took (`scripts/living_tour.py`).
    private static var ackPath: String? { ProcessInfo.processInfo.environment["TOUR_ACK"] }
    /// How many pictures the walk has asked for.
    private static var pictures = 0

    private func stop(_ name: String) async {
        try? await Task.sleep(for: .seconds(2))
        say(name)
        await photographed()
    }

    /// Waits until this stop's picture is taken: here one can take a minute, and the walk
    /// was three stops further by then. Without a photographer, a moment to look.
    private func photographed() async {
        guard let path = Self.ackPath else {
            try? await Task.sleep(for: .seconds(5))
            return
        }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(500))
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= Self.pictures { return }
        }
    }

    private func say(_ name: String) {
        Self.pictures += 1
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
