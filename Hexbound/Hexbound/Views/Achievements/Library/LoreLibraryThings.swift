import SwiftUI

// MARK: - Volume VIII: the things
//
// 2026-12-26, Art: the Library gets an eighth volume, the items. On the site every thing is
// open; here the server opens a thing when the hero has found it (`ItemLoreSource`), so the
// contents are the found ones by where they come from, and a count of the rest. The same
// answers feed The Collection and The Tale; this is their place on the shelves.
// The names of things stay as the rest of the game has them, in both languages.

struct LoreThingsContentsPage: View {
    let model: LoreLibraryModel

    private var language: GameLanguage { model.language }
    private var volume: LoreVolume { .things }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text(volume.title(in: language))
                        .font(language.titleFont)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .accessibilityAddTraits(.isHeader)
                    Text(volume.line(in: language))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, LayoutConstants.spaceXS)
                    if let things = model.things {
                        progress(things)
                        ForEach(things.groups) { group in
                            heading(group)
                            ForEach(group.items.filter(\.found)) { thing in
                                row(thing).id(thing.catalogId ?? thing.key)
                            }
                            if group.found < group.total { missing(group) }
                        }
                    } else {
                        waiting
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, LoreStage.pageFoot)
            }
            .onAppear {
                if let last = model.lastThing { reader.scrollTo(last, anchor: .center) }
            }
        }
    }

    private func progress(_ things: ItemCollection) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForgedProgressBar(fraction: things.total > 0 ? Double(things.found) / Double(things.total) : 0, height: 16)
            Text(language("\(things.found) of \(things.total)", "\(things.found) из \(things.total)"))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
        }
        .padding(.top, LayoutConstants.spaceSM)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language("\(things.found) of \(things.total) things found", "Найдено вещей: \(things.found) из \(things.total)"))
    }

    private func heading(_ group: ItemCollection.Group) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(group.title.uppercased())
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreRubric)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: LayoutConstants.spaceSM)
            Text("\(group.found) / \(group.total)")
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .accessibilityLabel(language("\(group.found) of \(group.total) found", "Найдено \(group.found) из \(group.total)"))
        }
        .padding(.top, LayoutConstants.spaceMD)
        .padding(.bottom, LayoutConstants.spaceXS)
    }

    private func row(_ thing: ItemCollection.Entry) -> some View {
        let id = thing.catalogId ?? ""
        return Button {
            model.turn(toThing: id)
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                ItemImageView(imageKey: thing.pictureKey, imageUrl: thing.imageUrl, placeholderIcon: thing.itemType.icon)
                    .autoLoad()
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(thing.name ?? "")
                        .font(DarkFantasyTheme.loreRow)
                        .foregroundStyle(id == model.lastThing ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.parchmentInk)
                    Text(LoreThingWords.kind(rarity: thing.rarity, type: thing.type, language))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                }
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .padding(.vertical, LayoutConstants.spaceXS)
            .overlay(alignment: .top) { LoreRule() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(id.isEmpty)
    }

    private func missing(_ group: ItemCollection.Group) -> some View {
        let left = group.total - group.found
        return Text(language("Not found yet: \(left).", "Ещё не найдено: \(left)."))
            .font(language.italicFont)
            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin, alignment: .leading)
            .overlay(alignment: .top) { LoreRule() }
    }

    @ViewBuilder
    private var waiting: some View {
        if model.thingsFailed {
            Text(language("The list of things did not come through.", "Список вещей не дошёл."))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .padding(.top, LayoutConstants.spaceMD)
            Button { Task { await model.loadThings() } } label: { Text(language("Try Again", "Ещё раз")) }
                .buttonStyle(.compactPrimary)
                .padding(.top, LayoutConstants.spaceSM)
        } else {
            Text(language("Counting what you have found…", "Считаю, что ты нашёл…"))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .padding(.top, LayoutConstants.spaceMD)
        }
    }
}

// MARK: - One thing

struct LoreThingPage: View {
    let model: LoreLibraryModel
    let catalogId: String
    let heroLevel: Int
    @State private var tale: ItemLorePage?
    @State private var hasFailed = false

