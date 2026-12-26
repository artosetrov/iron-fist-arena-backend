import SwiftUI

// MARK: - The volumes on the shelves

/// A volume of the Library: some sections of the Book bound together, or a craft's own book.
struct LoreVolume: Identifiable {
    let id: Int
    /// On the spine; nil on a craft's book, which carries its emblem.
    let numeral: String?
    let sections: [String]
    /// The class whose page this book opens at.
    let craft: String?
    /// The spine's height on the shelf, in the stage's units.
    let height: CGFloat
    /// Width ÷ height of the painted cover.
    let coverAspect: CGFloat
    private let spine: (en: String, ru: String)
    private let title: (en: String, ru: String)
    private let line: (en: String, ru: String)

    var key: String { craft ?? String(id) }
    var spineAsset: String { "lore-spine-" + key }
    var coverAsset: String { "lore-cover-" + key }

    func spine(in language: LoreLanguage) -> String { language(spine.en, spine.ru) }
    func title(in language: LoreLanguage) -> String { language(title.en, title.ru) }
    func line(in language: LoreLanguage) -> String { language(line.en, line.ru) }

    private static func volume(_ id: Int, _ numeral: String, _ sections: [String], _ height: CGFloat, _ aspect: CGFloat,
                               _ spine: (String, String), _ title: (String, String), _ line: (String, String)) -> LoreVolume {
        LoreVolume(id: id, numeral: numeral, sections: sections, craft: nil, height: height, coverAspect: aspect,
                   spine: spine, title: title, line: line)
    }

    private static func craft(_ id: Int, _ craft: String, _ height: CGFloat, _ aspect: CGFloat,
                              _ name: (String, String)) -> LoreVolume {
        LoreVolume(id: id, numeral: nil, sections: [], craft: craft, height: height, coverAspect: aspect,
                   spine: name, title: name, line: ("", ""))
    }

    /// The upper shelf. The same volumes stand on the site (`wiki.html`, VOLS).
    static let volumes: [LoreVolume] = [
        volume(0, "I", ["foundation", "chronicle"], 154, 0.775, ("Foundation", "Основа"), ("The Foundation", "Основа"),
               ("Whose blood it is, and why nobody can leave.", "Чья это кровь и почему нельзя уйти.")),
        volume(1, "II", ["faith", "peoples", "crafts"], 130, 0.716, ("Faiths", "Вера"), ("Faiths & Peoples", "Вера и народы"),
               ("What they believe, who they were, what they do to eat.", "Во что тут верят, кем были и чем кормятся.")),
        volume(2, "III", ["city", "games"], 148, 0.715, ("The City", "Город"), ("The City", "Город"),
               ("Every building, and what it costs to walk in.", "Каждое здание и чего стоит в него войти.")),
        volume(3, "IV", ["residents"], 162, 0.755, ("Residents", "Жители"), ("Residents", "Жители"),
               ("Who lives here, and what they will not say twice.", "Кто здесь живёт и чего не скажет дважды.")),
        volume(4, "V", ["trials", "keepers"], 138, 0.816, ("Beasts", "Твари"), ("Trials & Beasts", "Испытания и твари"),
               ("What waits past the gate, and who keeps it.", "Что ждёт за воротами и кто это стережёт.")),
        volume(5, "VI", ["places"], 126, 0.728, ("Places", "Места"), ("Places", "Места"),
               ("Where the road goes. Where it stops.", "Куда ведёт дорога. И где она кончается.")),
        volume(6, "VII", ["relics", "secrets"], 152, 0.752, ("Relics", "Вещи"), ("Relics & Secrets", "Вещи и тайны"),
               ("Things that should have stayed buried.", "То, чему лучше было остаться в земле.")),
    ]

    /// The lower shelf: a book for each class, open at the page of that craft.
    static let crafts: [LoreVolume] = [
        craft(7, "warrior", 128, 0.726, ("Warrior", "Воин")),
        craft(8, "rogue", 118, 0.744, ("Rogue", "Разбойник")),
        craft(9, "mage", 132, 0.731, ("Mage", "Маг")),
        craft(10, "tank", 122, 0.779, ("Tank", "Танк")),
    ]

    static let all = volumes + crafts
}

// MARK: - What is on the table

