import SwiftUI

// MARK: - The Book (lore)
//
// The same book the site shows at hexboundapp.com/wiki, read inside the game.
// It loads the site's `book-full.json` (`book-full-ru.json` in Russian), which carries
// the text of every entry with the level that opens it. The rest of the game is in
// English; the Book has its own language, switched on its screen. The gate is here: an entry opens when the hero's level
// reaches the entry's level. Pictures come from the site too, and only the entries
// marked `pic` have one.
//
// Opened from the Achievements screen (the chronicler's hall). The text of sealed
// entries does reach the device, so this gate hides, it does not protect. When the
// game server starts serving the book per hero, only `LoreBookSource` changes.

/// The language of the Book. The first time it follows the phone, then the reader's choice.
enum LoreLanguage: String {
    case en, ru

    static let storageKey = "lore.language"

    static var ofPhone: LoreLanguage {
        Locale.preferredLanguages.first?.hasPrefix("ru") == true ? .ru : .en
    }

    var other: LoreLanguage { self == .en ? .ru : .en }

    var titleFont: Font { self == .en ? DarkFantasyTheme.title : DarkFantasyTheme.titleCyrillic }
    var sectionFont: Font { self == .en ? DarkFantasyTheme.section : DarkFantasyTheme.sectionCyrillic }

    /// The words of the screen itself.
    func callAsFunction(_ english: String, _ russian: String) -> String {
        self == .en ? english : russian
    }
}

struct LoreBook: Decodable {
    let cats: [LoreCategory]
    let entries: [LoreEntry]
}

struct LoreCategory: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let intro: String
}

struct LoreEntry: Decodable, Hashable {
    let id: String?
    let cat: String
    let level: Int
    let title: String?
    let lead: String?
    let text: [String]?
    let quote: [String]?
    /// Whether the site has a picture for this entry. The older file had no such field and a picture for every entry.
    let pic: Bool?
    /// The entries it points at, when the links are not marked in the text.
    let links: [String]?

    /// An entry whose text was sent.
    var isWritten: Bool { id != nil && title != nil }
    var hasPicture: Bool { pic ?? true }

    /// The reader may open it: the text is there, and the hero has reached the entry's level
    /// or has come by it in the world (stood at the place, heard it from a resident).
    func isOpen(atLevel heroLevel: Int) -> Bool {
        guard isWritten, let id else { return false }
        return heroLevel >= level || LoreKnown.all.contains(id)
    }
}

/// Entries the hero came by in the world. Kept on the device.
enum LoreKnown {
    private static let key = "lore.known"

    static var all: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    static func learn(_ id: String) {
        var known = all
        guard known.insert(id).inserted else { return }
        UserDefaults.standard.set(known.sorted(), forKey: key)
    }

    /// The Book's id of the entry with this English title: "The Giant's Sword" is `the-giants-sword`.
    static func entryId(title: String) -> String {
        let plain = title.lowercased()
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\u{2019}", with: "")
        let parts = plain.split(whereSeparator: { !($0.isASCII && ($0.isLetter || $0.isNumber)) })
        return parts.joined(separator: "-")
    }
}

/// A place in the Book to open it at.
struct LoreLink: Identifiable {
    let id: String
}

enum LoreBookSource {
    private static let base = "https://www.hexboundapp.com/assets/v3/wiki"

    static func pictureURL(_ id: String) -> URL? {
        URL(string: "\(base)/e/\(id).webp")
    }

    static func load(_ language: LoreLanguage) async throws -> LoreBook {
        if language == .ru { return try await load(file: "book-full-ru.json") }
        // The first-level file is the fallback while the full one is not on the site.
        do {
            return try await load(file: "book-full.json")
        } catch {
            return try await load(file: "book.json")
        }
    }

    private static func load(file: String) async throws -> LoreBook {
        guard let url = URL(string: "\(base)/\(file)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        // The site caches /assets for a year; the book changes, so always ask the server.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(LoreBook.self, from: data)
    }

    /// Text links are written `[[entry-id|words]]`. The words stay in the sentence.
    static func plain(_ text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "\\[\\[[^|\\]]+\\|([^\\]]+)\\]\\]") else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: "$1")
    }

    /// The ids of the entries a text points at, in order, without repeats.
    static func linkedIds(_ texts: [String]) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "\\[\\[([^|\\]]+)\\|") else { return [] }
        var ids: [String] = []
        for text in texts {
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard let r = Range(match.range(at: 1), in: text) else { continue }
                let id = String(text[r])
                if !ids.contains(id) { ids.append(id) }
            }
        }
        return ids
    }
}

// MARK: - The book: sections and their entries

