import SwiftUI

// MARK: - The contents of a volume

struct LoreContentsPage: View {
    let model: LoreLibraryModel
    let volume: LoreVolume

    private var language: GameLanguage { model.language }

    var body: some View {
        let chapters = model.chapters[volume.id, default: []]
        let open = chapters.reduce(0) { $0 + $1.open.count }
        let total = chapters.reduce(open) { $0 + $1.sealed }
        ScrollViewReader { reader in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(volume.title(in: language))
                        .font(language.titleFont)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .accessibilityAddTraits(.isHeader)
                    Text(volume.line(in: language))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                        .padding(.top, LayoutConstants.spaceXS)
                    HStack(spacing: LayoutConstants.spaceSM) {
                        ForgedProgressBar(fraction: total > 0 ? Double(open) / Double(total) : 0, height: 16)
                        Text(language("\(open) of \(total)", "\(open) из \(total)"))
                            .font(DarkFantasyTheme.loreLabel)
                            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    }
                    .padding(.top, LayoutConstants.spaceSM)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(language("\(open) of \(total) pages open", "Открыто страниц: \(open) из \(total)"))

                    if volume.id == LoreVolume.placesId, WorldDeed.isAvailable { LoreDeedsLink(model: model) }

                    ForEach(chapters) { chapter in
                        Text(chapter.name.uppercased())
                            .font(DarkFantasyTheme.loreLabel)
                            .foregroundStyle(DarkFantasyTheme.loreRubric)
                            .padding(.top, LayoutConstants.spaceMD)
                            .padding(.bottom, LayoutConstants.spaceXS)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(chapter.open, id: \.id) { entry in
                            row(entry).id(entry.id ?? "")
                        }
                        if chapter.sealed > 0 { wax(chapter) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, LoreStage.pageFoot)
            }
            .onAppear {
                // Back from a page: the contents lie open where it was.
                if let last = model.lastEntry { reader.scrollTo(last, anchor: .center) }
            }
        }
    }

    private func row(_ entry: LoreEntry) -> some View {
        Button {
            if let id = entry.id { model.turn(to: id) }
        } label: {
            // A page not read yet: a blot of wet ink beside it, its title in red, candle light on the row.
            let isNew = model.isUnread(entry)
            let isHere = model.isHere(.entry(entry.id ?? ""))
            HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                if isNew {
                    Image("lore-new-ink")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.title ?? "")
                        .font(language.rowFont)
                        .foregroundStyle(isNew || entry.id == model.lastEntry ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.parchmentInk)
                    if isNew {
                        Text(language("NEW INK", "СВЕЖИЕ ЧЕРНИЛА"))
                            .font(DarkFantasyTheme.loreLabel)
                            .foregroundStyle(DarkFantasyTheme.loreRubric)
                    }
                    if isHere { LoreHereMark(language: language) }
                    Text(entry.lead ?? "")
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                }
                Spacer(minLength: 0)
                LoreRowEnd(model: model, page: .entry(entry.id ?? ""))
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin, alignment: .leading)
            .padding(.vertical, LayoutConstants.spaceXS)
            .background {
                if isNew || isHere {
                    LinearGradient(colors: [DarkFantasyTheme.loreCandle.opacity(0.45), DarkFantasyTheme.loreCandle.opacity(0)],
                                   startPoint: .leading, endPoint: .trailing)
                        .padding(.horizontal, -LayoutConstants.spaceSM)
                }
            }
            .overlay(alignment: .top) { LoreRule() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func wax(_ chapter: LoreLibraryModel.Chapter) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image("lore-seal").resizable().scaledToFit().frame(width: 40, height: 40)
                .accessibilityHidden(true)
            Text(waxLine(chapter))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, LayoutConstants.spaceXS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { LoreRule() }
        .accessibilityElement(children: .combine)
    }

    private func waxLine(_ chapter: LoreLibraryModel.Chapter) -> String {
        let count = language("Under wax: \(chapter.sealed).", "Под сургучом: \(chapter.sealed).")
        guard let level = chapter.nextLevel else { return count }
        return count + language(" The next seal breaks at level \(level).", " Следующая печать треснет на уровне \(level).")
    }
}