/// The Library's state: the book, what the hero may read of it, and the volume in hand.
/// The moves themselves (a volume flies to the table, its cover opens, a leaf turns) are
/// timed here and drawn by `LoreLibraryView`.
@MainActor @Observable
final class LoreLibraryModel {
    enum Taken: Equatable {
        case volume(Int)
        case scrolls
    }

    enum Page: Hashable {
        case contents
        case entry(String)
        case scrolls
    }

    /// A section inside a volume: what can be read, and how much is under wax.
    struct Chapter: Identifiable {
        let id: String
        let name: String
        let open: [LoreEntry]
        let sealed: Int
        /// The level the next seal breaks at; nil when none is known.
        let nextLevel: Int?
    }

    // The book
    private(set) var language: LoreLanguage = .en
    private(set) var hasFailed = false
    private(set) var isSwitching = false
    private(set) var isLoaded = false
    private var books: [LoreLanguage: LoreBook] = [:]
    private var heroLevel = 1
    private var entries: [String: LoreEntry] = [:]
    private var volumeOf: [String: Int] = [:]
    private(set) var chapters: [Int: [Chapter]] = [:]
    private(set) var openIds: Set<String> = []
    private(set) var unread: Set<String> = []
    private(set) var total = 0

    // The table
    private(set) var taken: Taken?
    private(set) var page: Page = .contents
    /// The page left for the contents: they open where the reader was.
    private(set) var lastEntry: String?
    /// The volume tipped out of its row, and the one that has left it.
    private(set) var pulled: Int?
    private(set) var missing: Int?
    /// 0 on the shelf, 1 on the table.
    private(set) var flight: CGFloat = 0
    private(set) var bodyOpacity: Double = 0
    private(set) var coverAngle: Double = 0
    private(set) var coverOpacity: Double = 1
    private(set) var pageShown: Double = 0
    private(set) var leafAngle: Double = 0
    private(set) var leafOpacity: Double = 0
    /// The page can be read and touched.
    private(set) var isOpen = false
    /// A move is playing.
    private(set) var isMoving = false
    var isStill = false

    private static let turned: Double = 104

    // MARK: - The book

    func load(_ language: LoreLanguage, heroLevel: Int) async {
        self.language = language
        self.heroLevel = heroLevel
        hasFailed = false
        do {
            books[language] = try await LoreBookSource.load(language)
            sort()
            LoreRead.begin(open: openIds)
            countUnread()
            isLoaded = true
        } catch {
            hasFailed = true
        }
    }

    /// The other book is fetched first and shown after, so the open page never goes blank.
    /// False when it did not come.
    func switchLanguage() async -> Bool {
        let next = language.other
        guard isLoaded else {
            await load(next, heroLevel: heroLevel)
            return true
        }
        guard !isSwitching else { return true }
        isSwitching = true
        defer { isSwitching = false }
        if books[next] == nil {
            guard let loaded = try? await LoreBookSource.load(next) else { return false }
            books[next] = loaded
        }
        language = next
        sort()
        countUnread()
        if case .entry(let id) = page, !openIds.contains(id) { page = .contents }
        return true
    }

