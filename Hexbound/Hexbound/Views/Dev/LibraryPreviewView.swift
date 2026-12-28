#if DEBUG
import SwiftUI

// MARK: - The Library without a server

/// Opens the Library straight from the launch for a hero of level 25 and walks it, for the
/// pictures of `.github/workflows/library-pictures.yml`:
///
///     LIBRARY_PREVIEW=1        the walk; `[tour] <name>` marks a picture
///     LIBRARY_PREVIEW=quests   the quest book on the table, walked from the first day to the end of act I
///     LIBRARY_PREVIEW=hand     the shelves only, to try it by hand
///     LIBRARY_PREVIEW=world    the same, and the seals lead out: the map and the city's houses
///
/// The text is the live one, from the site: the walk needs the internet.
struct LibraryPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["LIBRARY_PREVIEW"] }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isBookOpen = true
    @State private var model = LoreLibraryModel()
    @State private var quests = QuestBookModel()
    @State private var isReady = false
    /// The day's quests in the quest book.
    @State private var today: DailyQuestsViewModel?
    /// The circles of the hub instead of the room.
    @State private var showsCircles = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if isReady {
                if Self.mode == "world" { world } else if showsCircles { circles } else { LoreLibraryView(today: today, model: model, quests: quests) }
            }
        }
        .task {
            MockData.injectIntoAppState(appState)
            cache.cacheDungeonProgress(["training_camp": 10])
            if Self.mode == "quests" {
                today = DailyQuestsViewModel(appState: appState, cache: cache)
                setDay(claimed: 0)
            }
            isReady = true
            if Self.mode == "1" { await walk() }
            if Self.mode == "quests" { await walkQuests() }
        }
    }

    /// One to take, one to take, one under way; then as many as `claimed` are handed in.
    private func setDay(claimed: Int, chest: Bool = false) {
        func quest(_ type: String, _ title: String, _ task: String, _ have: Int, of need: Int, gold: Int, xp: Int, gems: Int, _ index: Int) -> Quest {
            let done = index < claimed
            return Quest(id: type, type: type, title: title, description: task, icon: "", target: need, progress: done ? need : have,
                         completed: done || have >= need, rewardClaimed: done, rewardGold: gold, rewardXp: xp, rewardGems: gems)
        }
        let day = [
            quest("pvp_wins", "Warrior", "Win 3 PvP battles", 3, of: 3, gold: 300, xp: 150, gems: 0, 0),
            quest("dungeons_complete", "Dungeon Crawler", "Complete a dungeon", 1, of: 1, gold: 250, xp: 200, gems: 0, 1),
            quest("gold_mine_collect", "Gold Miner", "Collect from the gold mine 2 times", 1, of: 2, gold: 1100, xp: 100, gems: 2, 2)
        ]
        today?.quests = day
        today?.bonusClaimedToday = chest
        appState.cachedTypedQuests = day
    }

    private var circles: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            QuestMedallionIcon(progress: 3, target: 3, isCompleted: true) {}
            QuestMedallionIcon(progress: 1, target: 3, isCompleted: false) {}
            HudCommonCircles()
        }
    }

    private var world: some View {
        @Bindable var state = appState
        return NavigationStack(path: $state.mainPath) {
            Button("The Book") { isBookOpen = true }
                .buttonStyle(.secondary)
                .padding(LayoutConstants.screenPadding)
                .navigationDestination(for: AppRoute.self) { MainRouterView.destination(for: $0) }
                .fullScreenCover(isPresented: $isBookOpen) {
                    LoreLibraryView().environment(appState).environment(cache)
                }
        }
    }

    private func walk() async {
        for _ in 0..<60 where !model.isLoaded { try? await Task.sleep(for: .seconds(1)) }
        guard model.isLoaded else { return say("broken") }
        await stop("shelves")
        model.take(LoreVolume.volumes[0])
        try? await Task.sleep(for: .milliseconds(700))
        say("cover")
        await photographed()
        await stop("contents")
        model.turn(to: "the-right-hand")
        await stop("the right hand")
        model.showContents()
        await stop("contents again")
        // The menu of the whole Book: another volume, the marks, and back to the page.
        model.pick(LoreVolume.volumes[2])
        await stop("the city from the small shelf")
        if !model.isMarked(.entry("the-right-hand")) { model.toggleMark(.entry("the-right-hand")) }
        model.show(.marks)
        await stop("bookmarks")
        model.goBack()
        try? await Task.sleep(for: .seconds(2))
        model.showContents()
        try? await Task.sleep(for: .seconds(2))
        // A place with a game: the rules under the story.
        for (page, steps) in [("cracked-shore", [0, 2]), ("standing-stones", [2, 4]), ("arena", [1, 3])] {
            model.turn(to: page)
            await stop(page)
            for step in steps {
                model.howToStep = step
                await stop("\(page) \(step)")
            }
        }
        // The list of the deeds: from its row in the contents, down to a place's rules and back.
        model.showContents()
        try? await Task.sleep(for: .seconds(2))
        model.pick(LoreVolume.volumes[LoreVolume.placesId])
        await stop("the places")
        model.turnToDeeds()
        await stop("the deeds")
        model.turnToRules(of: "pine-trail", deed: "pines")
        await stop("the rules from the deeds")
        model.goBack()
        await stop("the deeds again")
        // The arrow on a page: straight to the shelves.
        model.goBack()
        await stop("shelves again")
        model.take(LoreVolume.crafts[3])
        await stop("a craft")
        model.goBack()
        try? await Task.sleep(for: .seconds(2))
        model.takeScrolls()
        await stop("scrolls")
        say("end")
    }

    // MARK: The quest book

    /// The story as the server would tell it with so many quests behind the hero.
    private func stand(_ done: Int, level: Int, have: Int = 0, need: Int = 1) {
        appState.currentCharacter?.level = level
        let pages = QuestPage.all
        let now = done < pages.count ? pages[done] : nil
        StoryStore.shared.pretend(StoryProgress(
            done: pages.prefix(done).map(\.id),
            current: now.map { .init(id: $0.id, act: $0.act, level: level, open: true, have: have, need: need) },
            acts: [1, 4, 10, 30, 42, 50].enumerated().map { act, at in
                .init(act: act, level: at, quests: pages.filter { $0.act == act }.count)
            },
            heard: []
        ), for: appState.currentCharacter)
    }

    private func walkQuests() async {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("story.") { defaults.removeObject(forKey: key) }
        defaults.set(GameLanguage.ru.rawValue, forKey: GameLanguage.storageKey)
        stand(0, level: 1)
        await stop("table")
        quests.told = QuestThing.all[2]
        await stop("a jar speaks")
        quests.open()
        await stop("card of the prologue")
        quests.dismissCard()
        await stop("first sheet")
        quests.turn(to: .today)
        await stop("today, two to take")
        setDay(claimed: 3)
        await stop("today, the chest is ready")
        setDay(claimed: 3, chest: true)
        await stop("today, all paid")
        setDay(claimed: 1)
        quests.close()
        try? await Task.sleep(for: .seconds(1))

        // Two quests done since the book was last open, and Gretta has given her errand.
        FaceDoorStore.shared.pretend(.knotSlain, for: appState.currentCharacter)
        stand(9, level: 5, have: 1, need: 2)
        await stop("table with news")
        for id in QuestPage.all.prefix(8).map(\.id) { StoryRead(heroId: appState.currentCharacter?.id ?? "").write(end: id) }
        quests.show(card: 1)
        await stop("card of act one")
        quests.dismissCard()
        quests.open()
        try? await Task.sleep(for: .seconds(7))
        await stop("the outcome under wax")
        quests.turnOver()
        await stop("a sheet with two seals")
        quests.turn(to: .contents)
        await stop("contents")
        quests.turn(to: .door)
        await stop("the door")
        quests.turn(to: .finds)
        await stop("finds")
        quests.close()
        try? await Task.sleep(for: .seconds(1))

        stand(15, level: 9)
        for id in QuestPage.all.prefix(15).map(\.id) { StoryRead(heroId: appState.currentCharacter?.id ?? "").write(end: id) }
        quests.open()
        await stop("Bragg is down")
        quests.turnOver()
        try? await Task.sleep(for: .seconds(2))
        await stop("the well")
        for _ in 0..<20 where quests.card == nil { try? await Task.sleep(for: .milliseconds(500)) }
        await stop("card of act two")
        quests.dismissCard()
        await stop("under wax")
        for act in 3...5 {
            quests.show(card: act)
            await stop("card \(act)")
            quests.dismissCard()
            try? await Task.sleep(for: .seconds(1))
        }
        defaults.set(GameLanguage.en.rawValue, forKey: GameLanguage.storageKey)
        quests.turn(to: .contents)
        await stop("contents in English")
        quests.turn(to: .quest("the_backed"))
        await stop("a sheet in English")
        quests.show(card: 3)
        await stop("a card in English")
        quests.dismissCard()
        try? await Task.sleep(for: .seconds(1))
        quests.turn(to: .today)
        await stop("today in English")
        showsCircles = true
        await stop("the circles")
        say("end")
    }

    private static var ackPath: String? { ProcessInfo.processInfo.environment["TOUR_ACK"] }
    /// How many pictures the walk has asked for.
    private static var pictures = 0

    private func stop(_ name: String) async {
        try? await Task.sleep(for: .seconds(3))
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