    private var language: GameLanguage { model.language }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                if let tale {
                    written(tale)
                } else if hasFailed {
                    Text(language("This page did not come through.", "Эта страница не дошла."))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    Button { Task { await load() } } label: { Text(language("Try Again", "Ещё раз")) }
                        .buttonStyle(.compactPrimary)
                } else {
                    Text(language("The ink is still wet…", "Чернила ещё не высохли…"))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, LoreStage.pageFoot)
        }
        .task { await load() }
    }

    private func load() async {
        hasFailed = false
        tale = ItemLoreSource.cached(catalogId, language)
        do {
            tale = try await ItemLoreSource.page(catalogId, language)
        } catch {
            guard !Task.isCancelled else { return }
            hasFailed = tale == nil
        }
    }

    @ViewBuilder
    private func written(_ tale: ItemLorePage) -> some View {
        if let origin = tale.origin {
            Text(origin.uppercased())
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
        }
        if let item = tale.item {
            Text(item.name)
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            ItemImageView(imageKey: item.pictureKey, imageUrl: item.imageUrl, placeholderIcon: item.itemType.icon)
                .autoLoad()
                .frame(width: 150, height: 150)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            Text(LoreThingWords.kind(rarity: item.rarity, type: item.type, language).uppercased()
                 + " · " + language("LEVEL \(item.level)", "УРОВЕНЬ \(item.level)"))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
        }

        Text(tale.line)
            .font(language.italicFont)
            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            .fixedSize(horizontal: false, vertical: true)

        if let story = tale.tale {
            Text(LoreInk.text(story, clues: [], isFirst: true, language: language, open: []))
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(language("Find this thing, and it will tell you the rest.", "Найди эту вещь, и она расскажет остальное."))
                .font(language.textFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .fixedSize(horizontal: false, vertical: true)
        }

        if let set = tale.set, tale.open { setStory(set) }

        if let number = model.number(ofThing: catalogId), number.count > 1 {
            Text("\(number.place) / \(number.count)")
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                .frame(maxWidth: .infinity)
                .padding(.top, LayoutConstants.spaceSM)
                .accessibilityLabel(language("Thing \(number.place) of \(number.count)", "Вещь \(number.place) из \(number.count)"))
        }

        ribbons(tale)
    }

    @ViewBuilder
    private func setStory(_ set: ItemLorePage.SetStory) -> some View {
        Text(language("WHOSE SET IT WAS", "ЧЕЙ ЭТО БЫЛ КОМПЛЕКТ"))
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreRubric)
            .padding(.top, LayoutConstants.spaceSM)
            .accessibilityAddTraits(.isHeader)
        if let owner = set.owner {
            Text(owner)
                .font(language.rowFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
        }
        Text(set.tale ?? language("The rest opens with the whole set: \(set.pieces) of \(set.of) found.",
                                  "Остальное откроется с полным комплектом: найдено \(set.pieces) из \(set.of)."))
            .font(set.tale == nil ? language.italicFont : language.textFont)
            .foregroundStyle(set.tale == nil ? DarkFantasyTheme.loreInkSoft : DarkFantasyTheme.parchmentInk)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: The ribbons

    @ViewBuilder
    private func ribbons(_ tale: ItemLorePage) -> some View {
        let others = tale.open ? tale.links : []
        if !tale.book.isEmpty || !others.isEmpty || tale.unfoundLinks > 0 {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(language("FOLLOW THE RIBBON", "ПО ЛЕНТЕ"))
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(DarkFantasyTheme.loreRubric)
                ForEach(Array(tale.book.enumerated()), id: \.offset) { index, link in
                    if model.entry(link.id) != nil {
                        let home = model.volume(of: link.id)
                        LoreThingRibbon(title: link.title, font: language.rowFont, volume: home, lean: Self.leans[index % 4]) {
                            model.turn(to: link.id)
                        }
                        .accessibilityLabel(link.title + ", " + (home?.title(in: language) ?? ""))
                    } else {
                        Text(language("A page of the Book, under wax until level \(link.level).",
                                      "Страница Книги, под сургучом до уровня \(link.level)."))
                            .font(language.italicFont)
                            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                ForEach(Array(others.enumerated()), id: \.offset) { index, item in
                    LoreThingRibbon(title: item.name, font: DarkFantasyTheme.loreRow, volume: .things,
                                    lean: Self.leans[(index + tale.book.count) % 4]) {
                        model.turn(toThing: item.catalogId)
                    }
                    .accessibilityLabel(item.name + ", " + LoreVolume.things.title(in: language))
                }
                if tale.open, tale.unfoundLinks > 0 {
                    Text(language("Things that know about this one and are not found yet: \(tale.unfoundLinks).",
                                  "Вещей, которые знают об этой и ещё не найдены: \(tale.unfoundLinks)."))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, LayoutConstants.spaceSM)
        }
    }

    private static let leans: [Double] = [-1.5, 1, -0.6, 1.4]
}

/// A ribbon out of a thing's page, dyed as the volume it leads into.
private struct LoreThingRibbon: View {
    let title: String
    let font: Font
    let volume: LoreVolume?
    let lean: Double
    let action: () -> Void

    var body: some View {
        // Volume VI is bound in bone: dark ink on a pale ribbon.
        let isPale = volume?.id == 5
        Button(action: action) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(title)
                    .font(font)
                    .multilineTextAlignment(.leading)
                Text(volume?.numeral ?? "")
                    .font(DarkFantasyTheme.loreLabel)
                    .opacity(0.85)
            }
            .foregroundStyle(isPale ? DarkFantasyTheme.parchmentInk : DarkFantasyTheme.loreRibbonInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(isPale ? 0 : 0.7), radius: 1, y: 1)
            .padding(.leading, 22)
            .padding(.trailing, 40)
            .frame(minHeight: LayoutConstants.touchMin)
            .background {
                Image("lore-ribbon-\(volume?.id ?? 0)")
                    .resizable()
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 3, y: 3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .rotationEffect(.degrees(lean))
    }
}

/// "rare weapon": the kind of a thing in the reader's language.
enum LoreThingWords {
    private static let rarities: [String: String] = [
        "common": "обычная", "uncommon": "необычная", "rare": "редкая", "epic": "эпическая", "legendary": "легендарная",
    ]
    private static let types: [String: (en: String, ru: String)] = [
        "weapon": ("weapon", "оружие"), "chest": ("chestpiece", "нагрудник"), "gloves": ("gloves", "перчатки"),
        "helmet": ("helmet", "шлем"), "boots": ("boots", "сапоги"), "belt": ("belt", "пояс"), "relic": ("relic", "реликвия"),
        "legs": ("leggings", "поножи"), "amulet": ("amulet", "амулет"), "ring": ("ring", "кольцо"),
        "accessory": ("shield", "щит"), "necklace": ("necklace", "ожерелье"), "consumable": ("supply", "расходник"),
    ]

    static func kind(rarity: String, type: String, _ language: GameLanguage) -> String {
        let what = types[type].map { language($0.en, $0.ru) } ?? type
        let how = language(rarity, rarities[rarity] ?? rarity)
        return how + " · " + what
    }
}
