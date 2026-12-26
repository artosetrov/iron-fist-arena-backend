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
    }

    @Environment(AppState.self) private var appState
    @AppStorage(LoreLanguage.storageKey) private var language: LoreLanguage = .en
    @State private var item: Item?
    @State private var tale: String?
    @State private var showsCollection = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let tale {
                ItemTaleView(catalogId: tale).id("\(tale)-\(language.rawValue)")
            } else if showsCollection {
                ItemCollectionView()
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

    private func stop(_ name: String) async {
        try? await Task.sleep(for: .seconds(2.5))
        say(name)
        try? await Task.sleep(for: .seconds(4))
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