struct LoreBookView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @AppStorage(LoreLanguage.storageKey) private var language: LoreLanguage = .ofPhone
    /// The books already loaded: switching back does not wait.
    @State private var books: [LoreLanguage: LoreBook] = [:]
    @State private var failed = false
    @State private var isSwitching = false
    @State private var selectedCategory = 0
    @State private var path: [LoreEntry] = []
    /// The entry to open at, by its id; the sections otherwise. Used once.
    @State private var opening: String?

    init(opening: String? = nil) {
        _opening = State(initialValue: opening)
    }

    private var book: LoreBook? { books[language] }
    private var heroLevel: Int { appState.currentCharacter?.level ?? 1 }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                ScreenBackdrop(image: "bg-hall-of-champions", scrim: .text)
                content
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(DarkFantasyTheme.body.bold())
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(language("Close the book", "Закрыть книгу"))
                }
                ToolbarItem(placement: .principal) {
                    Text(language("The Book", "Книга"))
                        .font(language.sectionFont)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
                ToolbarItem(placement: .navigationBarTrailing) { languageButton }
            }
            .navigationDestination(for: LoreEntry.self) { entry in
                if let book {
                    LoreEntryView(entry: entry, book: book, heroLevel: heroLevel, language: language)
                        // Another language is another page: its own voice, from the top.
                        .id(entry)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) { languageButton }
                        }
                }
            }
        }
        .tint(DarkFantasyTheme.goldBright)
        .task { await load() }
    }

    /// Names the language it switches to.
    private var languageButton: some View {
        Button {
            Task { await switchLanguage() }
        } label: {
            Text(language("RU", "EN"))
                .font(DarkFantasyTheme.body.bold())
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .opacity(isSwitching ? 0.4 : 1)
                .frame(width: 44, height: 44)
        }
        .disabled(isSwitching)
        .accessibilityLabel(language("Read in Russian", "Читать по-английски"))
    }

    private func load() async {
        failed = false
        do {
            let loaded = try await LoreBookSource.load(language)
            books[language] = loaded
            // Asked to open at an entry: show its section and the entry, if the hero may read it.
            if let opening, let entry = loaded.entries.first(where: { $0.id == opening }) {
                if let index = loaded.cats.firstIndex(where: { $0.id == entry.cat }) { selectedCategory = index }
                if entry.isOpen(atLevel: heroLevel) { path = [entry] }
            }
            opening = nil
        } catch {
            failed = true
        }
    }

    /// The other book is fetched first and shown after, so the open page never goes blank.
    private func switchLanguage() async {
        let next = language.other
        guard book != nil else {
            // Nothing is open yet: ask for the other book the usual way.
            language = next
            await load()
            return
        }
        isSwitching = true
        defer { isSwitching = false }
        if books[next] == nil {
            guard let loaded = try? await LoreBookSource.load(next) else {
                appState.showToast(language("The other book did not open", "Вторая книга не открылась"), type: .error)
                return
            }
            books[next] = loaded
        }
        guard let shown = books[next] else { return }
        language = next
        path = path.compactMap { page in shown.entries.first { $0.id == page.id } }
    }

    @ViewBuilder
    private var content: some View {
        if let book, !book.cats.isEmpty {
            let category = book.cats[min(selectedCategory, book.cats.count - 1)]
            let entries = book.entries
                .filter { $0.cat == category.id }
                .sorted { $0.level < $1.level }
            let open = entries.filter { $0.isOpen(atLevel: heroLevel) }.count

            VStack(spacing: 0) {
                sectionChips(book)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                        Text(language("\(open) of \(entries.count) open", "Открыто \(open) из \(entries.count)"))
                            .font(DarkFantasyTheme.caption)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                        Text(category.intro)
                            .font(DarkFantasyTheme.tale)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, LayoutConstants.spaceXS)

                        ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                            if entry.isOpen(atLevel: heroLevel) {
                                NavigationLink(value: entry) { writtenRow(entry) }
                                    .buttonStyle(.plain)
                            } else {
                                sealedRow(entry)
                            }
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.top, LayoutConstants.spaceSM)
                    .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM)
                }
            }
        } else if failed {
            VStack(spacing: LayoutConstants.spaceMD) {
                Text(language("The book would not open.", "Книга не открылась."))
                    .font(language.sectionFont)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(language("Check the connection and try again.", "Проверь связь и попробуй ещё раз."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Button {
                    Task { await load() }
                } label: {
                    Text(language("Try Again", "Ещё раз"))
                        .font(DarkFantasyTheme.body.bold())
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                        .padding(.horizontal, LayoutConstants.spaceLG)
                        .frame(minHeight: 44)
                        .background(DarkFantasyTheme.gold, in: RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
                }
            }
            .padding(LayoutConstants.screenPadding)
        } else {
            ProgressView()
                .tint(DarkFantasyTheme.goldBright)
        }
    }

    private func sectionChips(_ book: LoreBook) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LayoutConstants.spaceSM) {
                ForEach(Array(book.cats.enumerated()), id: \.element.id) { index, category in
                    let isSelected = index == selectedCategory
                    Button {
                        selectedCategory = index
                    } label: {
                        Text(category.name)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(isSelected ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textSecondary)
                            .padding(.horizontal, LayoutConstants.spaceMD)
                            .frame(minHeight: 44)
                            .background(
                                isSelected ? DarkFantasyTheme.gold : DarkFantasyTheme.bgSecondary,
                                in: RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                    .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceSM)
        }
    }

    private func writtenRow(_ entry: LoreEntry) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
            if entry.hasPicture {
                LorePicture(id: entry.id ?? "")
                    .frame(width: 72, height: 72)
                    .background(DarkFantasyTheme.parchmentPaper, in: RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
            }

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(entry.title ?? "")
                    .font(language.sectionFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .multilineTextAlignment(.leading)
                Text(entry.lead ?? "")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .padding(LayoutConstants.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DarkFantasyTheme.bgSecondary.opacity(0.94), in: RoundedRectangle(cornerRadius: LayoutConstants.panelRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                .stroke(DarkFantasyTheme.borderOrnament.opacity(0.5), lineWidth: 1)
        )
        .contentShape(Rectangle())
    }

    private func sealedRow(_ entry: LoreEntry) -> some View {
        // Reached but not open: the level is there and the text is not.
        let reached = heroLevel >= entry.level
        return HStack(spacing: LayoutConstants.spaceMD) {
            Image("icon-padlock")
                .resizable().scaledToFit()
                .frame(width: 40, height: 40)
                .opacity(reached ? 0.5 : 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(reached ? language("Opened", "Открыто") : language("Sealed", "Под печатью"))
                    .font(DarkFantasyTheme.body.bold())
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(reached
                     ? language("This page is still being written.", "Эту страницу ещё пишут.")
                     : language("Opens at level \(entry.level).", "Откроется на уровне \(entry.level)."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(LayoutConstants.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DarkFantasyTheme.bgAbyss.opacity(0.8), in: RoundedRectangle(cornerRadius: LayoutConstants.panelRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                .stroke(DarkFantasyTheme.borderSubtle, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A picture from the site

private struct LorePicture: View {
    let id: String

    var body: some View {
        AsyncImage(url: LoreBookSource.pictureURL(id)) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - One page

struct LoreEntryView: View {
    let entry: LoreEntry
    let book: LoreBook
    let heroLevel: Int
    let language: LoreLanguage
    @State private var voice = LoreVoice()

    /// Linked entries the hero may already read; sealed ones are left out, title and all.
    private var related: [LoreEntry] {
        let ids = entry.links ?? LoreBookSource.linkedIds(entry.text ?? [])
        return ids.compactMap { id in book.entries.first { $0.id == id && $0.isOpen(atLevel: heroLevel) } }
    }

    var body: some View {
        ZStack {
            ScreenBackdrop(image: "bg-hall-of-champions", scrim: .text)

            ScrollView {
                VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
                    Text(entry.title ?? "")
                        .font(language.titleFont)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .fixedSize(horizontal: false, vertical: true)

                    if let recording = voice.recording {
                        listenButton(recording)
                    }

                    if entry.hasPicture {
                        LorePicture(id: entry.id ?? "")
                            .frame(maxWidth: .infinity)
                            .frame(height: 260)
                    }

                    Text(entry.lead ?? "")
                        .font(DarkFantasyTheme.tale)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(Array((entry.text ?? []).enumerated()), id: \.offset) { _, paragraph in
                        Text(LoreBookSource.plain(paragraph))
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.parchmentInk)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let quote = entry.quote, quote.count == 2 {
                        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                            Text(language("“\(quote[0])”", "«\(quote[0])»"))
                                .font(DarkFantasyTheme.tale)
                                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(quote[1].uppercased())
                                .font(DarkFantasyTheme.caption)
                                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                        }
                        .padding(LayoutConstants.spaceMD)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(DarkFantasyTheme.parchmentInkSoft.opacity(0.12), in: RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                    }

                    if !related.isEmpty {
                        Text(language("See also", "Смотри также"))
                            .font(DarkFantasyTheme.caption)
                            .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                            .padding(.top, LayoutConstants.spaceSM)
                        ForEach(Array(related.enumerated()), id: \.offset) { _, other in
                            NavigationLink(value: other) {
                                HStack {
                                    Text(other.title ?? "")
                                        .font(DarkFantasyTheme.body.bold())
                                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(DarkFantasyTheme.caption)
                                        .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(LayoutConstants.spaceLG)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DarkFantasyTheme.parchmentPaper, in: RoundedRectangle(cornerRadius: LayoutConstants.panelRadius))
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task { await voice.find(for: entry, in: language) }
        .onDisappear { voice.stop() }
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
                Text(caption)
            }
            .buttonStyle(.compactPrimary)
            .buttonLoading(voice.state == .loading)
            .accessibilityHint(language("Reads this page aloud", "Читает эту страницу вслух"))

            Text(voice.state == .failed
                 ? language("The voice did not come through.", "Голос не дошёл.")
                 : String(format: "%d:%02d", recording.seconds / 60, recording.seconds % 60))
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
        }
    }
}
