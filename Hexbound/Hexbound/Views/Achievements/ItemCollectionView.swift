import SwiftUI

// MARK: - The collection
//
// Every thing of the world, by where it comes from. A found one shows itself and
// opens its tale; the rest are empty sockets with the kind of the thing on them.
// A thing sold or used up stays found.

struct ItemCollectionView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @AppStorage(LoreLanguage.storageKey) private var language: LoreLanguage = .ofPhone
    @State private var collection: ItemCollection?
    @State private var failed = false
    @State private var tale: Tale?

    private struct Tale: Identifiable { let id: String }

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceMS), count: 4
    )

    var body: some View {
        ZStack {
            ScreenBackdrop(image: "bg-hall-of-champions", scrim: .text)

            VStack(spacing: 0) {
                topBar
                if let collection {
                    progress(collection)
                    grid(collection)
                } else if failed {
                    Spacer()
                    ErrorStateView.loadFailed(message: nil) { Task { await load() } }
                    Spacer()
                } else {
                    Spacer()
                    HexPulseLoader(.compact).tint(DarkFantasyTheme.goldBright)
                    Spacer()
                }
            }
        }
        .task(id: language) { await load() }
        .fullScreenCover(item: $tale) { tale in
            ItemTaleView(catalogId: tale.id).environment(appState)
        }
    }

    private func load() async {
        ItemLoreSource.use(owner: appState.currentCharacter?.id)
        failed = false
        if let known = ItemLoreSource.cachedCollection(language) { collection = known }
        do {
            collection = try await ItemLoreSource.collection(language)
        } catch {
            guard !Task.isCancelled else { return }
            failed = collection == nil
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(DarkFantasyTheme.body.bold())
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(language("Close", "Закрыть"))
            Spacer()
            Text(language("The Collection", "Коллекция"))
                .font(language.sectionFont)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            Spacer()
            Button { language = language.other } label: {
                Text(language("RU", "EN"))
                    .font(DarkFantasyTheme.body.bold())
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(language("Read in Russian", "Читать по-английски"))
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
    }

    private func progress(_ all: ItemCollection) -> some View {
        ForgedProgressBar(fraction: all.total > 0 ? Double(all.found) / Double(all.total) : 0, height: 26)
            .overlay {
                Text(language("\(all.found) / \(all.total) Found", "Найдено \(all.found) / \(all.total)"))
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceXS)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(language("Found \(all.found) of \(all.total)", "Найдено \(all.found) из \(all.total)"))
    }

    private func grid(_ all: ItemCollection) -> some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: LayoutConstants.inventoryRowGap) {
                ForEach(all.groups) { group in
                    Section {
                        ForEach(group.items) { cell($0) }
                    } header: {
                        HStack(alignment: .firstTextBaseline) {
                            Text(group.title)
                                .font(language.sectionFont)
                                .foregroundStyle(DarkFantasyTheme.goldBright)
                            Spacer()
                            Text("\(group.found) / \(group.total)")
                                .font(DarkFantasyTheme.numeral)
                                .foregroundStyle(group.found == group.total ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.textSecondary)
                        }
                        .padding(.top, LayoutConstants.spaceMD)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM)
        }
    }

    @ViewBuilder
    private func cell(_ entry: ItemCollection.Entry) -> some View {
        if entry.found, let catalogId = entry.catalogId {
            ItemCardView(
                rarity: entry.itemRarity, imageKey: entry.pictureKey, imageUrl: entry.imageUrl,
                fallbackIcon: entry.itemType.icon,
                context: .loot
            ) {
                tale = Tale(id: catalogId)
            }
            .accessibilityLabel(entry.name ?? "")
        } else {
            ItemCardView(
                rarity: entry.itemRarity, imageKey: nil, imageUrl: nil, fallbackIcon: entry.itemType.icon,
                context: .equipment(slotAsset: entry.socketIcon)
            ) {}
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(language("Not found yet", "Ещё не найдено"))
        }
    }
}