/// The dashed line between two rows.
struct LoreRule: View {
    var body: some View {
        Line()
            .stroke(DarkFantasyTheme.loreInkSoft.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

/// Wax, a place's name in red, a word on what a tap does.
struct LoreSealRow: View {
    let title: String
    let caption: String
    let language: GameLanguage
    var isShut = false
    var wax: CGFloat = 54

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image("lore-seal")
                .resizable()
                .scaledToFit()
                .frame(width: wax, height: wax)
                .rotationEffect(.degrees(-9))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.45), radius: 3, y: 2)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(language.rowFont)
                    .foregroundStyle(DarkFantasyTheme.loreRubric)
                Text(caption)
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if !isShut {
                Image("ui-arrow-right")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
            }
        }
        .padding(.vertical, LayoutConstants.spaceXS)
        .padding(.trailing, LayoutConstants.spaceSM)
        .background(
            DarkFantasyTheme.loreRubric.opacity(0.10),
            in: RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .stroke(DarkFantasyTheme.loreRubric.opacity(0.45), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .opacity(isShut ? 0.6 : 1)
    }
}

// MARK: - One page

private extension View {
    /// The picture gives way on a small phone (2026-12-29): the story's first lines have to be
    /// in sight under it, or nothing says that there is more below. On a big one it is `full`.
    func lorePictureHeight(_ full: CGFloat) -> some View {
        containerRelativeFrame(.vertical) { sheet, _ in
            // Left to the words: the section, the title, two lines of the lead, two of the story.
            min(full, max(120, sheet - 246))
        }
    }
}

struct LoreEntryPage: View {
    let model: LoreLibraryModel
    let entry: LoreEntry
    let heroLevel: Int
    let onTravel: (LorePlace) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var voice = LoreVoice()
    /// The rules, when the page's place has a game.
    @State private var howTo: LoreHowTo?

    private var language: GameLanguage { model.language }
    private var entryId: String { entry.id ?? "" }

    /// Entries the text points at which the hero may read; the four nearest.
    private var ribbons: [LoreEntry] {
        let ids = entry.links ?? LoreBookSource.linkedIds(entry.text ?? [])
        return ids.filter { $0 != entry.id }.compactMap { model.entry($0) }.prefix(4).map { $0 }
    }

