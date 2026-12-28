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
    /// The volume of things: its pages are not the Book's, they are what the hero has found.
    let isThings: Bool
    /// The spine's height on the shelf, in the stage's units.
    let height: CGFloat
    /// Width ÷ height of the painted cover.
    let coverAspect: CGFloat
    private let spine: (en: String, ru: String)
    private let title: (en: String, ru: String)
    private let line: (en: String, ru: String)

    var key: String { craft ?? (isThings ? "items" : String(id)) }
    var spineAsset: String { "lore-spine-" + key }
    var coverAsset: String { "lore-cover-" + key }

    func spine(in language: GameLanguage) -> String { language(spine.en, spine.ru) }
    func title(in language: GameLanguage) -> String { language(title.en, title.ru) }
    func line(in language: GameLanguage) -> String { language(line.en, line.ru) }

    private static func volume(_ id: Int, _ numeral: String, _ sections: [String], _ height: CGFloat, _ aspect: CGFloat,
                               _ spine: (String, String), _ title: (String, String), _ line: (String, String)) -> LoreVolume {
        LoreVolume(id: id, numeral: numeral, sections: sections, craft: nil, isThings: false, height: height, coverAspect: aspect,
                   spine: spine, title: title, line: line)
    }

    private static func craft(_ id: Int, _ craft: String, _ height: CGFloat, _ aspect: CGFloat,
                              _ name: (String, String)) -> LoreVolume {
        LoreVolume(id: id, numeral: nil, sections: [], craft: craft, isThings: false, height: height, coverAspect: aspect,
                   spine: name, title: name, line: ("", ""))
    }

    /// Volume VIII: every thing of the game, by where it comes from. On the site all of them
    /// are open; here the server opens a thing when the hero has found it (`ItemLoreSource`).
    static let things = LoreVolume(
        id: 7, numeral: "VIII", sections: [], craft: nil, isThings: true, height: 144, coverAspect: 0.754,
        spine: ("Spoils", "Предметы"), title: ("Spoils", "Предметы"),
        line: ("Every thing you have found, and what it did to the last one who wore it.",
               "Каждая найденная вещь и что она сделала с прошлым хозяином.")
    )

    /// Volume VI, the places: the list of the deeds beyond the wall is its first page.
    static let placesId = 5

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
        volume(4, "V", ["trials", "beasts", "keepers"], 138, 0.816, ("Beasts", "Твари"), ("Trials & Beasts", "Испытания и твари"),
               ("What waits past the gate, and who keeps it.", "Что ждёт за воротами и кто это стережёт.")),
        volume(5, "VI", ["places"], 126, 0.728, ("Places", "Места"), ("Places", "Места"),
               ("Where the road goes. Where it stops.", "Куда ведёт дорога. И где она кончается.")),
        volume(6, "VII", ["relics", "secrets"], 152, 0.752, ("Relics", "Вещи"), ("Relics & Secrets", "Вещи и тайны"),
               ("Things that should have stayed buried.", "То, чему лучше было остаться в земле.")),
        things,
    ]

    /// The lower shelf: a book for each class, open at the page of that craft.
    static let crafts: [LoreVolume] = [
        craft(8, "warrior", 128, 0.726, ("Warrior", "Воин")),
        craft(9, "rogue", 118, 0.744, ("Assassin", "Ассасин")),
        craft(10, "mage", 132, 0.731, ("Warlock", "Варлок")),
        craft(11, "tank", 122, 0.779, ("Guardian", "Страж")),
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
        /// A found thing, by its catalog id.
        case thing(String)
        /// Every place with a deed beyond the wall (`LoreDeedsPage`).
        case deeds
        case scrolls
    }

    /// The two leaves of the menu.
    enum Tab {
        case volumes
        case marks
    }

    /// A page as the menu names it.
    struct Leaf: Identifiable {
        let page: Page
        let title: String
        let volume: LoreVolume
        /// Its number in the volume; nil when it has none.
        let place: Int?
        let isThing: Bool

        var id: Page { page }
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
    private(set) var language: GameLanguage = .en
    private(set) var hasFailed = false
    private(set) var isLoaded = false
    private var book: LoreBook?
    private var heroLevel = 1
    private var entries: [String: LoreEntry] = [:]
    private var volumeOf: [String: Int] = [:]
    private(set) var chapters: [Int: [Chapter]] = [:]
    private(set) var openIds: Set<String> = []
    private(set) var unread: Set<String> = []
    private(set) var total = 0

    // The things (volume VIII)
    private(set) var things: ItemCollection?
    private(set) var thingsFailed = false
    /// The thing left for the contents.
    private(set) var lastThing: String?

    // The deeds beyond the wall
    /// The server's word on each place, by the deed's id; nil until it has given one.
    private(set) var deeds: [String: WorldDeedOffer]?
    private(set) var isAskingDeeds = false
    /// The place whose rules were opened from the list.
    private(set) var lastDeed: String?
    /// The page in hand was opened from the list: the arrow leads back to it.
    private(set) var isFromDeeds = false
    private var leavesDeeds = false

    // The table
    private(set) var taken: Taken?
    private(set) var page: Page = .contents
    /// The page the menu was opened from: the arrow leads back to it, the plate marks it.
    private(set) var pageBehind: Page?
    private(set) var tab: Tab = .volumes
    private(set) var marks: [Page] = LoreMarks.all
    /// The sheet follows a finger: whatever lies under it is not pressed.
    var isHeld = false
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
    /// A step of the rules the open page is asked to show (`LoreHowToSection`); 0 is their heading.
    var howToStep: Int?
    /// The same, asked for from outside the Book: waits until the page has its rules.
    var waitingRule: Int?

    private static let turned: Double = 104

    // MARK: - The book

    func load(_ language: GameLanguage, heroLevel: Int) async {
        self.language = language
        self.heroLevel = heroLevel
        hasFailed = false
        do {
            book = try await LoreBookSource.load(language)
            sort()
            LoreRead.begin(open: openIds)
            countUnread()
            isLoaded = true
        } catch {
            hasFailed = true
        }
        // The shelves do not wait for the things: their volume fills when the answer comes.
        Task { await loadThings() }
    }

    func loadThings() async {
        thingsFailed = false
        if let known = ItemLoreSource.cachedCollection(language) { things = known }
        do {
            things = try await ItemLoreSource.collection(language)
        } catch {
            thingsFailed = things == nil
        }
    }

    func loadDeeds(_ appState: AppState) async {
        #if DEBUG
        if LibraryPreviewView.mode != nil { return deeds = WorldPreviewView.deeds }
        #endif
        guard !isAskingDeeds else { return }
        isAskingDeeds = true
        // No answer keeps the last one: the list does not empty under the reader's eyes.
        if let offers = await DungeonService(appState: appState).worldDeeds() {
            deeds = Dictionary(offers.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        }
        isAskingDeeds = false
    }

    /// The found things in the order of the contents.
    private var foundThings: [String] {
        (things?.groups ?? []).flatMap(\.items).filter(\.found).compactMap(\.catalogId)
    }

    /// "3 / 41" at the foot of a thing's page.
    func number(ofThing id: String) -> (place: Int, count: Int)? {
        let list = foundThings
        return list.firstIndex(of: id).map { ($0 + 1, list.count) }
    }

    private func sort() {
        guard let book else { return }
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
        book?.cats.first { $0.id == entry.cat }?.name ?? ""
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

    /// A page of a volume that has contents.
    var hasContentsBehind: Bool {
        guard let volume = volumeInHand, volume.craft == nil else { return false }
        switch page {
        case .entry, .thing, .deeds: return true
        case .contents, .scrolls: return false
        }
    }

    /// The page in hand, by its place in the volume.
    var pageNumber: (place: Int, count: Int)? {
        let number: (place: Int, count: Int)?
        switch page {
        case .entry(let id): number = self.number(of: id)
        case .thing(let id): number = self.number(ofThing: id)
        case .contents, .deeds, .scrolls: number = nil
        }
        return number.flatMap { $0.count > 1 ? $0 : nil }
    }

    // MARK: - The menu of the whole Book

    func show(_ tab: Tab) {
        guard isOpen, !isMoving, !isHeld else { return }
        self.tab = tab
    }

    /// Another volume from the small shelf: its contents lie open, no walk to the big one.
    func pick(_ volume: LoreVolume) {
        guard isOpen, !isMoving, !isHeld, page == .contents, volumeInHand?.id != volume.id else { return }
        SFXManager.shared.play(.clothRustle)
        hold(volume.id)
    }

    /// The volume in hand; it is the one that is missing from the shelf.
    private func hold(_ volume: Int) {
        taken = .volume(volume)
        missing = volume
        pulled = volume
    }

    private func shelfPlace(of page: Page) -> Int? {
        switch page {
        case .entry(let id): volumeOf[id]
        case .thing: LoreVolume.things.id
        case .deeds: LoreVolume.placesId
        case .contents, .scrolls: nil
        }
    }

    /// The page's number in its volume.
    func place(of page: Page) -> Int? {
        switch page {
        case .entry(let id): number(of: id)?.place
        case .thing(let id): number(ofThing: id)?.place
        case .contents, .deeds, .scrolls: nil
        }
    }

    /// nil for a page this hero may not read: another hero of the device marked it.
    func leaf(_ page: Page) -> Leaf? {
        guard let home = shelfPlace(of: page) else { return nil }
        let volume = LoreVolume.volumes[home]
        switch page {
        case .entry(let id):
            guard let title = entry(id)?.title else { return nil }
            return Leaf(page: page, title: title, volume: volume, place: place(of: page), isThing: false)
        case .thing(let id):
            let thing = (things?.groups ?? []).flatMap(\.items).first { $0.found && $0.catalogId == id }
            guard let title = thing?.name else { return nil }
            return Leaf(page: page, title: title, volume: volume, place: place(of: page), isThing: true)
        case .deeds:
            guard WorldDeed.isAvailable else { return nil }
            return Leaf(page: page, title: LoreDeedsPage.title(in: language), volume: volume, place: nil, isThing: false)
        case .contents, .scrolls:
            return nil
        }
    }

    var markedPages: [Leaf] { marks.compactMap { leaf($0) } }
    var lastRead: Leaf? { (pageBehind ?? LoreMarks.last).flatMap { leaf($0) } }

    func isMarked(_ page: Page) -> Bool { marks.contains(page) }
    func isHere(_ page: Page) -> Bool { pageBehind == page }

    /// A fresh bookmark lies on top.
    func toggleMark(_ page: Page) {
        guard !isHeld else { return }
        if let index = marks.firstIndex(of: page) { marks.remove(at: index) } else { marks.insert(page, at: 0) }
        LoreMarks.keep(marks)
    }

    func go(to page: Page) {
        switch page {
        case .entry(let id): turn(to: id)
        case .thing(let id): turn(toThing: id)
        case .deeds: turnToDeeds()
        case .contents, .scrolls: break
        }
    }

    private func turned(to id: String) {
        lastEntry = id
        LoreMarks.last = .entry(id)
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

    /// A thing's tale asked for from its card: volume VIII lies open at it. It needs no Book.
    func open(atThing id: String) {
        guard taken == nil, !isMoving else { return }
        page = .thing(id)
        lastThing = id
        LoreMarks.last = page
        lie(.volume(LoreVolume.things.id))
    }

    /// The Collection asked for from Achievements: volume VIII lies open at its contents.
    func openThings() {
        guard taken == nil, !isMoving else { return }
        page = .contents
        lie(.volume(LoreVolume.things.id))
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
        pageBehind = nil
        tab = .volumes
        lastEntry = nil
        lastThing = nil
        lastDeed = nil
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
        pageBehind = nil
        isFromDeeds = false
        missing = nil
        pulled = nil
        flight = 0
        bodyOpacity = 0
    }

    // MARK: - Turning pages

    func turn(to id: String) {
        guard isOpen, !isMoving, !isHeld, openIds.contains(id), page != .entry(id) else { return }
        // A ribbon leads into another volume: that is the one in hand now.
        if let home = volumeOf[id], volumeInHand?.craft == nil {
            hold(home)
        }
        leaf(over: .entry(id))
    }

    /// A found thing: its page is in volume VIII, whatever volume the ribbon was in.
    func turn(toThing id: String) {
        guard isOpen, !isMoving, !isHeld, page != .thing(id), volumeInHand?.craft == nil else { return }
        hold(LoreVolume.things.id)
        leaf(over: .thing(id))
    }

    /// The list of the deeds, from the contents of its volume or from a bookmark.
    func turnToDeeds() {
        guard isOpen, !isMoving, !isHeld, page != .deeds else { return }
        hold(LoreVolume.placesId)
        leaf(over: .deeds)
    }

    /// A row of that list: the place's page, down at its rules.
    func turnToRules(of id: String, deed: String) {
        guard isOpen, !isMoving, !isHeld, openIds.contains(id) else { return }
        lastDeed = deed
        waitingRule = 0
        leavesDeeds = true
        turn(to: id)
    }

    private func land(on next: Page) {
        isFromDeeds = leavesDeeds
        leavesDeeds = false
        if next == .contents {
            if page != .contents { pageBehind = page }
            tab = .volumes
        } else {
            pageBehind = nil
        }
        page = next
        switch next {
        case .entry(let id): turned(to: id)
        case .thing(let id):
            lastThing = id
            LoreMarks.last = next
        case .deeds:
            // Its row is at the head of the contents.
            lastEntry = nil
            LoreMarks.last = next
        case .contents, .scrolls: break
        }
    }

    private func leaf(over next: Page) {
        guard !isStill else { return land(on: next) }
        isMoving = true
        Task {
            // The leaf on top is the page being left: a blank sheet, it turns away.
            leafAngle = 0
            leafOpacity = 1
            land(on: next)
            SFXManager.shared.play(.scrollUnfurl)
            await pause(0.05)
            withAnimation(.easeIn(duration: 0.62)) { leafAngle = -Self.turned }
            withAnimation(.easeIn(duration: 0.2).delay(0.42)) { leafOpacity = 0 }
            await pause(0.64)
            isMoving = false
        }
    }

    private func turnBack(to page: Page) {
        guard !isStill else { return land(on: page) }
        isMoving = true
        Task {
            leafAngle = -Self.turned
            leafOpacity = 0
            SFXManager.shared.play(.scrollUnfurl)
            await pause(0.05)
            withAnimation(.easeOut(duration: 0.55)) { leafAngle = 0 }
            withAnimation(.easeOut(duration: 0.15)) { leafOpacity = 1 }
            await pause(0.57)
            land(on: page)
            await pause(0.05)
            withAnimation(.easeOut(duration: 0.15)) { leafOpacity = 0 }
            await pause(0.15)
            isMoving = false
        }
    }

    /// The page of the volume a swipe leads to; before the first one lie the contents.
    func neighbour(forward: Bool) -> Page? {
        guard isOpen, !isMoving, let volume = volumeInHand, volume.craft == nil else { return nil }
        var list: [Page] = volume.isThings ? foundThings.map { .thing($0) } : pages(in: volume.id).map { .entry($0) }
        if volume.id == LoreVolume.placesId, WorldDeed.isAvailable { list.insert(.deeds, at: 0) }
        if page == .contents { return forward && tab == .volumes ? list.first : nil }
        guard let index = list.firstIndex(of: page) else { return nil }
        if forward { return index + 1 < list.count ? list[index + 1] : nil }
        return index > 0 ? list[index - 1] : .contents
    }

    /// The sheet leaves with the finger, and the next page lies there already.
    func flick(to next: Page, sheetIsGone: @escaping () -> Void) {
        guard isOpen, !isMoving else { return }
        SFXManager.shared.play(.scrollUnfurl)
        guard !isStill else {
            land(on: next)
            return sheetIsGone()
        }
        isMoving = true
        Task {
            await pause(0.2)
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                land(on: next)
                sheetIsGone()
            }
            isMoving = false
        }
    }

    func showContents() {
        guard isOpen, !isMoving, hasContentsBehind else { return }
        turnBack(to: .contents)
    }

    /// The arrow: a page back to the shelf, the contents back to the page they were opened from.
    func goBack() {
        guard isOpen, !isMoving else { return }
        if let pageBehind {
            if let home = shelfPlace(of: pageBehind) { hold(home) }
            leaf(over: pageBehind)
        } else if isFromDeeds {
            turnBack(to: .deeds)
        } else {
            putBack()
        }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
