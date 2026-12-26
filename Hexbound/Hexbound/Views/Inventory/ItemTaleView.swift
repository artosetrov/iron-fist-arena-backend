import SwiftUI

// MARK: - The tale of an item
//
// Opened from the item card and from the collection. One parchment: the thing, its
// tale, the story of its set, the pages of the Book it leads to and the other
// things that know something about it. A found one opens its own tale in place;
// the way back is the arrow. The words come in the language chosen in the Book,
// the names of things stay as the rest of the game has them.

struct ItemTaleView: View {
    /// The first thing; then each next one that was tapped.
    @State private var path: [String]
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @AppStorage(LoreLanguage.storageKey) private var language: LoreLanguage = .ofPhone
    @State private var page: ItemLorePage?
    @State private var failed = false
    @State private var bookEntry: BookEntry?

    private struct BookEntry: Identifiable { let id: String }

    init(catalogId: String) {
        _path = State(initialValue: [catalogId])
    }

    private var current: String { path.last ?? "" }
    private var heroLevel: Int { appState.currentCharacter?.level ?? 1 }

    var body: some View {
        ZStack {
            ScreenBackdrop(image: "bg-hall-of-champions", scrim: .text)

            VStack(spacing: 0) {
                topBar
                if let page {
                    ScrollView {
                        parchment(page)
                            .padding(.horizontal, LayoutConstants.screenPadding)
                            .padding(.top, LayoutConstants.spaceSM)
                            .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM)
                    }
                    .id(current)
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
        .task(id: "\(language.rawValue):\(current)") { await load() }
        .fullScreenCover(item: $bookEntry) { entry in
            LoreBookView(opening: entry.id).environment(appState)
        }
    }

    private func load() async {
        ItemLoreSource.use(owner: appState.currentCharacter?.id)
        failed = false
        page = ItemLoreSource.cached(current, language)
        do {
            page = try await ItemLoreSource.page(current, language)
        } catch {
            guard !Task.isCancelled else { return }
            failed = page == nil
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            Button {
                if path.count > 1 { path.removeLast() } else { dismiss() }
            } label: {
                Image(systemName: path.count > 1 ? "chevron.left" : "xmark")
                    .font(DarkFantasyTheme.body.bold())
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(path.count > 1 ? language("Back", "Назад") : language("Close", "Закрыть"))
            Spacer()
            Text(language("The Tale", "История"))
                .font(language.sectionFont)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            Spacer()
            Button {
                language = language.other
            } label: {
                Text(language("RU", "EN"))
                    .font(DarkFantasyTheme.body.bold())
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(language("Read in Russian", "Читать по-английски"))
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
    }

    // MARK: The parchment

    private func parchment(_ page: ItemLorePage) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
            if let item = page.item { head(item, origin: page.origin) }

            Text(page.line)
                .font(DarkFantasyTheme.tale)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                .fixedSize(horizontal: false, vertical: true)

            if let tale = page.tale {
                Text(tale)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(language("Find this thing, and it will tell you the rest.",
                              "Найди эту вещь, и она расскажет остальное."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
            }

            if let set = page.set, page.open { setStory(set) }
            if !page.book.isEmpty { bookLinks(page.book) }
            if page.open, !page.links.isEmpty || page.unfoundLinks > 0 { knowing(page) }
        }
        .padding(LayoutConstants.spaceLG)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DarkFantasyTheme.parchmentPaper, in: RoundedRectangle(cornerRadius: LayoutConstants.panelRadius))
    }

    private func head(_ item: ItemLoreCard, origin: String?) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ItemImageView(
                imageKey: item.pictureKey, imageUrl: item.imageUrl,
                placeholderIcon: item.itemType.icon
            )
            .autoLoad()
            .frame(width: 150, height: 150)
            .accessibilityHidden(true)
            Text(item.name)
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let origin {
                Text(origin)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func heading(_ english: String, _ russian: String) -> some View {
        Text(language(english, russian))
            .font(language.sectionFont)
            .foregroundStyle(DarkFantasyTheme.parchmentInk)
            .padding(.top, LayoutConstants.spaceSM)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func setStory(_ set: ItemLorePage.SetStory) -> some View {
        heading("Whose set it was", "Чей это был комплект")
        if let owner = set.owner {
            Text(owner)
                .font(DarkFantasyTheme.body.bold())
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
        }
        Text(set.tale ?? language("The rest opens with the whole set: \(set.pieces) of \(set.of) found.",
                                  "Остальное откроется с полным комплектом: найдено \(set.pieces) из \(set.of)."))
            .font(DarkFantasyTheme.body)
            .foregroundStyle(set.tale == nil ? DarkFantasyTheme.parchmentInkSoft : DarkFantasyTheme.parchmentInk)
            .lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func bookLinks(_ links: [ItemLorePage.BookLink]) -> some View {
        heading("In the Book", "В Книге")
        ForEach(links, id: \.id) { link in
            let isOpen = heroLevel >= link.level
            Button {
                bookEntry = BookEntry(id: link.id)
            } label: {
                HStack {
                    Text(isOpen ? link.title : language("Opens at level \(link.level)", "Откроется на уровне \(link.level)"))
                        .font(isOpen ? DarkFantasyTheme.body.bold() : DarkFantasyTheme.body)
                        .foregroundStyle(isOpen ? DarkFantasyTheme.parchmentInk : DarkFantasyTheme.parchmentInkSoft)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if isOpen {
                        Image(systemName: "chevron.right")
                            .font(DarkFantasyTheme.caption)
                            .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isOpen)
        }
    }

    @ViewBuilder
    private func knowing(_ page: ItemLorePage) -> some View {
        heading("Who else knows", "Кто ещё об этом знает")
        ForEach(page.links, id: \.catalogId) { item in
            Button {
                path.append(item.catalogId)
            } label: {
                HStack(spacing: LayoutConstants.spaceMS) {
                    ItemImageView(imageKey: item.pictureKey, imageUrl: item.imageUrl, placeholderIcon: item.itemType.icon)
                        .autoLoad()
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                    Text(item.name)
                        .font(DarkFantasyTheme.body.bold())
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                }
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        if page.unfoundLinks > 0 {
            Text(language("Not found yet: \(page.unfoundLinks)", "Ещё не найдено: \(page.unfoundLinks)"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
        }
    }
}