    var body: some View {
        let home = LorePlace.of(entryId)
        let clues = LoreClue.of(entryId)
        ScrollViewReader { reader in
            ScrollView(showsIndicators: false) { page(home: home, clues: clues) }
                .onChange(of: model.howToStep) { _, step in
                    guard let step else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: MotionConstants.reward)) {
                        reader.scrollTo(LoreHowToSection.anchor(step), anchor: .top)
                    }
                    model.howToStep = nil
                }
        }
        .tint(DarkFantasyTheme.loreRubric)
        .environment(\.openURL, OpenURLAction { url in
            guard let id = LoreInk.entryId(in: url) else { return .discarded }
            model.turn(to: id)
            return .handled
        })
        .task {
            howTo = await LoreHowTo.of(entryId)
            guard howTo != nil, model.page == .entry(entryId), let step = model.waitingRule else { return }
            model.waitingRule = nil
            // The rules have to stand on the page before it can be carried down to them.
            try? await Task.sleep(for: .milliseconds(350))
            model.howToStep = step
        }
        .task { await voice.find(for: entry, in: language) }
        .onDisappear { voice.stop() }
    }

    private func page(home: LorePlace?, clues: [LoreClue]) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            Text(model.sectionName(of: entry).uppercased())
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
            Text(entry.title ?? "")
                .font(language.titleFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let recording = voice.recording { listenButton(recording) }

            if entry.hasPicture {
                LorePicture(id: entryId)
                    .frame(maxWidth: .infinity)
                    .lorePictureHeight(220)
            } else if let figure = home?.figureAsset ?? LoreArt.figure(for: entry) {
                Image(figure)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .lorePictureHeight(190)
                    .shadow(color: DarkFantasyTheme.loreInkSoft.opacity(0.45), radius: 6, y: 5)
                    .accessibilityHidden(true)
            }

            Text(entry.lead ?? "")
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .fixedSize(horizontal: false, vertical: true)

            // The place this page is about: the way there, before the story.
            if let home { seal(home, caption: goThere(home)) }
            if howTo != nil { LoreHowToLink(language: language) { model.howToStep = 0 } }

            ForEach(Array((entry.text ?? []).enumerated()), id: \.offset) { index, paragraph in
                let here = clues.filter { LoreBookSource.plain(paragraph).contains($0.words(in: language)) }
                Text(LoreInk.text(paragraph, clues: here, isFirst: index == 0, language: language, open: model.openIds))
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(here.filter { $0.place != home }) { clue in
                    seal(clue.place, caption: goThere(clue.place))
                }
            }

            if let quote = entry.quote, quote.count == 2 { quoted(quote) }

            if entry.cat == "beasts" { LoreBossSection(entryId: entryId, language: language) }

            if let howTo { LoreHowToSection(game: howTo, language: language) }

            if !ribbons.isEmpty { ribbonList }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, LoreStage.pageFoot)
    }

    // MARK: The way there

    private func goThere(_ place: LorePlace) -> String {
        if let level = place.closedUntil(heroLevel: heroLevel) {
            return language("The door opens at level \(level)", "Дверь откроется на уровне \(level)")
        }
        switch place {
        case .building: return language("Go there, it is in the city", "Туда, это в городе")
        case .spot, .dungeon, .dragon: return language("Go there, beyond the wall", "Туда, это за стеной")
        case .page: return language("Read on", "Читать дальше")
        }
    }

    @ViewBuilder
    private func seal(_ place: LorePlace, caption: String) -> some View {
        let isShut = place.closedUntil(heroLevel: heroLevel) != nil || !canRead(place)
        Button {
            SFXManager.shared.play(.waxStamp)
            HapticManager.medium()
            if case .page(let id) = place { model.turn(to: id) } else { onTravel(place) }
        } label: {
            LoreSealRow(title: model.title(of: place), caption: caption, language: language, isShut: isShut)
        }
        .buttonStyle(.plain)
        .disabled(isShut)
        .accessibilityElement(children: .combine)
    }

    private func canRead(_ place: LorePlace) -> Bool {
        guard case .page(let id) = place else { return true }
        return model.openIds.contains(id)
    }

    // MARK: The rest of the page

    private func quoted(_ quote: [String]) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            Text(language("“\(quote[0])”", "«\(quote[0])»"))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .fixedSize(horizontal: false, vertical: true)
            Text(quote[1].uppercased())
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
        }
        .padding(.leading, LayoutConstants.spaceMD)
        .overlay(alignment: .leading) {
            DarkFantasyTheme.loreRubric.frame(width: 2)
        }
        .padding(.top, LayoutConstants.spaceXS)
    }

    private var ribbonList: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            Text(language("FOLLOW THE RIBBON", "ПО ЛЕНТЕ"))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreRubric)
            ForEach(Array(ribbons.enumerated()), id: \.offset) { index, other in
                ribbon(other, lean: [-1.5, 1, -0.6, 1.4][index % 4])
            }
        }
        .padding(.top, LayoutConstants.spaceSM)
    }

    private func ribbon(_ other: LoreEntry, lean: Double) -> some View {
        let id = other.id ?? ""
        let volume = model.volume(of: id)
        // Volume VI is bound in bone: dark ink on a pale ribbon.
        let isPale = volume?.id == 5
        return Button {
            model.turn(to: id)
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(other.title ?? "")
                    .font(language.rowFont)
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
        .accessibilityLabel((other.title ?? "") + ", " + (volume?.title(in: language) ?? ""))
    }

    /// The page read aloud: start, pause, go on. Only pages that have a recording show it.
    private func listenButton(_ recording: LoreVoice.Recording) -> some View {
        let caption = switch voice.state {
        case .idle, .loading: language("Listen", "Слушать")
        case .playing: language("Pause", "Пауза")
        case .paused: language("Continue", "Дальше")
        case .failed: language("Try Again", "Ещё раз")
        }
        return HStack(spacing: LayoutConstants.spaceSM) {
            Button {
                voice.toggle()
            } label: {
                // The button's own face has no Cyrillic.
                Text(caption).font(language.rowFont)
            }
            .buttonStyle(.compactPrimary)
            .buttonLoading(voice.state == .loading)
            .accessibilityHint(language("Reads this page aloud", "Читает эту страницу вслух"))

            Text(voice.state == .failed
                 ? language("The voice did not come through.", "Голос не дошёл.")
                 : String(format: "%d:%02d", recording.seconds / 60, recording.seconds % 60))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
        }
    }
}

// MARK: - A boss's powers and drops

/// What the Book says a boss does in the fight and leaves behind, read from the
/// same list his card is drawn from.
struct LoreBossSection: View {
    let entryId: String
    let language: GameLanguage
    @Environment(AppState.self) private var appState: AppState?
    @Environment(GameDataCache.self) private var cache: GameDataCache?
    /// For a Book opened where the cache is not handed down.
    @State private var fetched: [DungeonInfo] = []

