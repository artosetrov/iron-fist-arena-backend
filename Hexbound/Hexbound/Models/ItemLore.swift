import Foundation

// The story of an item and the collection of all of them.
// The server decides what is open: a tale comes only for a thing the account has
// found (backend `item-lore.ts`), so nothing here can give a closed one away.

/// A found thing as the lore screens draw it.
struct ItemLoreCard: Decodable, Hashable {
    let catalogId: String
    let name: String
    let type: String
    let rarity: String
    let level: Int
    let imageKey: String?
    let imageUrl: String?

    var itemRarity: ItemRarity { ItemRarity(rawValue: rarity) ?? .common }
    var itemType: ItemType { ItemType(rawValue: type) ?? .weapon }
    var pictureKey: String? { ItemLoreSource.pictureKey(type: itemType, catalogId: catalogId, imageKey: imageKey) }
}

/// GET /api/items/lore
struct ItemLorePage: Decodable {
    struct BookLink: Decodable, Hashable {
        let id: String
        let title: String
        /// The hero's level that opens it in the Book.
        let level: Int
    }
    struct SetStory: Decodable {
        let owner: String?
        let pieces: Int
        let of: Int
        /// Comes when every kind of piece has been found.
        let tale: String?
    }

    let open: Bool
    let item: ItemLoreCard?
    let line: String
    let tale: String?
    let origin: String?
    let book: [BookLink]
    let links: [ItemLoreCard]
    /// Things that know about this one and are not found yet.
    let unfoundLinks: Int
    let set: SetStory?
}

/// GET /api/items/collection
struct ItemCollection: Decodable {
    struct Entry: Decodable, Identifiable {
        let key: String
        let found: Bool
        let type: String
        let rarity: String
        let catalogId: String?
        let name: String?
        let imageKey: String?
        let imageUrl: String?

        var id: String { key }
        var itemRarity: ItemRarity { ItemRarity(rawValue: rarity) ?? .common }
        var itemType: ItemType { ItemType(rawValue: type) ?? .weapon }
        var pictureKey: String? { ItemLoreSource.pictureKey(type: itemType, catalogId: catalogId, imageKey: imageKey) }
        /// The kind of the thing, on its empty socket.
        var socketIcon: String {
            switch itemType {
            case .necklace: "icon-amulet"
            case .accessory: "icon-shield"
            case .consumable: "icon-potion"
            default: itemType.iconAsset ?? "icon-relic"
            }
        }
    }
    struct Group: Decodable, Identifiable {
        let id: String
        let title: String
        let found: Int
        let total: Int
        let items: [Entry]
    }

    let found: Int
    let total: Int
    let groups: [Group]
}

/// Loads both; the last answers stay for the session, so a screen opens on what
/// it knew and refreshes behind.
@MainActor
enum ItemLoreSource {
    private static var pages: [String: ItemLorePage] = [:]
    private static var collections: [LoreLanguage: ItemCollection] = [:]
    /// Whose answers these are.
    private static var owner: String?

    /// Potions keep old picture keys in the database; the bag maps them the same way.
    nonisolated static func pictureKey(type: ItemType, catalogId: String?, imageKey: String?) -> String? {
        guard type == .consumable else { return imageKey }
        return ConsumableCatalog.resolvedImageKey(consumableType: catalogId, catalogId: catalogId, imageKey: imageKey)
    }

    static func use(owner next: String?) {
        guard owner != next else { return }
        owner = next
        pages = [:]
        collections = [:]
    }

    static func cached(_ catalogId: String, _ language: LoreLanguage) -> ItemLorePage? {
        pages["\(language.rawValue):\(catalogId)"]
    }

    static func page(_ catalogId: String, _ language: LoreLanguage) async throws -> ItemLorePage {
        let page: ItemLorePage = try await APIClient.shared.get(
            APIEndpoints.itemsLore, params: ["catalog_id": catalogId, "lang": language.rawValue]
        )
        pages["\(language.rawValue):\(catalogId)"] = page
        return page
    }

    static func cachedCollection(_ language: LoreLanguage) -> ItemCollection? { collections[language] }

    static func collection(_ language: LoreLanguage) async throws -> ItemCollection {
        let all: ItemCollection = try await APIClient.shared.get(
            APIEndpoints.itemsCollection, params: ["lang": language.rawValue]
        )
        collections[language] = all
        return all
    }

    #if DEBUG
    /// Pictures only (`ItemTalePreviewView`): the answers, without a server.
    static func preload(page: ItemLorePage, for catalogId: String, _ language: LoreLanguage) {
        pages["\(language.rawValue):\(catalogId)"] = page
    }

    static func preload(collection: ItemCollection, _ language: LoreLanguage) {
        collections[language] = collection
    }
    #endif
}