    private func sort() {
        guard let book = books[language] else { return }
        let known = LoreKnown.all
        let names = Dictionary(book.cats.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        entries = [:]
        openIds = []
        volumeOf = [:]
        chapters = [:]
        total = 0
        var bySection: [String: [LoreEntry]] = [:]
        for entry in book.entries {
            bySection[entry.cat, default: []].append(entry)
            guard entry.isWritten, let id = entry.id else { continue }
            entries[id] = entry
            if heroLevel >= entry.level || known.contains(id) { openIds.insert(id) }
        }
        let readable = openIds
        let canRead: (LoreEntry) -> Bool = { entry in entry.id.map { readable.contains($0) } ?? false }
        for volume in LoreVolume.volumes {
            chapters[volume.id] = volume.sections.compactMap { section -> Chapter? in
                guard let all = bySection[section], !all.isEmpty else { return nil }
                let sorted = all.sorted { $0.level < $1.level }
                let shut = sorted.filter { !canRead($0) }
                total += all.count
                for id in all.compactMap(\.id) { volumeOf[id] = volume.id }
                return Chapter(id: section, name: names[section] ?? section, open: sorted.filter(canRead),
                               sealed: shut.count, nextLevel: shut.map(\.level).filter { $0 > heroLevel }.min())
            }
        }
        for volume in LoreVolume.crafts {
            guard let craft = volume.craft, let entry = entries[craft], openIds.contains(craft) else { continue }
            chapters[volume.id] = [Chapter(id: craft, name: names["crafts"] ?? "", open: [entry], sealed: 0, nextLevel: nil)]
        }
    }

    private func countUnread() {
        unread = openIds.subtracting(LoreRead.all ?? [])
    }

    func entry(_ id: String) -> LoreEntry? { openIds.contains(id) ? entries[id] : nil }

    /// The page's title in the reader's language, open or not: a seal names the place it leads to.
    func title(of place: LorePlace) -> String {
        entries[place.entryId]?.title ?? place.plainName
    }

    func sectionName(of entry: LoreEntry) -> String {
        books[language]?.cats.first { $0.id == entry.cat }?.name ?? ""
    }

    func volume(of id: String) -> LoreVolume? { volumeOf[id].map { LoreVolume.volumes[$0] } }

    func unreadCount(in volume: LoreVolume) -> Int {
        guard volume.craft == nil else { return 0 }
        return chapters[volume.id, default: []].reduce(0) { sum, chapter in
            sum + chapter.open.filter { isUnread($0) }.count
        }
    }

    func isUnread(_ entry: LoreEntry) -> Bool {
        guard let id = entry.id else { return false }
        return unread.contains(id)
    }

    /// The pages of a volume in reading order.
    private func pages(in volume: Int) -> [String] {
        chapters[volume, default: []].flatMap(\.open).compactMap(\.id)
    }

    /// "3 / 18" at the foot of a page.
    func number(of id: String) -> (place: Int, count: Int)? {
        guard let home = volumeOf[id] else { return nil }
        let list = pages(in: home)
        return list.firstIndex(of: id).map { ($0 + 1, list.count) }
    }

    var volumeInHand: LoreVolume? {
        guard case .volume(let id) = taken else { return nil }
        return LoreVolume.all[id]
    }

    /// Back leads to the contents, not to the shelf.
    var hasContentsBehind: Bool {
        guard case .entry = page, let volume = volumeInHand else { return false }
        return volume.craft == nil
    }

    private func turned(to id: String) {
        lastEntry = id
        LoreRead.mark(id)
        unread.remove(id)
    }

    // MARK: - Taking a volume, putting it back

    func take(_ volume: LoreVolume) {
        guard taken == nil, !isMoving, isLoaded else { return }
        if let craft = volume.craft {
            guard openIds.contains(craft) else { return }
            take(.volume(volume.id), page: .entry(craft))
        } else {
            take(.volume(volume.id), page: .contents)
        }
    }

    func takeScrolls() {
        guard taken == nil, !isMoving else { return }
        take(.scrolls, page: .scrolls)
    }

    /// Asked for from elsewhere in the game: the book lies open at the page, no walk from the shelf.
    func open(at id: String) {
        guard taken == nil, !isMoving, let home = volumeOf[id] else { return }
        if openIds.contains(id) {
            page = .entry(id)
            turned(to: id)
        } else {
            page = .contents
        }
        lie(.volume(home))
    }

    private func lie(_ what: Taken) {
        taken = what
        if case .volume(let id) = what { missing = id }
        flight = 1
        bodyOpacity = 1
        coverAngle = -Self.turned
        coverOpacity = 0
        pageShown = 1
        isOpen = true
    }

    private func take(_ what: Taken, page: Page) {
        self.page = page
        lastEntry = nil
        if case .entry(let id) = page { turned(to: id) }
        guard !isStill else { return lie(what) }
        isMoving = true
        Task {
            flight = 0
            bodyOpacity = 0
            coverAngle = 0
            pageShown = 0
            taken = what
            if case .volume(let id) = what {
                coverOpacity = 1
                SFXManager.shared.play(.clothRustle)
                HapticManager.light()
                withAnimation(.easeOut(duration: 0.28)) { pulled = id }
                await pause(0.28)
                missing = id
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: MotionConstants.reward)) { flight = 1 }
                withAnimation(.easeOut(duration: 0.15)) { bodyOpacity = 1 }
                await pause(0.54)
                SFXManager.shared.play(.waxStamp)
                await pause(0.1)
                SFXManager.shared.play(.scrollUnfurl)
                withAnimation(.easeIn(duration: 0.8)) { coverAngle = -Self.turned }
                withAnimation(.easeIn(duration: 0.25).delay(0.55)) { coverOpacity = 0 }
                withAnimation(.easeOut(duration: 0.5).delay(0.15)) { pageShown = 1 }
                isOpen = true
                await pause(0.8)
            } else {
                coverOpacity = 0
                pageShown = 1
                await pause(0.05)
                SFXManager.shared.play(.scrollUnfurl)
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.55)) { flight = 1 }
                withAnimation(.easeOut(duration: 0.2)) { bodyOpacity = 1 }
                isOpen = true
                await pause(0.55)
            }
            isMoving = false
        }
    }

    func putBack() {
        guard taken != nil, !isMoving else { return }
        isOpen = false
        guard !isStill else { return reshelve() }
        isMoving = true
        Task {
            SFXManager.shared.play(.scrollUnfurl)
            if case .volume = taken {
                withAnimation(.easeOut(duration: 0.1)) { coverOpacity = 1 }
                withAnimation(.easeOut(duration: MotionConstants.reward)) { coverAngle = 0 }
                withAnimation(.easeOut(duration: 0.3)) { pageShown = 0 }
                await pause(0.6)
                SFXManager.shared.play(.waxStamp)
            }
            withAnimation(.easeIn(duration: 0.5)) { flight = 0 }
            withAnimation(.easeIn(duration: 0.2).delay(0.32)) { bodyOpacity = 0 }
            await pause(0.54)
            withAnimation(.easeOut(duration: 0.2)) { reshelve() }
            isMoving = false
        }
    }

    private func reshelve() {
        taken = nil
        missing = nil
        pulled = nil
        flight = 0
        bodyOpacity = 0
    }

    // MARK: - Turning pages

    func turn(to id: String) {
        guard isOpen, !isMoving, openIds.contains(id), page != .entry(id) else { return }
        // A ribbon leads into another volume: that is the one in hand now.
        if let home = volumeOf[id], volumeInHand?.craft == nil {
            taken = .volume(home)
            missing = home
            pulled = home
        }
        guard !isStill else {
            page = .entry(id)
            return turned(to: id)
        }
        isMoving = true
        Task {
            // The leaf on top is the page being left: a blank sheet, it turns away.
            leafAngle = 0
            leafOpacity = 1
            page = .entry(id)
            turned(to: id)
            SFXManager.shared.play(.scrollUnfurl)
            await pause(0.05)
            withAnimation(.easeIn(duration: 0.62)) { leafAngle = -Self.turned }
            withAnimation(.easeIn(duration: 0.2).delay(0.42)) { leafOpacity = 0 }
            await pause(0.64)
            isMoving = false
        }
    }

    private func turnBack(to page: Page) {
        guard !isStill else {
            self.page = page
            if case .entry(let id) = page { turned(to: id) }
            return
        }
        isMoving = true
        Task {
            leafAngle = -Self.turned
            leafOpacity = 0
            SFXManager.shared.play(.scrollUnfurl)
            await pause(0.05)
            withAnimation(.easeOut(duration: 0.55)) { leafAngle = 0 }
            withAnimation(.easeOut(duration: 0.15)) { leafOpacity = 1 }
            await pause(0.57)
            self.page = page
            if case .entry(let id) = page { turned(to: id) }
            await pause(0.05)
            withAnimation(.easeOut(duration: 0.15)) { leafOpacity = 0 }
            await pause(0.15)
            isMoving = false
        }
    }

    /// A swipe: the next page of the volume, or the one before.
    func swipe(forward: Bool) {
        guard isOpen, !isMoving, let volume = volumeInHand, volume.craft == nil else { return }
        let list = pages(in: volume.id)
        switch page {
        case .contents:
            if forward, let first = list.first { turn(to: first) }
        case .entry(let id):
            guard let index = list.firstIndex(of: id) else { return }
            if forward {
                if index + 1 < list.count { turn(to: list[index + 1]) }
            } else {
                turnBack(to: index > 0 ? .entry(list[index - 1]) : .contents)
            }
        case .scrolls:
            break
        }
    }

    /// The arrow and the plate: a page back to its contents, the contents back to the shelf.
    func goBack() {
        guard isOpen, !isMoving else { return }
        if hasContentsBehind { turnBack(to: .contents) } else { putBack() }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