    private var boss: BossInfo? {
        let cached = cache?.dungeonList ?? []
        let served = cached.isEmpty ? fetched : cached
        return (served.isEmpty ? DungeonInfo.fallback : served)
            .flatMap(\.bosses)
            .first { LoreKnown.entryId(title: $0.name) == entryId }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            heading(language("His powers", "Что он умеет"))
            ForEach(BossPower.all) { power in
                VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                    Text(language(power.name.en, power.name.ru))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreRubric)
                    Text(language(power.text.en, power.text.ru))
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }

            let drops = boss.map { $0.trophies + [$0.randomGear].compactMap { $0 } } ?? []
            if !drops.isEmpty {
                heading(language("What he drops", "Что с него падает"))
                ForEach(drops) { loot in row(loot) }
            }
        }
        .task { await fetchDrops() }
    }

    private func heading(_ words: String) -> some View {
        Text(words.uppercased())
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreRubric)
            .padding(.top, LayoutConstants.spaceSM)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ loot: LootPreview) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            if let key = loot.resolvedImageKey, UIImage(named: key) != nil {
                Image(key)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(loot.name.tr)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text(loot.detail)
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func fetchDrops() async {
        guard let appState, cache?.dungeonList.isEmpty ?? true,
              let list = await DungeonService(appState: appState).listDungeons(), !list.isEmpty else { return }
        fetched = list
        cache?.cacheDungeonList(list)
    }
}

// MARK: - The rack of scrolls

/// No scroll can be found in the game yet, and the page says so.
struct LoreScrollsPage: View {
    let language: GameLanguage

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                Text(language("Scrolls", "Свитки"))
                    .font(language.titleFont)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .accessibilityAddTraits(.isHeader)
                Text(language("Every scroll on this rack is blank.", "Все свитки на этой стойке пустые."))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                Text(language(
                    "The ones with writing are still out there, and nobody has brought one back yet. When somebody does, it will lie here and add a page to these shelves.",
                    "Исписанные ещё где-то там, и пока никто не принёс ни одного. Когда принесут, свиток ляжет сюда и допишет страницу на этих полках."
                ))
                .font(language.textFont)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                .lineSpacing(3)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, LoreStage.pageFoot)
        }
    }
}

// MARK: - Ink

/// A paragraph of the Book as it is written on the page: a painted first letter, red links to
/// other pages, and the leads in red on a wash of candle light.
enum LoreInk {
    private static let scheme = "lore"

    static func entryId(in url: URL) -> String? {
        url.scheme == scheme ? url.host() : nil
    }

    static func text(_ raw: String, clues: [LoreClue], isFirst: Bool, language: GameLanguage, open: Set<String>) -> AttributedString {
        var result = AttributedString()
        var rest = Substring(raw)
        // `[[entry-id|words]]`: the words stay in the sentence, a sealed page is not a link.
        while let start = rest.range(of: "[["), let end = rest[start.upperBound...].range(of: "]]") {
            result += AttributedString(String(rest[..<start.lowerBound]))
            let parts = rest[start.upperBound..<end.lowerBound].split(separator: "|", maxSplits: 1)
            var words = AttributedString(String(parts.last ?? ""))
            if parts.count == 2, open.contains(String(parts[0])), let url = URL(string: "\(scheme)://\(parts[0])") {
                words.link = url
                words.foregroundColor = DarkFantasyTheme.loreRubric
                words.underlineStyle = Text.LineStyle(pattern: .solid, color: DarkFantasyTheme.loreRubric.opacity(0.6))
            }
            result += words
            rest = rest[end.upperBound...]
        }
        result += AttributedString(String(rest))
        result.font = language.textFont

        for clue in clues {
            guard let range = result.range(of: clue.words(in: language)) else { continue }
            result[range].foregroundColor = DarkFantasyTheme.loreRubric
            result[range].backgroundColor = DarkFantasyTheme.loreCandle.opacity(0.55)
        }
        if isFirst, let letter = result.characters.first, letter.isLetter {
            let range = result.startIndex..<result.index(afterCharacter: result.startIndex)
            result[range].font = language.initialFont
            result[range].foregroundColor = DarkFantasyTheme.loreRubric
        }
        return result
    }
}
