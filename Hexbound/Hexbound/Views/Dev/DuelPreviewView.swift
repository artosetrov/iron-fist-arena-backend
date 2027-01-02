#if DEBUG
import SwiftUI

// MARK: - The dice duel without a server

/// Opens the dice duel straight from the launch on a roll made up here and stops at
/// the round's choice window, for the pictures of `.github/workflows/duel-pictures.yml`:
///
///     DUEL_PREVIEW=open,broken,empty,crowd,boss
///
/// `guards-one`, `guards-two`: Stance's crystal falls into its socket (then into a full row),
/// and every class's shield: a block, then a blow that breaks it, a block again (head, body, legs).
/// Yours strikes and guards in his own things, theirs has a weapon and is bare: a man, then a mage's bolt and a woman.
/// `spirits-one`, `spirits-two`: all 36 runes, each in the blow it is made for: the warrior's and
/// the guardian's, then the warlock's and the assassin's.
/// `shouts`: what heroes shout (`HeroShouter`), in both languages: a crit and a guard that held, the widest
/// lines of both, the loser's last words on his card; then a blow with its shout and the end with last
/// words, on the film.
/// `victory`, `victory-boss`: the end of a won fight, the emblem with its numbers.
/// `hud`: the widget and the circles over the city and the open world.
/// `hero`: the hero's screen, wounded, with better things in the bag; then one slot
/// picked; then what a thing gave; then the same from the map, whole.
/// `bag`, the same way: the bag as a grid. Things of every size and rarity on the board;
/// a full bag with one at the feet; the "No Room" window with a row to buy, then with
/// a repack; the grid under the hero on his own screen.
/// `rival`: other players' profiles, four of them.
/// `curtains`: every race's curtain, closed, one after another.
/// `gate`, last in the list: ENTER at the gate, the rift, the city gate, the hub.
/// `roster`, instead of `gate`: the gate's shelf of heroes, each piece chosen in turn,
/// then all five of them; nobody enters.
/// `forge`, without the duel's scenes: the Hero Forge, the card with the hero over its rail and
/// the medals under it on Origin and Class, the card's back with every number, the Name step.
/// `stamina-refill`: what the day's next refill costs, the last one, and too few gems.
/// `stat-points`, without the duel's scenes: the stat points for gems, the page and its question.
/// `look-purchase`, the same way: the question before a look (gems, gold), a frame and a hall is bought.
/// `nest-drop`, the same way: a dice nest out of a boss, at its last beat; then on the
/// boss's own page and on a rival's.
/// `finger-drop`, the same way: a finger of the hand out of a boss, the fifth one, his page.
/// `bind`, the same way: a guest's gift for an account, its last days, the wall, the reward.
/// `hooks`, the same way: won duels with the streak's line, the session, levels with "Spend Points",
/// the hero on his Status tab, the tribute with the second day's gift.
/// `coffin`, the same way: the rival's coffin on the card, moment by moment, then the
/// emblem with the crowd that carries it.
/// `defeat`, the same way: the emblem of a lost fight, moment by moment: the arms coming down,
/// the coffin's walls and its lid, then three moments at full size, and the still one of
/// Reduce Motion for a fight he left. `defeat-live`: the same inside the duel's own end, its
/// clock held at eight seconds in turn; the fourth is a fight he left.
/// `loss`, the same way: a duel lost by a hair with its free rematch, then without; levels 2, 4, 5, 6 and 11.
/// `runes`, `runes-great`, `runes-window`: every die on the table shows a face with a rune in it.
/// `dice`, the same way: the hero's Dice tab, a rune set on a face, the Book open at the runes.
/// `rune-lesson`, the same way: the first rune's lesson, step by step, then its last step in Russian.
/// `title`, the same way: the title screen and every page of its sheet, the bind card's faces.
/// `purse`, the same way: every screen that shows what the hero has, with a small purse and a full one.
/// `icons`, the same way: every icon of `GameIcon.painted` small and large, then the screens that say what went wrong.
/// `owners`, the same way: the bot's eye on the arena's cards, the duel's, the ladder, STATS and a profile.
/// `bosses`, the same way: the check on the beaten, in the row of the map's card and on the dungeon's page.
/// `support`, the same way: the letter to support for a guest, for a player with an account, over the sign-in pages.
/// `purse-low`, the same way: stamina running out in the tavern and on the hub, then the shop's purse.
/// `live`, the same way: a live duel. The call on the hub (a friend's, a challenge, an
/// answer to mine), the wait at the curtain (called out, and at my own table), the
/// rival ready before me.
/// `scrolls`, the same way: a conversation with the fights the two had between the letters, day by day;
/// then the widest numbers, then a thread of fights alone.
/// `title-scene`: only the scene, its moments and the plates over it.
/// Every frame that came late goes to the console as `[gap] <seconds since ENTER> <ms>`.
/// open = everything can be pressed; broken = both guards broken, then the clock's
/// last seconds; empty = no Focus, so no window; crowd = the stands beside the table: a crit,
/// the greens, a block, the end; boss = two blows and a potion.
/// FIGHT and Reroll need the server and fail here. `[tour] <name>` marks a picture.
struct DuelPreviewView: View {
    static var scenes: [String] {
        (ProcessInfo.processInfo.environment["DUEL_PREVIEW"] ?? "").split(separator: ",").map(String.init)
    }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DiceBattleViewModel?
    @State private var scene = ""
    @State private var curtain: CharacterOrigin?
    @State private var ending: DuelFinaleOverlay?
    @State private var rival: String?
    @State private var nestDrop: DiceNestWon?
    @State private var boneDrop: FingerWon?
    @State private var lair: DungeonInfo?
    @State private var hud: HeroPlace?
    @State private var heroScreen: (step: Int, view: HeroDetailView)?
    @State private var bagPage: (step: Int, vm: InventoryViewModel)?
    @State private var statPoints: Bool?
    @State private var asked: Int?
    @State private var bindScreen: String?
    @State private var lossScreen: String?
    @State private var hook: String?
    @State private var coffinPage: Int?
    @State private var coffinEmblem: VictoryEmblemArt?
    @State private var defeatPage: Int?
    @State private var defeatEmblem: DefeatEmblemArt?
    @State private var diceTab: DiceTabViewModel?
    @State private var diceRules = false
    @State private var title: TitlePose?
    @State private var iconPage: Int?
    @State private var ownerPage: Int?
    @State private var supportPage: Int?
    @State private var bookPage: String?
    @State private var bossMarks: Int?
    @State private var purse: (name: String, route: AppRoute)?
    @State private var letters: (page: Int, model: GuildHallViewModel)?
    @State private var forge: ForgeStop?
    /// A white screen for a moment: `film_frames.py` sets its clock by it.
    @State private var isWhite = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let vm {
                DiceBattleView(vm: vm).id(scene)
            }
            if let ending { ending }
            if let rival { NavigationStack { CharacterProfileView(characterId: rival, characterName: rival) }.id(rival) }
            if let nestDrop { NestDropView(nest: nestDrop, characterClass: .warrior) { _ in } }
            if let boneDrop { FingerDropView(won: boneDrop) {}.id(boneDrop.boss) }
            if let lair { DungeonInfoSheet(dungeon: lair, opensLair: 1).defaultScrollAnchor(.bottom) }
            if hud == .city { NavigationStack { HubView() } }
            if hud == .map { NavigationStack { OpenWorldView() } }
            if let heroScreen { NavigationStack { heroScreen.view }.id(heroScreen.step) }
            if let bagPage { bagScreen(bagPage.vm).id(bagPage.step) }
            if let asked {
                NavigationStack { AppearanceEditorDetailView(asksFor: Self.questions[asked].1) }.id(asked)
            }
            if let asks = statPoints {
                NavigationStack { BuyStatPointsView(asksAtOnce: asks) }.id(asks)
            }
            if diceRules {
                LoreLibraryView(opening: "arena", openingRule: LoreHowTo.runesStep)
            } else if let diceTab {
                ScrollView { DiceTabView(vm: diceTab).padding(.vertical, LayoutConstants.spaceMD) }
                RunePickerHost(vm: diceTab)
            }
            if let bindScreen {
                NavigationStack {
                    if bindScreen == "bind hero strip" { HeroDetailView() } else { UpgradeGuestView() }
                }
                .id(bindScreen)
            }
            if let lossScreen {
                if lossScreen.hasPrefix("level") {
                    LevelUpModalView().id(lossScreen)
                } else {
                    NavigationStack { CombatResultDetailView() }.id(lossScreen)
                }
            }
            if let hook { hookScreen(hook).id(hook) }
            if let coffinPage { coffinScreen(coffinPage).id(coffinPage) }
            if let defeatPage { defeatScreen(defeatPage).id(defeatPage) }
            if let iconPage { iconScreen(iconPage).id(iconPage) }
            if let ownerPage { ownerScreen(ownerPage).id(ownerPage) }
            if let supportPage { supportScreen(supportPage).id(supportPage) }
            if let bossMarks { bossMarksScreen(bossMarks).id(bossMarks) }
            if let bookPage { LoreLibraryView(opening: bookPage).id(bookPage) }
            if let purse { NavigationStack { MainRouterView.destination(for: purse.route) }.id(purse.name) }
            if let letters { NavigationStack { GuildHallDetailView(isStill: true, vm: letters.model) }.id(letters.page) }
            if let forge {
                NavigationStack { OnboardingDetailView(vm: Self.forgeModel(forge), sheetUp: forge.sheetUp) }.id(forge.name)
            }
            if let title { titleScreen(title).id(title.name) }
            if let curtain {
                DuelDrapes(race: curtain, isOpen: false).ignoresSafeArea()
            }
            if isWhite { Color.white.ignoresSafeArea() }
        }
        .task {
            MockData.injectIntoAppState(appState)
            if Self.scenes.contains("finger-drop") {
                for (name, won) in [
                    ("finger drop", FingerWon(finger: .middle, boss: "Mycora, the Overgrowth", bones: [0, 1, 1, 0, 0])),
                    ("finger drop, the fifth", FingerWon(finger: .thumb, boss: "Nyxul, the Whispering Dark", bones: [1, 1, 2, 1, 1])),
                ] {
                    boneDrop = won
                    try? await Task.sleep(for: .seconds(12))
                    await Self.lateScreen(name)
                }
                boneDrop = nil
                lair = Self.nestLair.withFingers([FingerHolder(
                    finger: .ring, boss: "", dungeonId: Self.nestLair.id, floor: 1, chance: 25
                )])
                await Self.lateScreen("finger on his page")
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("nest-drop") {
                nestDrop = DiceNestWon(key: "n-worm", name: "Down the Throat", rarity: "legendary",
                                       lore: "Juna jumped in with a crowbar. She got as far as the heart. Not back.",
                                       boss: "Furnace Worm", kill: 3, chance: 20)
                try? await Task.sleep(for: .seconds(12))
                await Self.lateScreen("nest drop")
                nestDrop = nil
                lair = Self.nestLair
                await Self.lateScreen("nest in the lair")
                lair = nil
                cacheRivals()
                rival = "r-horns"
                await Self.lateScreen("nest of a rival")
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("forge") {
                // A hero already on the account: the opening film does not play over the forge.
                appState.userCharacters = [MockData.character]
                for stop in Self.forgeStops {
                    forge = stop
                    await Self.lateScreen(stop.name)
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("icons") {
                for page in 0..<Self.iconPages {
                    iconPage = page
                    await Self.lateScreen("icons \(page + 1)")
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("bosses") {
                for page in 0..<4 {
                    bossMarks = page
                    await wait(5)
                    await hold("bosses \(page)")
                }
                return stop("end")
            }
            if Self.scenes.contains("scrolls") {
                for page in 0..<3 {
                    letters = (page, threadModel(page))
                    await wait(4)
                    await hold("scrolls \(page)")
                }
                return stop("end")
            }
            if Self.scenes.contains("owners") {
                for page in 0..<4 {
                    ownerPage = page
                    await wait(4)
                    await hold("owners \(page)")
                }
                ownerPage = nil
                cacheOwners()
                for id in ["o-bot", "o-player"] {
                    rival = id
                    await wait(6)
                    await hold("owners \(id)")
                }
                rival = nil
                // The pages are read from the live site: the eye's, a wide picture, a figure of the game's own.
                for page in [RivalEye.page, "the-right-hand", "catacombs"] {
                    bookPage = page
                    await wait(10)
                    await hold("owners page \(page)")
                }
                bookPage = nil
                UserDefaults.standard.set(GameLanguage.ru.rawValue, forKey: GameLanguage.storageKey)
                await wait(1)
                bookPage = RivalEye.page
                await wait(10)
                await hold("owners page in Russian")
                UserDefaults.standard.set(GameLanguage.en.rawValue, forKey: GameLanguage.storageKey)
                return stop("end")
            }
            if Self.scenes.contains("purse-low") {
                UserDefaults.standard.set(true, forKey: AppConstants.udNPCMerchantDismissed)
                NPCHintManager.shared.markSeen([.shop], for: MockData.character.id)
                appState.currentCharacter?.currentStamina = 9
                appState.currentCharacter?.maxStamina = 180
                purse = ("purse low tavern", .tavern)
                // The plate blinks: more than one moment of it.
                for look in 1...3 { await Self.lateScreen("purse low tavern \(look)") }
                purse = nil
                hud = .city
                for look in 1...2 { await Self.lateScreen("purse low hub \(look)") }
                hud = nil
                purse = ("purse low shop", .shop)
                await Self.lateScreen("purse low shop")
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("purse") {
                for (size, gold, gems) in [("small", 5_859, 2), ("full", 128_712, 12_540)] {
                    appState.currentCharacter?.gold = gold
                    appState.currentCharacter?.gems = gems
                    // A small purse comes with stamina running out: its plate blinks.
                    appState.currentCharacter?.currentStamina = size == "small" ? 9 : 180
                    appState.currentCharacter?.maxStamina = 180
                    // The mine needs its tunnels: `MINE_PREVIEW=1`.
                    let screens: [(String, AppRoute)] = [
                        ("tavern", .tavern), ("shop", .shop), ("hoard", .currencyPurchase()),
                        ("black market", .blackMarket), ("appearance", .appearanceEditor),
                    ]
                    for (name, route) in screens {
                        purse = ("purse \(name) \(size)", route)
                        await Self.lateScreen("purse \(name) \(size)")
                    }
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("stamina-refill") {
                let quotes: [(String, StaminaRefillQuote)] = [
                    ("refill first ever", .init(cost: 15, regularCost: 200, nextCost: 400, left: 4, gems: 40)),
                    ("refill first", .init(cost: 200, nextCost: 400, left: 4, gems: 1_650)),
                    ("refill last", .init(cost: 1_600, nextCost: nil, left: 1, gems: 6_500)),
                    ("refill too few gems", .init(cost: 800, nextCost: 1_600, left: 2, gems: 120)),
                ]
                appState.currentCharacter?.maxStamina = 180
                for (i, (name, quote)) in quotes.enumerated() {
                    // A new card each time: it keeps the bar it was opened with.
                    appState.staminaRefill = nil
                    appState.currentCharacter?.currentStamina = [6, 4, 38, 0][i]
                    try? await Task.sleep(for: .seconds(2))
                    appState.staminaRefill = quote
                    try? await Task.sleep(for: .seconds(12))
                    await Self.picture(name)
                }
                appState.staminaRefill = nil
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("stat-points") {
                appState.currentCharacter?.gems = 330
                appState.currentCharacter?.statPoints = 0
                for asks in [false, true] {
                    statPoints = asks
                    try? await Task.sleep(for: .seconds(12))
                    await Self.picture(asks ? "stat points question" : "stat points page")
                }
                statPoints = nil
                if !Self.scenes.contains("look-purchase") { return Self.write("[tour] end") }
            }
            if Self.scenes.contains("look-purchase") {
                cache.cacheSkins(Self.looks)
                appState.currentCharacter?.avatar = Self.looks[1].skinKey
                appState.currentCharacter?.gems = 900
                for (i, question) in Self.questions.enumerated() {
                    asked = i
                    try? await Task.sleep(for: .seconds(12))
                    await Self.picture(question.0)
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("rune-lesson") {
                await runeLesson()
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("dice"), let character = appState.currentCharacter {
                let tab = DiceTabViewModel(appState: appState, characterId: character.id)
                tab.data = Self.diceLoadout(head: nil)
                diceTab = tab
                await Self.lateScreen("dice tab")
                tab.picking = (.attack, 0)
                await Self.lateScreen("dice rune picker")
                tab.picking = nil
                tab.data = Self.diceLoadout(head: "blade")
                if let rune = tab.data?.rune("blade") { tab.drop(rune, kind: .attack, face: 0) }
                try? await Task.sleep(for: .milliseconds(400))
                Self.write("[tour] dice rune lands")
                await Self.lateScreen("dice rune set")
                diceRules = true
                await Self.lateScreen("dice rules in the Book")
                if Self.scenes == ["dice"] { return Self.write("[tour] end") }
                diceTab = nil
                diceRules = false
            }
            if Self.scenes.contains("bind") {
                appState.isGuest = true
                appState.currentCharacter?.level = 3
                let gift = GuestBindOffer(closed: false, wallLevel: 5, inviteLevel: 3, giftGold: 1500, giftGems: 50, giftEndsAt: nil)
                var lastDays = gift
                lastDays.wallLevel = nil
                lastDays.giftEndsAt = "2027-01-17T00:00:00.000Z"
                var wall = gift
                wall.closed = true
                for (name, offer) in [("bind gift", gift), ("bind last days", lastDays), ("bind wall", wall)] {
                    appState.guestBind = offer
                    appState.enqueueModal(.bindHero)
                    await Self.lateScreen(name)
                    appState.dismissActiveModal()
                    try? await Task.sleep(for: .seconds(1))
                }
                for (name, offer) in [("bind email gift", gift), ("bind email wall", wall)] {
                    appState.guestBind = offer
                    bindScreen = name
                    await Self.lateScreen(name)
                }
                bindScreen = nil
                appState.claimRewardConfig = ClaimRewardConfig(
                    title: "HE KEEPS HIS WORD", subtitle: "Your hero is bound to your account",
                    goldReward: 1500, gemsReward: 50, xpReward: 0, lootItems: [],
                    art: .object("bind-gift", fill: 0.92), showsBalance: true
                )
                try? await Task.sleep(for: .seconds(6))
                await Self.lateScreen(appState.activeModal == nil ? "bind reward, no card" : "bind reward")
                appState.claimRewardConfig = nil
                appState.guestBind = gift
                bindScreen = "bind hero strip"
                try? await Task.sleep(for: .seconds(12))
                await Self.lateScreen(appState.currentCharacter == nil ? "bind hero strip, no hero" : "bind hero strip")
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("loss") {
                for (name, isFree) in [("loss warm-up", true), ("loss free rematch", true), ("loss rematch", false)] {
                    appState.combatResult = Self.lostDuel(isFree: isFree)
                    lossScreen = name
                    await Self.lateScreen(name)
                    // The camera is a screen behind on a slow runner.
                    try? await Task.sleep(for: .seconds(25))
                }
                appState.levelUpStatPoints = 3
                appState.levelUpPassivePoints = 1
                for level in [2, 4, 5, 6, 11] {
                    appState.levelUpNewLevel = level
                    lossScreen = "level \(level)"
                    await Self.lateScreen("level \(level)")
                    try? await Task.sleep(for: .seconds(25))
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("coffin") {
                let rat = AvatarImageView.bundled("dogfolk_m_rat_cutpurse", seed: "o", cache: cache)
                coffinEmblem = await VictoryEmblemArt.load(dice: DiceLook(skin: .dragonHoard, characterClass: .mage), beaten: rat)
                for page in 0..<2 {
                    coffinPage = page
                    await Self.lateScreen(page == 0 ? "coffin on the card" : "coffin on their hands")
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("defeat") {
                defeatEmblem = await DefeatEmblemArt.load(dice: DiceLook(skin: .dragonHoard, characterClass: .mage))
                for (page, name) in Self.defeatPages.enumerated() {
                    defeatPage = page
                    await Self.lateScreen("defeat \(name)")
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("hooks") {
                appState.levelUpStatPoints = 3
                appState.levelUpPassivePoints = 1
                appState.currentCharacter?.statPoints = 3
                for (name, run) in [("hooks win one", 1), ("hooks win two", 2)] {
                    appState.currentCharacter?.pvpWinStreak = run
                    appState.combatResult = Self.wonDuel(isFirst: run == 1)
                    hook = name
                    await Self.lateScreen(name)
                    try? await Task.sleep(for: .seconds(25))
                }
                appState.combatResult = nil
                for name in ["hooks session", "hooks level 2", "hooks level 4", "hooks level 6", "hooks hero", "hooks tribute one", "hooks tribute eve", "hooks tribute two"] {
                    if name.hasPrefix("hooks level") { appState.levelUpNewLevel = Int(name.suffix(1)) ?? 2 }
                    if name == "hooks hero" { appState.heroTabToOpen = .stats; appState.heroPlace = .fight }
                    if name.hasPrefix("hooks tribute") {
                        let isTwo = name.hasSuffix("two"), isEve = name.hasSuffix("eve")
                        appState.cachedDailyLogin = DailyLoginData(
                            currentDay: isTwo || isEve ? 2 : 1, streak: isTwo || isEve ? 1 : 0, totalClaims: isTwo || isEve ? 1 : 0,
                            lastClaimDate: isTwo ? ISO8601DateFormatter().string(from: Date().addingTimeInterval(-86_400))
                                : isEve ? ISO8601DateFormatter().string(from: Date()) : nil,
                            canClaim: !isEve,
                            dayTwoGift: TributeGift(name: "Silver Ring", rarity: "uncommon", imageKey: "ring_silver", isShard: false))
                    }
                    hook = name
                    await Self.lateScreen(name)
                    try? await Task.sleep(for: .seconds(25))
                }
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("support") {
                let kept = UserDefaults.standard.string(forKey: GameLanguage.storageKey)
                appState.currentUser = CurrentUserSnapshot(id: "me", email: "a.very.long.address@somewhere.example.com", username: nil,
                                                           gold: 0, gems: 0, premiumUntil: nil, role: nil, createdAt: nil, lastLogin: nil)
                appState.currentCharacter = MockData.character
                for (page, name) in ["guest", "account", "help", "sign-in", "account in Russian"].enumerated() {
                    appState.isGuest = page == 0
                    if page == 4 { UserDefaults.standard.set(GameLanguage.ru.rawValue, forKey: GameLanguage.storageKey) }
                    supportPage = page
                    await Self.lateScreen("support \(name)")
                }
                UserDefaults.standard.set(kept, forKey: GameLanguage.storageKey)
                return Self.write("[tour] end")
            }
            if Self.scenes.contains("title") || Self.scenes.contains("title-scene") {
                for pose in Self.titleMoments + (Self.scenes.contains("title") ? Self.titlePoses : []) {
                    title = nil
                    TitleStage.held = pose.held
                    if case .page = pose.what { appState.isGuest = true }
                    title = pose
                    await Self.lateScreen("title \(pose.name)")
                }
                return Self.write("[tour] end")
            }
            for name in Self.scenes where !["gate", "roster", "dice"].contains(name) { await play(name) }
            if Self.scenes.contains("roster") {
                Self.gateRoster = Self.rosterPieces(3)
                appState.currentScreen = .characterSelect
                return
            }
            guard Self.scenes.contains("gate") else { return stop("end") }
            Self.gateHero = MockData.character
            appState.currentScreen = .characterSelect
        }
    }

    @ViewBuilder
    private func hookScreen(_ name: String) -> some View {
        if name.hasPrefix("hooks win") {
            NavigationStack { CombatResultDetailView() }
        } else if name.hasPrefix("hooks level") {
            LevelUpModalView()
        } else if name == "hooks hero" {
            NavigationStack { HeroDetailView() }
        } else if name == "hooks session" {
            SessionSummaryView(characterId: "p", shown: SessionSummaryData(
                matchesPlayed: 2, wins: 2, losses: 0, goldEarned: 1312, xpEarned: 624, ratingChange: 41, itemsGained: 0,
                questsCompleted: 0, questsTotal: 3, results: ["W", "W"],
                rating: SessionRating(current: 1041, tierKey: "bronze", division: "II", label: "Bronze II",
                                      nextLabel: "Bronze I", pointsToNext: 59, progress: 0.41),
                quests: nil, loot: nil)) {}
        } else {
            DailyLoginDetailView()
        }
    }

    /// A won duel with an arena bot, the day's first or not.
    private static func wonDuel(isFirst: Bool) -> CombatData {
        let lost = lostDuel(isFree: false)
        let result = CombatResultInfo(
            isWin: true, winnerId: lost.player.id, goldReward: isFirst ? 416 : 208, xpReward: isFirst ? 208 : 104, turnsTaken: 14,
            ratingChange: 20, ratingBefore: 1000, ratingAfter: 1020, tierChange: nil, firstWinBonus: isFirst,
            leveledUp: nil, newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil, freeRematch: nil)
        return CombatData(player: lost.player, enemy: lost.enemy, combatLog: lost.combatLog, result: result,
                          source: "bot", matchId: isFirst ? "preview-3" : "preview-4")
    }

    /// A duel lost with the rival on his last 4 HP.
    private static func lostDuel(isFree: Bool) -> CombatData {
        let me = CombatFighter(id: "p", characterName: "Bloodtooth", characterClass: .warrior, origin: .orc,
                               level: 2, maxHp: 211, currentHp: 0, avatar: nil)
        let rival = CombatFighter(id: "npc_preview", characterName: "Bloodheart", characterClass: .warrior, origin: nil,
                                  level: 2, maxHp: 199, currentHp: 4, avatar: nil)
        func blow(_ id: String, _ damage: Int) -> CombatLog {
            CombatLog(attackerId: id, action: "attack", targetZone: nil, defendZone: nil, damage: damage,
                      isCrit: false, isMiss: false, isDodge: false, isBlocked: false,
                      statusApplied: nil, heal: nil, damageType: nil, skillUsed: nil)
        }
        let result = CombatResultInfo(
            isWin: false, winnerId: rival.id, goldReward: 65, xpReward: 52, turnsTaken: 14, ratingChange: -24,
            ratingBefore: 1023, ratingAfter: 999, tierChange: nil, firstWinBonus: nil,
            leveledUp: nil, newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil, freeRematch: isFree)
        return CombatData(player: me, enemy: rival, combatLog: [blow("p", 195), blow(rival.id, 211)], result: result,
                          source: "bot", matchId: isFree ? "preview-1" : "preview-2")
    }

    // MARK: The icons

    private static let iconPages = 5

    @ViewBuilder
    private func iconScreen(_ page: Int) -> some View {
        switch page {
        case 0, 1:
            let names = Dictionary(GameIcon.painted.map { ($1, $0) }, uniquingKeysWith: { min($0, $1) })
                .filter { $0.key.hasPrefix("mark-") == (page == 0) }.sorted { $0.key < $1.key }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: LayoutConstants.spaceMD) {
                ForEach(names, id: \.key) { _, name in
                    VStack(spacing: LayoutConstants.spaceXS) {
                        GameGlyph(name).font(DarkFantasyTheme.title)
                        GameGlyph(name).font(DarkFantasyTheme.body)
                    }
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                }
            }
            .padding(LayoutConstants.screenPadding)
        case 2: ErrorStateView.network {}
        case 3: ErrorStateView.loadFailed {}
        default: ErrorStateView.server {}
        }
    }

    // MARK: The title screen

    struct TitlePose {
        enum What {
            case screen(face: TitleSignIn.Face?, wait: TitleSignIn.Wait? = nil, isNew: Bool = false, correction: String? = nil,
                        last: LastHero? = nil, boot: BootStage? = nil)
            case bind(UpgradeGuestViewModel.Pose)
            /// What the gate opens for a guest.
            case page
        }

        let name: String
        let what: What
        /// The scene's clock stands still.
        var held: (time: Double, roars: Bool)?
    }

    private static let titleMoments: [TitlePose] = [
        TitlePose(name: "intro face", what: .screen(face: nil, boot: .openingGate), held: (1.05, false)),
        TitlePose(name: "intro back", what: .screen(face: nil, boot: .openingGate), held: (1.9, false)),
        TitlePose(name: "lightning", what: .screen(face: nil), held: (4.18, false)),
        TitlePose(name: "roar", what: .screen(face: nil), held: (30.6, true)),
        TitlePose(name: "plate", what: .screen(face: nil, last: guest)),
        TitlePose(name: "pigeon", what: .screen(face: .notice(.offline))),
        TitlePose(name: "guest page", what: .page),
    ]

    private static let guest = LastHero(name: "Varga", level: 4, kind: "Human Warrior", figurine: "figurine-human-warrior", isGuest: true)
    private static let returning = LastHero(name: "Mogra Bonecaller", level: 17, kind: "Orc Warlock", figurine: "figurine-orc-mage", isGuest: false)

    private static let titlePoses: [TitlePose] = [
        TitlePose(name: "launch", what: .screen(face: nil, boot: .openingGate)),
        TitlePose(name: "first", what: .screen(face: nil)),
        TitlePose(name: "guest back", what: .screen(face: nil, last: guest)),
        TitlePose(name: "account back", what: .screen(face: nil, last: returning)),
        TitlePose(name: "play busy", what: .screen(face: nil, wait: .play)),
        TitlePose(name: "ways", what: .screen(face: .ways)),
        TitlePose(name: "waiting", what: .screen(face: .ways, wait: .way(.google))),
        TitlePose(name: "email wrong", what: .screen(
            face: .email, correction: "Wrong email or password. If you came with Apple or Google the first time, use that button.")),
        TitlePose(name: "email new", what: .screen(face: .email, isNew: true)),
        TitlePose(name: "lost", what: .screen(face: .lost)),
        TitlePose(name: "sent", what: .screen(face: .sent)),
        TitlePose(name: "offline", what: .screen(face: .notice(.offline))),
        TitlePose(name: "server", what: .screen(face: .notice(.server))),
        TitlePose(name: "limit", what: .screen(face: .notice(.limit(until: .now.addingTimeInterval(3000))))),
        TitlePose(name: "signed out", what: .screen(face: .notice(.signedOut), last: returning)),
        TitlePose(name: "banned", what: .screen(face: .notice(.banned))),
        TitlePose(name: "refused", what: .screen(face: .notice(.refused(.apple)))),
        TitlePose(name: "taken", what: .screen(face: .notice(.taken))),
        TitlePose(name: "no hero", what: .screen(face: .notice(.noHero))),
        TitlePose(name: "bind conflict", what: .bind(.conflict)),
        TitlePose(name: "bind failed", what: .bind(.failed)),
        TitlePose(name: "bind done", what: .bind(.bound)),
    ]

    @ViewBuilder
    private func titleScreen(_ pose: TitlePose) -> some View {
        switch pose.what {
        case .screen(let face, let wait, let isNew, let correction, let last, let boot):
            NavigationStack {
                WelcomeView(
                    model: .posed(face, wait: wait, isNew: isNew, email: "varga@mail.com", password: "123456", correction: correction),
                    last: last
                )
            }
            .environment(\.bootStage, boot)
        case .bind(let face):
            BindHeroModal(pose: face)
        case .page:
            NavigationStack { AuthView(initialMode: .signup) }
        }
    }

    /// Who stands at the gate in the `gate` scene; nil everywhere else.
    private(set) static var gateHero: Character?
    /// How long the shut gate "loads" there (`film_frames.py` knows it as `WAIT`).
    static let gateWait: Duration = .seconds(2)

    /// Called by the gate once its hero is on screen: presses ENTER and watches the frames.
    static func enterGate(_ press: @escaping () -> Void) {
        guard gateHero != nil else { return }
        // Its own task: the gate screen goes away half-way.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            write("[tour] gate")
            try? await Task.sleep(for: .seconds(6))
            let watch = FrameWatch()
            press()
            try? await Task.sleep(for: .milliseconds(1200))
            write("[tour] gate-shut")
            try? await Task.sleep(for: .milliseconds(800))
            // The portcullis on its way up, then the doors open on the city.
            try? await Task.sleep(for: .milliseconds(800))
            write("[tour] gate-rising")
            try? await Task.sleep(for: .milliseconds(650))
            write("[tour] gate-open")
            try? await Task.sleep(for: .milliseconds(4550))
            for gap in watch.stop() { write(String(format: "[gap] %.2f %d", gap.at, Int(gap.length * 1000))) }
            write("[tour] hub")
            try? await Task.sleep(for: .seconds(3))
            write("[tour] end")
        }
    }

    /// Who stands at the gate in the `roster` scene; nil everywhere else.
    private(set) static var gateRoster: [Character]?

    /// Called by the gate once its heroes are on screen: chooses each piece in turn
    /// for the pictures, then seats all five.
    static func walkRoster(forge: String, select: @escaping (String) -> Void, seat: @escaping ([Character]) -> Void) {
        guard let heroes = gateRoster, heroes.count > 1 else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            await picture("roster first")
            select(heroes[1].id)
            await picture("roster second")
            select(forge)
            await picture("roster forge")
            let five = rosterPieces(5)
            seat(five)
            await picture("roster five")
            select(five[3].id)
            await picture("roster long name")
            write("[tour] end")
        }
    }

    // MARK: The Hero Forge

    /// One picture of the Hero Forge: who is being forged and how far.
    struct ForgeStop {
        let name: String
        let origin: CharacterOrigin
        let gender: CharacterGender
        let heroClass: CharacterClass
        let step: Int
        var sheetUp = false
        var typed = ""
    }

    /// Two medals and three, a stat taken away, every weight of a class, the
    /// longest title on the sheet, the name typed.
    private static let forgeStops: [ForgeStop] = [
        .init(name: "forge origin", origin: .human, gender: .male, heroClass: .warrior, step: 0),
        .init(name: "forge origin demon", origin: .demon, gender: .female, heroClass: .warrior, step: 0),
        .init(name: "forge origin sheet", origin: .orc, gender: .male, heroClass: .warrior, step: 0, sheetUp: true),
        .init(name: "forge class", origin: .orc, gender: .male, heroClass: .warrior, step: 1),
        .init(name: "forge class warlock", origin: .demon, gender: .female, heroClass: .mage, step: 1),
        .init(name: "forge class guardian", origin: .skeleton, gender: .male, heroClass: .tank, step: 1),
        .init(name: "forge class sheet", origin: .dogfolk, gender: .female, heroClass: .rogue, step: 1, sheetUp: true),
        .init(name: "forge name", origin: .orc, gender: .male, heroClass: .warrior, step: 2, typed: "Grukk"),
    ]

    /// The free look of every race, as `/api/appearances` sends them.
    private static let forgeLooks: [AppearanceSkin] = {
        let looks: [(origin: String, gender: String, key: String)] = [
            ("human", "male", "human_m_knight"), ("human", "female", "human_f_archer"),
            ("orc", "male", "orc_m_berserker"), ("orc", "female", "orc_f_huntress"),
            ("skeleton", "male", "skeleton_m_bone_warrior"), ("skeleton", "female", "skeleton_f_banshee"),
            ("demon", "male", "demon_m_fiend"), ("demon", "female", "demon_f_demoness"),
            ("dogfolk", "male", "dogfolk_m_alpha"), ("dogfolk", "female", "dogfolk_f_feral"),
        ]
        return looks.enumerated().map { index, look in
            AppearanceSkin(id: look.key, skinKey: look.key, name: look.key, origin: look.origin, gender: look.gender,
                           rarity: "common", priceGold: 0, priceGems: 0, imageUrl: nil, imageKey: look.key,
                           isDefault: true, sortOrder: index, owned: nil)
        }
    }()

    /// What the server's `creation-preview.ts` counts for the heroes of `forgeStops`
    /// with the default balance: no formula here either.
    private static let forgeVitals: [String: [String: CreationOptions.Vitals]] = [
        "human": ["none": .init(maxHp: 160, armor: 25, magicResist: 27, strike: nil)],
        "demon": ["none": .init(maxHp: 160, armor: 25, magicResist: 30, strike: nil),
                  "mage": .init(maxHp: 160, armor: 25, magicResist: 35, strike: 26)],
        "orc": ["none": .init(maxHp: 160, armor: 26, magicResist: 24, strike: nil),
                "warrior": .init(maxHp: 170, armor: 28, magicResist: 24, strike: 32)],
        "skeleton": ["tank": .init(maxHp: 187, armor: 33, magicResist: 25, strike: 18)],
        "dogfolk": ["rogue": .init(maxHp: 160, armor: 25, magicResist: 25, strike: 24)],
    ]

    @MainActor
    private static func forgeModel(_ stop: ForgeStop) -> OnboardingViewModel {
        let model = OnboardingViewModel()
        model.allSkins = forgeLooks
        let rules = CreationOptions.fallback
        model.options = CreationOptions(baseStat: rules.baseStat, origins: rules.origins, classes: rules.classes,
                                        preview: forgeVitals)
        model.selectedOrigin = stop.origin
        model.selectedGender = stop.gender
        model.selectedSkinKey = model.availableSkins.first?.skinKey
        model.selectedClass = stop.heroClass
        model.characterName = stop.typed
        model.step = stop.step
        return model
    }

    /// A picture of a screen the runner may take a minute to draw: a long hold, then the
    /// walk waits until it is really taken (`TOUR_ACK` of `living_tour.py`).
    private static func lateScreen(_ name: String) async {
        let path = ProcessInfo.processInfo.environment["TOUR_ACK"]
        func taken() -> Int {
            guard let path, let text = try? String(contentsOfFile: path, encoding: .utf8) else { return 0 }
            return Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        }
        try? await Task.sleep(for: .seconds(path == nil ? 4 : 25))
        // This stop's own picture, not the one before it come late: the first of a cold
        // simulator took a hundred seconds, and every next one showed the stop after it.
        write("[tour] \(name)")
        for _ in 0..<360 where path != nil && taken() < pictures {
            try? await Task.sleep(for: .milliseconds(500))
        }
    }

    private static func picture(_ name: String) async {
        try? await Task.sleep(for: .seconds(2))
        write("[tour] \(name)")
        try? await Task.sleep(for: .seconds(4))
    }

    /// Made-up heroes for the shelf: every race, every class, one name of sixteen letters.
    private static func rosterPieces(_ count: Int) -> [Character] {
        let cast: [(name: String, role: CharacterClass, race: CharacterOrigin, level: Int)] = [
            ("Ghostbane", .warrior, .human, 14),
            ("Ashwalker", .tank, .skeleton, 7),
            ("Vexra", .warrior, .demon, 23),
            ("Mogra Bonecaller", .mage, .orc, 3),
            ("Rusk", .rogue, .dogfolk, 11),
        ]
        return cast.prefix(count).enumerated().map { index, who in
            Character(
                id: "mock-gate-\(index)", characterName: who.name, characterClass: who.role, origin: who.race,
                level: who.level, gold: 0, currentHp: 100, maxHp: 100, currentStamina: 100, maxStamina: 100,
                pvpRating: 1000, pvpWins: 4, pvpLosses: 2
            )
        }
    }

    /// A warrior's dice at level 14: two sockets each, `head` on the first face of the attack die.
    private static func diceLoadout(head: String?) -> DiceLoadoutResponse? {
        let blade = head.map { "\"\($0)\"" } ?? "null"
        let used = head == nil ? 1 : 2
        let json = """
        {"characterId":"mock","level":14,"class":"warrior","inMatch":false,
         "faces":["head","head","chest","chest","legs","legs"],
         "dice":{"atk":{"runes":[\(blade),null,"wrath",null,null,null],"sockets":2,"maxSockets":3,"nextSocketLevel":20,"used":\(used),"landChance":\(Double(used) / 6)},
                 "grd":{"runes":[null,null,null,null,null,null],"sockets":2,"maxSockets":3,"nextSocketLevel":25,"used":0,"landChance":0}},
         "runes":[{"key":"blade","name":"Blade","desc":"This face hits 15% harder","asset":"rune-warrior-blade","die":"atk","tier":"lesser","owned":true,"nodeKey":"a"},
                  {"key":"wrath","name":"Wrath","desc":"On hit: +1 Focus","asset":"rune-warrior-wrath","die":"atk","tier":"lesser","owned":true,"nodeKey":"b"},
                  {"key":"frenzy","name":"Frenzy","desc":"On hit: a second strike at 40%","asset":"rune-warrior-frenzy","die":"atk","tier":"path","owned":false,"nodeKey":"c","nodeName":"Frenzy","nodeCost":3},
                  {"key":"headsman","name":"Headsman","desc":"Enemy under 40% HP: crit ×2, can’t be blocked","asset":"rune-warrior-headsman","die":"atk","tier":"path","owned":false,"nodeKey":"d","nodeName":"Headsman","nodeCost":3},
                  {"key":"beast","name":"Beast","desc":"×1.8 to any zone; you take +15% this round","asset":"rune-warrior-beast","die":"atk","tier":"great","owned":false,"nodeKey":"e","nodeName":"Unleash the Beast","nodeCost":5}]}
        """
        return try? JSONDecoder().decode(DiceLoadoutResponse.self, from: Data(json.utf8))
    }

    /// Two bundled looks at made-up prices.
    private static let looks: [AppearanceSkin] = [
        AppearanceSkin(
            id: "mock-look-1", skinKey: "orc_m_berserker", name: "Berserker", origin: "orc", gender: "male",
            rarity: "legendary", priceGold: 0, priceGems: 250, imageUrl: nil, imageKey: nil,
            isDefault: false, sortOrder: 1, owned: false
        ),
        AppearanceSkin(
            id: "mock-look-2", skinKey: "orc_m_bloodlord", name: "Bloodlord", origin: "orc", gender: "male",
            rarity: "rare", priceGold: 5000, priceGems: 0, imageUrl: nil, imageKey: nil,
            isDefault: false, sortOrder: 2, owned: false
        ),
    ]

    private static let moneyHall = HeroHallEntry(
        key: "storm", name: "Storm Spire", owned: false,
        source: .init(kind: "iap", level: nil, currency: nil, price: nil, productId: "hall_storm_spire")
    )

    private static let nestShelf: [DiceNestEntry] = [
        nest("n-teeth", "Debtor's Teeth", "rare", "The tavern takes what a man has on him. Then what he has in him.", .init(kind: "shop", currency: "gold", price: 3000)),
        nest("n-axe", "Headsman's Tally", "epic", "A notch for every neck. He ran out of steel before he ran out of necks.", .init(kind: "shop", currency: "gems", price: 250)),
        nest("n-rat", "The King's Tails", "rare", "The treasurer's ring was found on a tail. The finger was not found.",
             .init(kind: "boss", boss: "Tomb Rat King", dungeonId: "desecrated_catacombs", dungeonName: "Desecrated Catacombs")),
        nest("n-worm", "Down the Throat", "legendary", "Juna jumped in with a crowbar. She got as far as the heart. Not back.",
             .init(kind: "boss", boss: "Furnace Worm", dungeonId: "volcanic_forge", dungeonName: "Volcanic Forge")),
        nest("n-weaver", "The Widow's Seam", "epic", "Ingrid came for her husband's body. He offered to sew them together. She agreed.",
             .init(kind: "boss", boss: "Corpse Weaver", dungeonId: "desecrated_catacombs", dungeonName: "Desecrated Catacombs")),
    ]

    private static func nest(_ key: String, _ name: String, _ rarity: String, _ lore: String, _ source: DiceNestEntry.Source) -> DiceNestEntry {
        DiceNestEntry(key: key, name: name, rarity: rarity, lore: lore, owned: false, source: source)
    }

    /// The Tomb Rat King with a thing of his own and his nest.
    private static var nestLair: DungeonInfo {
        var crypts = DungeonInfo.desecratedCatacombs
        crypts.bosses[0].loot = LootPreview.pay(floor: 1) + [
            LootPreview(icon: "shippingbox.fill", name: "The Treasurer's Signet", detail: "Rare · 15%", imageKey: "ring_copper",
                        rarity: .rare, itemTypeRaw: "ring", chance: 15),
            LootPreview.randomGear(chance: 30),
        ]
        return crypts.withNests([BossNest(
            dungeonId: crypts.id, floor: 1, key: "n-rat", name: "The King's Tails", rarity: "rare",
            lore: "The treasurer's ring was found on a tail. The finger was not found.", chance: 10
        )])
    }

    private static let questions: [(String, AppearanceEditorDetailView.Question)] = [
        ("look for gems", .look("orc_m_berserker")),
        ("frame for gems", .frame(PortraitFrameEntry(
            key: "dragon-hoard", name: "Dragon Hoard", owned: false,
            source: .init(kind: "shop", currency: "gems", price: 400, dungeonName: nil, tierName: nil)
        ))),
        ("frame for gold", .frame(PortraitFrameEntry(
            key: "bone-carver", name: "Bone Carver", owned: false,
            source: .init(kind: "shop", currency: "gold", price: 8000, dungeonName: nil, tierName: nil)
        ))),
        ("hall for gems", .hall(HeroHallEntry(
            key: "sanctum", name: "Celestial Sanctum", owned: false,
            source: .init(kind: "shop", level: nil, currency: "gems", price: 500)
        ))),
        ("hall for money", .hall(moneyHall)),
        ("halls shelf", .shelf([
            moneyHall,
            HeroHallEntry(key: "spider", name: "Weaver's Lair", owned: false,
                          source: .init(kind: "iap", level: nil, currency: nil, price: nil, productId: "hall_weavers_lair")),
            HeroHallEntry(key: "volcanic-forge", name: "Volcanic Forge", owned: true,
                          source: .init(kind: "dungeon", level: nil, currency: nil, price: nil, how: "Clear Volcanic Forge")),
            HeroHallEntry(key: "hides", name: "Hall of Hides", owned: false,
                          source: .init(kind: "feat", level: nil, currency: nil, price: nil, how: "Dropped by the beasts beyond the wall")),
        ])),
        ("nest from a boss", .nests(nestShelf, pick: "n-rat", asks: false)),
        ("nest for gems", .nests(nestShelf, pick: "n-axe", asks: true)),
        ("nest legendary", .nests(nestShelf, pick: "n-worm", asks: false)),
        ("hall to earn", .shelf([
            HeroHallEntry(key: "hides", name: "Hall of Hides", owned: false,
                          source: .init(kind: "feat", level: nil, currency: nil, price: nil, how: "Dropped by the beasts beyond the wall")),
        ])),
    ]

    private static func write(_ line: String) {
        // The photographer counts every stop, however it is called.
        if line.hasPrefix("[tour] ") { pictures += 1 }
        // Unbuffered: the watcher reads line by line.
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }

    /// Frames that came more than two ticks late.
    @MainActor
    private final class FrameWatch: NSObject {
        private let start = CACurrentMediaTime()
        private var last = CACurrentMediaTime()
        private var gaps: [(at: Double, length: Double)] = []
        private var link: CADisplayLink?

        override init() {
            super.init()
            let link = CADisplayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        @objc private func tick() {
            let now = CACurrentMediaTime()
            if now - last > 0.05 { gaps.append((last - start, now - last)) }
            last = now
        }

        func stop() -> [(at: Double, length: Double)] {
            link?.invalidate()
            return gaps
        }
    }

    private func play(_ name: String) async {
        if name == "curtains" {
            for race in CharacterOrigin.allCases {
                curtain = race
                await wait(1.5)
                stop("curtain \(race.rawValue)")
                await wait(6)
            }
            curtain = nil
            return
        }
        if name == "rival" { return await rivals() }
        if name == "hud" { return await hudScreens() }
        if name == "live" { return await liveScreens() }
        if name == "hero" { return await heroScreens() }
        if name == "bag" { return await bagScreens() }
        if name.hasPrefix("victory") { return await victory(isBoss: name == "victory-boss") }
        if name == "defeat-live" { return await defeat() }
        guard let match = Self.match(name) else { return stop("broken") }
        let isBoss = name == "boss"
        var hero = FighterProfile(id: "p", name: "Grumbak", level: 17,
                                  characterClass: name == "guards-one" || name == "spirits-one" ? .warrior
                                      : name == "guards-two" ? .rogue : .mage, avatar: nil)
        hero.origin = .orc
        var rival = FighterProfile(id: "o", name: isBoss ? "Cave Spider" : "Vexara", level: 18,
                                   characterClass: ["broken", "guards-one", "spirits-one"].contains(name) ? .tank
                                       : name == "spirits-two" ? .rogue : .mage, avatar: nil)
        rival.origin = isBoss ? nil : .demon
        if name == "shouts" {
            hero = FighterProfile(id: "p", name: "Krag", level: 17, characterClass: .warrior, avatar: "orc_m_ironjaw")
            hero.origin = .orc
            rival = FighterProfile(id: "o", name: "Iris", level: 18, characterClass: .rogue, avatar: "human_f_duelist")
            rival.origin = .human
            rival.isFemale = true
        }
        // "broken" and the boss stand in their own rooms, the rest in halls they won or bought.
        let halls = ["open": ("storm", "library"), "empty": ("dragon", "witch"), "crowd": ("blood-moon", "spider")][name]
        hero.hall = halls?.0
        rival.hall = halls?.1
        // The nests one won and the other bought, over their halls' own.
        if name == "empty" { hero.nest = "n-rat"; rival.nest = "n-worm" }
        if name == "crowd" { hero.nest = "n-spears"; rival.nest = "n-teeth" }
        let model = DiceBattleViewModel(
            appState: appState, attackerCharacterId: "p", defenderCharacterId: "o",
            attackerMaxHp: 220, defenderMaxHp: 210,
            opponentType: isBoss ? .dungeonBoss : .pvp, dungeonRunId: nil,
            attackerProfile: hero, defenderProfile: rival
        )
        func piece(_ key: String, _ title: String, _ rarity: ItemRarity) -> FighterWorn.Piece {
            .init(name: title, rarity: rarity, imageKey: key, imageUrl: nil)
        }
        if name.hasPrefix("spirits") {
            let isFirst = name == "spirits-one"
            model.attackerProfile?.worn = .init(weapon: isFirst ? piece("wpn_steel_longsword", "Steel Longsword", .uncommon)
                                                    : piece("wpn_frostbite_staff", "Frostbite Staff", .epic))
            model.defenderProfile?.worn = .init(weapon: isFirst ? piece("wpn_war_hammer", "War Hammer", .rare)
                                                    : piece("wpn_nightreapers", "Nightreapers", .legendary))
        }
        if name.hasPrefix("guards") {
            let isFirst = name == "guards-one"
            // Yours in his own things; theirs with a weapon and nothing on.
            model.attackerProfile?.worn = isFirst
                ? .init(weapon: piece("wpn_steel_longsword", "Steel Longsword", .uncommon), head: piece("helm_iron_helm", "Iron Helm", .common),
                        chest: piece("chest_plate_armor", "Plate Armor", .rare), legs: piece("legs_chain_leggings", "Chain Leggings", .common))
                : .init(weapon: piece("wpn_nightreapers", "Nightreapers", .legendary), head: piece("helm_leather_cap", "Leather Cap", .common),
                        chest: piece("chest_shadow_vest", "Shadow Vest", .epic), legs: piece("legs_shadow_pants", "Shadow Pants", .rare))
            model.defenderProfile?.worn = .init(weapon: isFirst ? piece("wpn_war_hammer", "War Hammer", .rare)
                                                    : piece("wpn_frostbite_staff", "Frostbite Staff", .epic))
            model.defenderProfile?.isFemale = !isFirst
        }
        model.previewMatch = match
        model.previewShouts = name == "shouts"
        scene = name
        vm = model
        await wait(4.5)
        // Waiting for the throw: the ribbon in the middle, the dice in their trays.
        if name == "open" {
            var curtain = 0.0
            while model.versusBeat, curtain < 20 { await wait(0.1); curtain += 0.1 }
            await wait(1)
            stop("open throw")
            await wait(2.5)
        }
        if name.hasPrefix("runes") || name.hasPrefix("courage") {
            var curtain = 0.0
            while model.versusBeat, curtain < 20 { await wait(0.1); curtain += 0.1 }
            await wait(1)
        }
        model.table?.throwNow()
        var waited = 0.0
        while !model.choosing, !model.phase.isDeciding, waited < 12 { await wait(0.05); waited += 0.05 }
        if name == "empty" {
            await wait(0.6)
            await hold("empty table", model)
            model.hint = "Vexara rerolls the guard die!"
            await wait(0.4)
            stop("empty news")
            await wait(3)
        } else if name == "runes" || name == "runes-great" || name.hasPrefix("courage") {
            model.clockPaused = true
            await wait(3)
            await hold("\(name) table")
        } else if name == "crowd" {
            await wait(0.6)
            await crowd(model)
        } else if name.hasPrefix("guards") {
            await wait(0.6)
            await guards(name, model)
        } else if name.hasPrefix("spirits") {
            await wait(0.6)
            await spirits(name, model)
        } else if name == "shouts" {
            await wait(0.6)
            await shouts(model)
        } else {
            while !model.choosing, waited < 15 { await wait(0.02); waited += 0.02 }
            await wait(2)
            if name == "runes-window" {
                model.clockPaused = true
                await hold("runes window")
            } else {
                await hold("\(name) window", model)
            }
            if name == "open" {
                model.choose(.attack, face: 0)
                await wait(0.8)
                await hold("open head picked", model)
            }
            if name == "broken" {
                while model.countdown == nil, model.choosing { await wait(0.05) }
                await wait(0.3)
                await hold("broken countdown", model)
                await wait(4)
            }
        }
        model.cancel()
        vm = nil
        await wait(0.6)
    }

    /// The widget and the circles over the city and over the open world.
    private func hudScreens() async {
        var hero = MockData.character
        hero.avatar = "human_m_knight"
        hero.currentHp = 560
        hero.statPoints = 0
        appState.currentCharacter = hero
        appState.cachedInventory = Self.heroBag
        appState.dailyLoginCanClaim = true
        appState.unreadMailCount = 3
        TutorialManager.shared.skipAll()
        cache.cacheDungeonList(WorldPreviewView.dungeons)
        cache.cacheDungeonProgress(["training_camp": 10, "desecrated_catacombs": 3])
        for place in [HeroPlace.city, .map] {
            hud = place
            await wait(14)
            appState.unreadMailCount = 3
            await hold("hud \(place.spokenName)")
        }
        hud = nil
    }

    /// A live duel without a server: who calls on the hub, the wait at the curtain,
    /// the rival ready first.
    private func liveScreens() async {
        var hero = MockData.character
        hero.avatar = "human_m_knight"
        hero.statPoints = 0
        appState.currentCharacter = hero
        appState.dailyLoginCanClaim = false
        TutorialManager.shared.skipAll()
        cache.cacheDungeonList(WorldPreviewView.dungeons)
        cache.cacheDungeonProgress(["training_camp": 10, "desecrated_catacombs": 3])

        // The call under the hero's widget, in its three kinds.
        let daria = LiveCaller(id: "live-daria", characterName: "Daria", characterClass: "warrior", origin: "human",
                               level: 12, avatar: "human_f_knight", pvpRating: 1509)
        let long = LiveCaller(id: "live-long", characterName: "Bloodtooth the Unbroken", characterClass: "rogue",
                              origin: "orc", level: 27, avatar: nil, pvpRating: 1840)
        let calls: [(String, LiveCall)] = [
            ("live call friendly", LiveCall(id: "t1", type: "table", kind: "friendly", matchId: "m1", challengeId: nil, from: daria, msLeft: 18_000)),
            ("live call challenge", LiveCall(id: "c1", type: "challenge", kind: "challenge", matchId: nil, challengeId: "c1", from: long, msLeft: 30_000)),
            ("live call answered", LiveCall(id: "t2", type: "table", kind: "challenge", matchId: "m2", challengeId: nil, from: daria, msLeft: 4_000)),
        ]
        hud = .city
        await wait(12)
        for (name, call) in calls {
            // The fuse stands still for as long as the picture takes.
            let left = Double(call.msLeft) / 1000
            let ringing = Task { @MainActor in
                while !Task.isCancelled {
                    LiveDuelCenter.shared.previewRing(call, left: left)
                    try? await Task.sleep(for: .milliseconds(300))
                }
            }
            await wait(1.5)
            await hold(name)
            ringing.cancel()
        }
        LiveDuelCenter.shared.previewRing(nil)
        hud = nil

        // The wait in the hall: called out, then at my own table. Then he comes: the wall,
        // Ready from both, the silent one taken, the count; and the duel behind the curtain.
        guard let match = Self.match("open") else { return stop("broken") }
        var mine = FighterProfile(id: "p", name: "Grumbak", level: 17, characterClass: .mage, avatar: nil)
        mine.origin = .orc
        let waits: [(String, DiceBattleViewModel.LiveWait)] = [("live wait answer", .answer), ("live wait rival", .rival)]
        for (name, kind) in waits {
            var rival = FighterProfile(id: "o", name: "Daria", level: 12, characterClass: .warrior, avatar: "human_f_knight")
            rival.origin = .human
            let model = DiceBattleViewModel(
                appState: appState, attackerCharacterId: "p", defenderCharacterId: "o",
                attackerMaxHp: 220, defenderMaxHp: 210,
                opponentType: .pvp, dungeonRunId: nil,
                attackerProfile: mine, defenderProfile: rival
            )
            model.previewMatch = match
            model.previewWait = kind
            scene = name
            vm = model
            await wait(6)
            await hold(name)
            guard kind == .rival else {
                // He takes it up, and then I stand in the hall as well: whoever called has
                // the same Ready button as whoever was called (2027-01-01: he had none).
                model.previewAnswered()
                await wait(1)
                await hold("live call taken up")
                model.previewHall(.gathered)
                await wait(1.5)
                await hold("live hall gathered caller")
                model.cancel()
                vm = nil
                await wait(0.6)
                continue
            }
            // He comes. The scene of the wall stands at the roar for its picture.
            LiveDuelHall.previewHoldsAt = 5.2
            model.previewHall(.breaking)
            await wait(7)
            await hold("live hall he looks in")
            LiveDuelHall.previewHoldsAt = nil
            model.previewHall(.gathered)
            await wait(1.5)
            await hold("live hall gathered")
            model.previewHall(.gathered, ready: true)
            await wait(1.5)
            await hold("live hall ready mine")
            model.previewHall(.gathered, ready: true, rivalReady: true)
            await wait(1.5)
            await hold("live hall ready both")
            // He kept silent instead: he is taken, and his shadow stands on his stone.
            model.previewHall(.taken, ready: true, shadow: true)
            await wait(3.2)
            await hold("live hall taken")
            model.previewHall(.counting, ready: true, count: 2, shadow: true)
            await wait(1)
            await hold("live hall count")
            model.previewHall(nil)
            await wait(0.6)
            // The hall is gone: his card flies in, the curtain parts, the duel is on.
            model.previewArrive()
            await wait(1.2)
            stop("live rival arrives")
            var curtain = 0.0
            while model.versusBeat, curtain < 20 { await wait(0.1); curtain += 0.1 }
            await wait(1)
            model.table?.throwNow()
            var waited = 0.0
            while !model.choosing, waited < 15 { await wait(0.05); waited += 0.05 }
            await wait(1)
            model.previewRivalReady()
            await wait(0.5)
            await hold("live rival ready", model)
            model.previewRivalChooses()
            await wait(0.5)
            await hold("live rival chooses", model)
            model.cancel()
            vm = nil
            await wait(0.6)
        }
    }

    /// The hero's screen on a made-up bag.
    /// The lesson as the hero gets it: a rune just learnt, his Dice tab, the runes, the rune set.
    private func runeLesson() async {
        guard let hero = appState.currentCharacter, let bare = Self.firstRuneLoadout(isSet: false) else { return }
        let guide = GuideManager.shared
        let tab = DiceTabViewModel(appState: appState, characterId: hero.id)
        tab.data = bare
        guide.runeLearnt(heroId: hero.id, dice: bare)
        heroScreen = (0, HeroDetailView(diceVM: tab))
        await Self.lateScreen("rune lesson: the tab")
        heroScreen = (1, HeroDetailView(selectedTab: .dice, diceVM: tab))
        await Self.lateScreen("rune lesson: the face")
        tab.picking = (.attack, 0)
        await Self.lateScreen("rune lesson: the rune")
        guide.runeSet(.attack, face: 0)
        tab.picking = nil
        tab.data = Self.firstRuneLoadout(isSet: true)
        await Self.lateScreen("rune lesson: done")
        UserDefaults.standard.set(GameLanguage.ru.rawValue, forKey: GameLanguage.storageKey)
        await Self.lateScreen("rune lesson: done, in Russian")
        UserDefaults.standard.removeObject(forKey: GameLanguage.storageKey)
        heroScreen = nil
    }

    /// Level 3: one socket on the attack die, one rune learnt.
    private static func firstRuneLoadout(isSet: Bool) -> DiceLoadoutResponse? {
        let face = isSet ? "\"blade\"" : "null"
        let place = isSet ? "{\"die\":\"atk\",\"face\":0}" : "null"
        let json = """
        {"characterId":"mock","level":3,"class":"warrior","inMatch":false,
         "faces":["head","head","chest","chest","legs","legs"],
         "dice":{"atk":{"runes":[\(face),null,null,null,null,null],"sockets":1,"maxSockets":3,"nextSocketLevel":8,"used":\(isSet ? 1 : 0),"landChance":\(isSet ? 1.0 / 6 : 0)},
                 "grd":{"runes":[null,null,null,null,null,null],"sockets":0,"maxSockets":3,"nextSocketLevel":4,"used":0,"landChance":0}},
         "runes":[{"key":"blade","name":"Blade","desc":"This face hits 15% harder","asset":"rune-warrior-blade","die":"atk","tier":"lesser","owned":true,"socketed":\(place),"nodeKey":"a"},
                  {"key":"wrath","name":"Wrath","desc":"On hit: +1 Focus","asset":"rune-warrior-wrath","die":"atk","tier":"lesser","owned":false,"nodeKey":"b","nodeName":"Wrath","nodeCost":1},
                  {"key":"frenzy","name":"Frenzy","desc":"On hit: a second strike at 40%","asset":"rune-warrior-frenzy","die":"atk","tier":"path","owned":false,"nodeKey":"c","nodeName":"Frenzy","nodeCost":3}]}
        """
        return try? JSONDecoder().decode(DiceLoadoutResponse.self, from: Data(json.utf8))
    }

    private func heroScreens() async {
        var hero = MockData.character
        hero.characterName = "Degon"
        hero.avatar = "human_m_knight"
        hero.heroHall = "warcamp"
        // The Sage would stand over the picture with his advice.
        hero.statPoints = 0
        hero.currentHp = 380
        let bag = Self.heroBag
        let steps: [(name: String, view: HeroDetailView)] = [
            ("hero", HeroDetailView()),
            ("hero slot", HeroDetailView(pickedSlot: "gloves")),
            ("hero gains", HeroDetailView(gains: [
                HeroGain(name: "Max HP", amount: 124), HeroGain(name: "Strength", amount: 19), HeroGain(name: "Armor", amount: -18),
            ])),
            ("hero whole from map", HeroDetailView()),
        ]
        for (index, step) in steps.enumerated() {
            if index == steps.count - 1 { hero.currentHp = hero.maxHp; appState.heroPlace = .map }
            appState.currentCharacter = hero
            appState.cachedInventory = bag
            heroScreen = (index, step.view)
            await wait(5)
            await hold(step.name)
        }
        heroScreen = nil
        appState.heroPlace = .city
    }

    private static let heroBag: [Item] = {
        // id, type, rarity, art, endurance, worn in
        let things: [(String, String, String, String, Int, String?)] = [
            ("w1", "helmet", "rare", "helm_dragon_visage", 12, "helmet"), ("w2", "chest", "epic", "chest_titan_cuirass", 24, "chest"),
            ("w3", "legs", "uncommon", "legs_chain_leggings", 9, "legs"), ("w4", "amulet", "legendary", "amu_heart_of_eternity", 30, "amulet"),
            ("w5", "gloves", "uncommon", "glove_iron_gauntlets", 8, "gloves"), ("w6", "boots", "rare", "boot_windwalkers", 10, "boots"),
            ("w7", "ring", "common", "ring_copper", 4, "ring"), ("w8", "weapon", "uncommon", "wpn_steel_longsword", 14, "weapon"),
            ("w9", "relic", "uncommon", "acc_iron_shield", 9, "relic"), ("w10", "belt", "epic", "belt_warbrand", 18, "belt"),
            ("b1", "gloves", "epic", "fallen_piston_fists", 22, nil), ("b2", "helmet", "epic", "fallen_your_own_helm", 20, nil),
            ("b3", "boots", "epic", "fallen_gatehouse_greaves", 17, nil), ("b4", "gloves", "rare", "glove_inkstained", 5, nil),
            ("b5", "chest", "rare", "chest_plate_armor", 16, nil), ("b6", "gloves", "rare", "fallen_trollgrip", 15, nil),
            ("b7", "helmet", "rare", "fallen_sentinels_visor", 9, nil), ("b8", "weapon", "rare", "fallen_clockwork_wingblade", 12, nil),
        ]
        var rows = things.map { id, type, rarity, art, power, slot in
            #"{"id":"\#(id)","itemName":"\#(art)","itemType":"\#(type)","rarity":"\#(rarity)","itemLevel":14,"upgradeLevel":\#(slot == nil ? 0 : 6),"baseStats":{"end":\#(power)},"imageKey":"\#(art)","catalogId":"\#(art)","isEquipped":\#(slot != nil),"equippedSlot":\#(slot.map { "\"\($0)\"" } ?? "null")}"#
        }
        rows.append(#"{"id":"p1","itemName":"Health Potion","itemType":"consumable","rarity":"common","itemLevel":1,"quantity":2,"consumableType":"health_potion_medium","imageKey":"health_potion_medium"}"#)
        do {
            return try JSONDecoder().decode([Item].self, from: Data("[\(rows.joined(separator: ","))]".utf8))
        } catch {
            write("[hero] \(error)")
            return []
        }
    }()

    // MARK: The bag as a grid

    /// The board alone over the armory, as it stands under the hero, and its window over it.
    private func bagScreen(_ vm: InventoryViewModel) -> some View {
        ZStack {
            ScreenBackdrop(image: "bg-armory")
            ScrollView {
                BagGridView(vm: vm, equipped: vm.equippedBySlot, wearer: appState.currentCharacter?.characterClass)
                    .padding(.vertical, LayoutConstants.spaceLG)
            }
            if let stuck = vm.noRoomItem {
                BagNoRoomWindow(vm: vm, item: stuck)
            }
        }
    }

    private func bagScreens() async {
        var hero = MockData.character
        hero.characterName = "Degon"
        hero.avatar = "human_m_knight"
        hero.heroHall = "warcamp"
        hero.statPoints = 0
        hero.gold = 2600
        appState.currentCharacter = hero
        let helm = "s1"
        // name, things left out of the full bag, what lies at the feet and what would let it in
        let steps: [(name: String, without: Set<String>, loose: [BagGrid.Loose], opens: Bool)] = [
            ("bag", ["g9", "g10", helm], [], false),
            ("bag feet", [], [BagGrid.Loose(id: helm, repack: false, junk: nil)], false),
            ("bag no room", [], [BagGrid.Loose(id: helm, repack: false, junk: BagGrid.Junk(count: 2, gold: 85))], true),
            ("bag repack", ["g9"], [BagGrid.Loose(id: helm, repack: true, junk: nil)], true),
        ]
        for (index, step) in steps.enumerated() {
            let things = Self.gridBag.filter { !step.without.contains($0.id) }
            appState.cachedInventory = things
            appState.cachedBag = BagGrid(cols: 6, rows: 5, maxRows: 12, nextRowPrice: 2000, looseMax: 6, loose: step.loose)
            let model = InventoryViewModel(appState: appState)
            model.items = things
            if step.opens { model.offerNoRoom() }
            bagPage = (index, model)
            await wait(4)
            await hold(step.name)
        }
        bagPage = nil
        // The same bag where the player meets it: under the hero.
        appState.cachedInventory = Self.gridBag.filter { !["g9", "g10", helm].contains($0.id) }
        appState.cachedBag = BagGrid(cols: 6, rows: 5, maxRows: 12, nextRowPrice: 2000, looseMax: 6, loose: [])
        heroScreen = (0, HeroDetailView())
        await wait(5)
        await hold("bag on hero")
        heroScreen = nil
        appState.cachedBag = nil
    }

    /// A bag of five rows, every cell taken: each size, each rarity, a +N, a 2H, a stack. `s1` has no cell.
    private static let gridBag: [Item] = {
        // id, type, rarity, art, endurance, +N, two-handed, cell and size (x, y, w, h); x nil = no cell
        let things: [(String, String, String, String, Int, Int, Bool, Int?, Int, Int, Int)] = [
            ("w1", "helmet", "rare", "helm_dragon_visage", 12, 6, false, nil, 0, 2, 2),
            ("w2", "chest", "uncommon", "chest_plate_armor", 14, 6, false, nil, 0, 2, 3),
            ("w3", "weapon", "uncommon", "wpn_rusty_sword", 9, 2, false, nil, 0, 1, 3),
            ("g1", "weapon", "legendary", "wpn_worldbreaker", 40, 0, true, 0, 0, 2, 3),
            ("g2", "weapon", "rare", "wpn_steel_longsword", 16, 5, false, 2, 0, 1, 3),
            ("g3", "chest", "epic", "chest_titan_cuirass", 24, 0, false, 3, 0, 2, 3),
            ("g4", "weapon", "uncommon", "wpn_iron_dagger", 6, 0, false, 5, 0, 1, 2),
            ("g5", "ring", "common", "ring_copper", 2, 0, false, 5, 2, 1, 1),
            ("g6", "helmet", "legendary", "fallen_your_own_helm", 30, 10, false, 0, 3, 2, 2),
            ("g7", "gloves", "rare", "glove_inkstained", 5, 0, false, 2, 3, 2, 2),
            ("g8", "belt", "epic", "belt_warbrand", 18, 0, false, 4, 3, 2, 1),
            ("g10", "amulet", "legendary", "amu_heart_of_eternity", 30, 0, false, 5, 4, 1, 1),
            ("s1", "helmet", "epic", "fallen_sentinels_visor", 20, 0, false, nil, 0, 2, 2),
        ]
        var rows = things.map { id, type, rarity, art, power, plus, twoHanded, x, y, w, h in
            let worn = id.hasPrefix("w")
            let cell = x.map { "\"x\":\($0),\"y\":\(y)" } ?? "\"x\":null,\"y\":null"
            let spot = #"{\#(cell),"w":\#(w),"h":\#(h)}"#
            return #"{"id":"\#(id)","itemName":"\#(art)","itemType":"\#(type)","rarity":"\#(rarity)","itemLevel":14,"upgradeLevel":\#(plus),"baseStats":{"end":\#(power)},"imageKey":"\#(art)","catalogId":"\#(art)","isEquipped":\#(worn),"equippedSlot":\#(worn ? "\"\(type)\"" : "null"),"isTwoHanded":\#(twoHanded),"bagSpot":\#(spot)}"#
        }
        rows.append(#"{"id":"g9","itemName":"Health Potion","itemType":"consumable","rarity":"common","itemLevel":1,"quantity":2,"consumableType":"health_potion_medium","imageKey":"health_potion_medium","bagSpot":{"x":4,"y":4,"w":1,"h":1}}"#)
        do {
            return try JSONDecoder().decode([Item].self, from: Data("[\(rows.joined(separator: ","))]".utf8))
        } catch {
            write("[bag] \(error)")
            return []
        }
    }()

    // MARK: Who of the bosses is beaten

    @ViewBuilder
    private func supportScreen(_ page: Int) -> some View {
        switch page {
        case 2: NavigationStack { SettingsDetailView(opening: .help) }
        case 3: SupportLetterScreen()
        default: NavigationStack { SettingsDetailView(opening: .support) }
        }
    }

    /// The row on the first lap, all down, half of them risen; then the dungeon's page on both laps.
    @ViewBuilder
    private func bossMarksScreen(_ page: Int) -> some View {
        let dungeon = DungeonInfo.trainingCamp, all = Set(1...dungeon.totalBosses)
        switch page {
        case 0:
            let rows: [(String, Set<Int>, Set<Int>, Int, Int)] = [
                ("First lap, two beaten", [1, 2], [1, 2], 3, 3),
                ("First lap, a beaten one looked at", [1, 2, 3, 4], [1, 2, 3, 4], 5, 2),
                ("All beaten", all, all, 10, 10),
                ("Refilled", [], all, 10, 1),
                ("Refilled, three beaten again", [2, 5, 9], all, 10, 1),
            ]
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
                ForEach(rows, id: \.0) { row in
                    Text(row.0).font(DarkFantasyTheme.body).foregroundStyle(DarkFantasyTheme.textSecondary)
                    WorldBossRow(bosses: dungeon.bosses, slain: row.1, beaten: row.2, met: row.3, shown: row.4) { _ in }
                }
            }
            .padding(LayoutConstants.spaceMD)
            .forgedPanel()
            .padding(.horizontal, LayoutConstants.screenPadding)
        case 1: DungeonInfoSheet(dungeon: dungeon, defeatedCount: 3)
        case 2: DungeonInfoSheet(dungeon: dungeon, defeatedCount: 10)
        default: DungeonInfoSheet(dungeon: dungeon.withLoot(Self.campLoot), defeatedCount: 3, slainPlaces: [2, 5, 9])
        }
    }

    /// The camp's drops as the server sends them.
    private static let campLoot: DungeonLootTable? = {
        let things: [(Int, Int, String, String, String, String)] = [
            (1, 25, "Practice Wraps", "gloves", "common", "glove_cloth_wraps"), (2, 25, "Rusty Blade", "weapon", "common", "wpn_rusty_sword"),
            (3, 15, "Venom Vial", "relic", "uncommon", "loot-venom-vial"), (4, 20, "Bone Shield", "accessory", "uncommon", "loot-bone-shield"),
            (5, 10, "Fire Scroll", "relic", "uncommon", "loot-fire-scroll"), (6, 15, "Mage Wand", "weapon", "rare", "loot-mage-wand"),
            (6, 5, "Arcane Scroll", "relic", "rare", "loot-arcane-scroll"),
        ]
        let drops = things.map { floor, chance, name, type, rarity, art in
            #"{"floor":\#(floor),"chance":\#(chance),"name":"\#(name)","type":"\#(type)","rarity":"\#(rarity)","level":\#(floor),"imageKey":"\#(art)"}"#
        }
        return decoded(#"{"dungeonId":"training_camp","gearChance":20,"finalGearChance":75,"drops":[\#(drops.joined(separator: ","))]}"#)
    }()

    // MARK: Bot or player

    private static let owners: [(id: String, name: String, look: String, cls: String, level: Int, isBot: Bool)] = [
        ("o-bot", "Mortessa Cloudgrave", "orc_f_war_queen", "warrior", 9, true),
        ("o-player", "Oakhorn", "dogfolk_m_ram_druid", "rogue", 50, false),
        ("o-bot2", "Grumbak", "demon_m_inferno_lord", "mage", 27, true),
        ("o-player2", "Vexara", "", "tank", 38, false),
        ("o-bot3", "Zhura Cloudgrave", "", "rogue", 50, true),
    ]

    private static func decoded<T: Decodable>(_ json: String) -> T? {
        do { return try JSONDecoder().decode(T.self, from: Data(json.utf8)) } catch { write("[owners] \(error)"); return nil }
    }

    private func cacheOwners() {
        for who in Self.owners.prefix(2) {
            let json = #"{"id":"\#(who.id)","characterName":"\#(who.name)","isBot":\#(who.isBot),"isOnline":\#(who.id != "o-player"),"avatar":"\#(who.look)","class":"\#(who.cls)","origin":"orc","level":\#(who.level),"prestigeLevel":0,"currentHp":850,"maxHp":850,"pvpRating":1480,"pvpWins":41,"pvpLosses":22}"#
            guard var profile: OpponentProfile = Self.decoded(json) else { continue }
            profile.equipment = Self.heroBag.filter { $0.isEquipped == true }
            cache.cacheOpponentProfile(characterId: who.id, profile: profile)
        }
    }

    @ViewBuilder
    private func ownerScreen(_ page: Int) -> some View {
        let looks = Self.owners.map { $0.look.isEmpty ? "null" : "\"\($0.look)\"" }
        if page == 2 {
            let entries = Self.owners.enumerated().compactMap { i, who -> LeaderboardEntry? in
                Self.decoded(#"{"characterId":"\#(who.id)","characterName":"\#(who.name)","isBot":\#(who.isBot),"isOnline":\#(who.id != "o-player"),"avatar":\#(looks[i]),"class":"\#(who.cls)","level":\#(who.level),"value":\#(2140 - i * 60),"rank":\#(i + 1)}"#)
            }
            VStack(spacing: 6) {
                LeaderboardPodium(entries: Array(entries.prefix(3)), valueKind: .rating, myCharacterId: nil, onTap: { _ in })
                ForEach(entries) { LeaderboardRowView(entry: $0, isSelf: false, valueKind: .rating) {} }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        } else {
            let rivals = Self.owners.prefix(4).enumerated().compactMap { i, who -> Opponent? in
                Self.decoded(#"{"id":"\#(who.id)","characterName":"\#(who.name)","isBot":\#(who.isBot),"isOnline":\#(who.id != "o-player"),"avatar":\#(looks[i]),"class":"\#(who.cls)","origin":"orc","level":\#(who.level),"pvpRating":1480,"pvpWins":1,"pvpLosses":1,"maxHp":850,"odds":{"win":34,"attack":96,"yourAttack":81,"courage":{"heroBlow":28,"foeBlow":-22}}}"#)
            }
            if page == 3, rivals.count > 1 {
                ArenaVersusPanel(character: MockData.character, opponent: rivals[1], winChance: 52, onClose: {}, onOpenRival: {})
                    .padding(.horizontal, LayoutConstants.screenPadding)
            } else {
                LazyVGrid(columns: [GridItem(), GridItem()], spacing: LayoutConstants.spaceLG) {
                    ForEach(rivals) { rival in
                        if page == 0 {
                            ArenaDeckCard(opponent: rival, winChance: 52, isCurrent: true)
                                .aspectRatio(1 / ArenaDeckCard.aspect, contentMode: .fit)
                        } else {
                            DuelStageCard(profile: FighterProfile(opponent: rival), mirrored: true)
                        }
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
            }
        }
    }

    /// A conversation with Daria: letters and the fights the two had, over four days;
    /// the widest numbers a fight can carry; fights with not one letter.
    private func threadModel(_ page: Int) -> GuildHallViewModel {
        let me = MockData.character.id
        let her = "o-player"
        func ago(_ hours: Double) -> String {
            ISO8601DateFormatter().string(from: Date().addingTimeInterval(-hours * 3600))
        }
        func letter(_ id: String, mine: Bool, _ words: String, quick: String? = nil, hours: Double) -> DirectMessageItem {
            DirectMessageItem(id: id, senderId: mine ? me : her, content: words, isQuick: quick != nil, quickId: quick,
                              isRead: true, createdAt: ago(hours))
        }
        func fight(_ id: String, _ outcome: String, _ kind: String, mine: Bool, rating: Int, gold: Int?, hours: Double) -> ThreadFight {
            ThreadFight(id: id, outcome: outcome, kind: kind, mine: mine, ratingChange: rating, gold: gold, playedAt: ago(hours))
        }
        let model = GuildHallViewModel(characterId: me, appState: appState)
        model.selectedTab = .scrolls
        model.activeThreadCharacterId = her
        model.activeThreadCharacterName = "Daria"
        model.activeThreadCharacterAvatar = "human_f_knight"
        model.activeThreadCharacterClass = "warrior"
        model.threadLoadState = .loaded
        switch page {
        case 0:
            model.relationshipStats = RelationshipStats(
                friendshipStatus: "accepted", pvp: PvpHeadToHead(totalBattles: 5, wins: 3, losses: 2, draws: 0, lastBattleAt: nil))
            model.threadFights = [
                fight("f1", "lost", "ranked", mine: false, rating: -14, gold: nil, hours: 76),
                fight("f2", "won", "revenge", mine: true, rating: 18, gold: 210, hours: 51),
                fight("f3", "won", "ranked", mine: true, rating: 16, gold: 185, hours: 3),
                fight("f4", "lost", "challenge", mine: true, rating: -12, gold: nil, hours: 1),
                fight("f5", "won", "friendly", mine: false, rating: 0, gold: 0, hours: 0.2),
            ]
            model.activeThread = [
                letter("l1", mine: false, "Good game!", quick: "gg", hours: 50),
                letter("l2", mine: true, "You fight like a drowned rat.", hours: 27),
                letter("l3", mine: false, "Rematch?", quick: "rematch", hours: 2),
            ]
        case 1:
            model.relationshipStats = RelationshipStats(
                friendshipStatus: "none", pvp: PvpHeadToHead(totalBattles: 4, wins: 2, losses: 1, draws: 1, lastBattleAt: nil))
            model.threadFights = [
                fight("w1", "won", "ranked", mine: true, rating: 128, gold: 124_800, hours: 30),
                fight("w2", "lost", "ranked", mine: false, rating: -128, gold: nil, hours: 29),
                fight("w3", "draw", "challenge", mine: false, rating: 0, gold: nil, hours: 5),
                fight("w4", "won", "challenge", mine: false, rating: 32, gold: 99_999, hours: 0.5),
            ]
            model.activeThread = [letter("l4", mine: true, "Again.", hours: 28)]
        default:
            model.relationshipStats = RelationshipStats(
                friendshipStatus: "none", pvp: PvpHeadToHead(totalBattles: 2, wins: 0, losses: 2, draws: 0, lastBattleAt: nil))
            model.threadFights = [
                fight("o1", "lost", "ranked", mine: false, rating: -21, gold: nil, hours: 400 * 24),
                fight("o2", "lost", "revenge", mine: false, rating: -19, gold: nil, hours: 20),
            ]
        }
        return model
    }

    /// Rivals' profiles: a cutout, a wounded one, horns, a bot with no look of his own.
    private func rivals() async {
        appState.currentCharacter = MockData.character
        for id in cacheRivals() {
            rival = id
            await wait(6)
            await hold("rival \(id)")
        }
        rival = nil
    }

    @discardableResult
    private func cacheRivals() -> [String] {
        let cast: [(id: String, name: String, look: String, hall: String, nest: String, hp: Int)] = [
            ("r-knight", "Vexara", "orc_f_war_queen", "war-chamber", "", 850),
            ("r-horns", "Mortessa the Unforgiven", "demon_m_inferno_lord", "warcamp", "The Widow's Seam", 210),
            ("r-ram", "Oakhorn", "dogfolk_m_ram_druid", "", "", 850), ("r-bot", "Grub", "", "", "", 640),
        ]
        for who in cast {
            var json = #"{"id":"\#(who.id)","characterName":"\#(who.name)","class":"warrior","origin":"orc","level":27,"prestigeLevel":1,"currentHp":\#(who.hp),"maxHp":850,"pvpRating":1480,"pvpWins":41,"pvpLosses":22"#
            for (key, value) in [("avatar", who.look), ("heroHall", who.hall), ("diceNestName", who.nest)] where !value.isEmpty {
                json += #","\#(key)":"\#(value)""#
            }
            do {
                var profile = try JSONDecoder().decode(OpponentProfile.self, from: Data((json + "}").utf8))
                profile.equipment = Self.heroBag.filter { $0.isEquipped == true }
                cache.cacheOpponentProfile(characterId: who.id, profile: profile)
            } catch { Self.write("[rival] \(error)") }
        }
        return cast.map(\.id)
    }

    /// Nine moments side by side: a runner's picture comes seconds late, these stand still.
    private func coffinScreen(_ page: Int) -> some View {
        let info = ArenaSpoilsInfo(
            rivalName: "Mordecai Bonegrinder", rivalLevel: 18, rivalClass: .rogue, rivalSkinKey: "dogfolk_m_rat_cutpurse", rivalSeed: "o",
            ratingAfter: nil, firstWin: FirstWinMultipliers(gold: 2, xp: 2), holdsFirstWinRoom: false, onViewRival: nil)
        return GeometryReader { geo in
            let cell = CGSize(width: geo.size.width / 3, height: geo.size.height / 3)
            ForEach(0..<9, id: \.self) { i in
                Group {
                    if page == 0 {
                        RivalCoffin(info: info, height: 244, start: .now,
                                    held: [0.12, 0.5, 0.85, 0.94, 1.13, 1.28, 1.48, 1.72, CoffinBeat.end][i])
                            .scaleEffect(0.72)
                    } else {
                        VictoryEmblem(art: coffinEmblem, tally: DuelTally(rounds: 7, dealt: 1240, taken: 386),
                                      t: [1.8, 2.1, 2.44, 2.65, 3.1, 3.5, 3.7, 3.85, 4.1][i], still: false, counting: false)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(1 / 3)
                    }
                }
                .frame(width: cell.width, height: cell.height)
                .position(x: cell.width * (CGFloat(i % 3) + 0.5), y: cell.height * (CGFloat(i / 3) + 0.5))
            }
        }
    }

    private static let defeatPages = ["arms come down", "the coffin", "arms whole", "over the rim", "nailed", "left, still"]
    /// The emblem's seconds of the first two pages, nine to a page.
    private static let defeatMoments = [
        [0.75, 1.02, 1.3, 1.9, 2.3, 2.62, 2.85, 3.05, 3.25],
        [3.36, 3.44, 3.5, 3.56, 3.7, 3.86, 4.02, 4.16, 4.22],
    ]

    /// Nine moments side by side, as for the coffin; then single moments at full size.
    @ViewBuilder
    private func defeatScreen(_ page: Int) -> some View {
        let tally = DuelTally(rounds: 7, dealt: 386, taken: 1240)
        if page < Self.defeatMoments.count {
            GeometryReader { geo in
                let cell = CGSize(width: geo.size.width / 3, height: geo.size.height / 3)
                ForEach(0..<9, id: \.self) { i in
                    DefeatEmblem(art: defeatEmblem, tally: tally, t: Self.defeatMoments[page][i], still: false)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(1 / 3)
                        .frame(width: cell.width, height: cell.height)
                        .position(x: cell.width * (CGFloat(i % 3) + 0.5), y: cell.height * (CGFloat(i / 3) + 0.5))
                }
            }
            .ignoresSafeArea()
        } else if page < 5 {
            DefeatEmblem(art: defeatEmblem, tally: tally, t: [2.62, 3.12, 3.6][page - 2], still: false)
                .ignoresSafeArea()
        } else {
            DefeatEmblem(art: defeatEmblem, tally: tally, t: 3, still: true, forfeited: true)
                .ignoresSafeArea()
        }
    }

    /// The end of a lost fight as the duel shows it, the whole overlay with its clock held at
    /// one second after another (`DuelFinaleOverlay.previewHoldsAt`): a runner's picture comes
    /// seconds late, and this end is dark by then. The knell is 1.55 s in.
    private func defeat() async {
        var hero = FighterProfile(id: "p", name: "Grumbak", level: 17, characterClass: .mage, avatar: nil)
        hero.origin = .orc
        var rival = FighterProfile(id: "o", name: "Vexara", level: 18, characterClass: .tank, avatar: nil)
        rival.origin = .demon
        for (i, held) in [2.3, 2.6, 3.6, 4.2, 4.6, 5.1, 5.5, 5.85].enumerated() {
            DuelFinaleOverlay.previewHoldsAt = held
            ending = DuelFinaleOverlay(
                finale: .init(won: false, loser: .player, forfeited: i == 3), loser: hero, winner: rival, startFrame: nil,
                tally: DuelTally(rounds: 7, dealt: 386, taken: 1240),
                dice: DiceLook(skin: .dragonHoard, characterClass: .mage))
            await Self.lateScreen("defeat live \(held)")
            ending = nil
            await wait(0.4)
        }
        DuelFinaleOverlay.previewHoldsAt = nil
    }

    /// The finale alone, in the time a real one takes.
    private func victory(isBoss: Bool) async {
        var hero = FighterProfile(id: "p", name: "Grumbak", level: 17, characterClass: .mage, avatar: nil)
        hero.origin = .orc
        var rival = FighterProfile(id: "o", name: "Vexara", level: 18, characterClass: .tank, avatar: nil)
        rival.origin = .demon
        let name = isBoss ? "victory boss" : "victory"
        let boss = isBoss ? DungeonInfo.all.first?.bosses.last : nil
        // One run per picture: a screenshot on a slow runner outlasts the beat after it.
        for beat in [2.0, 2.7, 3.2, 5.6] {
            ending = DuelFinaleOverlay(
                finale: .init(won: true, loser: .enemy), loser: rival, winner: hero, startFrame: nil,
                tally: DuelTally(rounds: 7, dealt: 1240, taken: 386),
                dice: DiceLook(skin: .dragonHoard, characterClass: .mage),
                boss: boss.map { BossFinale(boss: $0, dungeonId: "training_camp", counting: beat > 5) },
                carriesRival: !isBoss)
            await wait(beat)
            stop("\(name) \(beat)")
            await wait(6)
            ending = nil
            await wait(0.4)
        }
    }

    /// The blows themselves need the server; the stands do not.
    private func guards(_ name: String, _ model: DiceBattleViewModel) async {
        model.clockPaused = true
        let hp = #""hp":{"p":180,"o":170}"#
        func stance(_ side: String, _ focus: Int) -> String { #"{"t":"stance","side":"\#(side)","focus":\#(focus),\#(hp)}"# }
        func blow(_ from: String, _ out: String, _ zone: String = "chest") -> String {
            #"{"t":"strike","from":"\#(from)","die":"a","out":"\#(out)","dmg":\#(out == "blocked" ? 0 : 24),"zone":"\#(zone)","guard":"\#(zone)","opens":false,"halved":false,"runes":[],"heal":0,\#(hp)}"#
        }
        await wait(2)
        stop("\(name) fall")
        await model.previewPlay("[\(stance("p", 2)),\(stance("o", 5))]")
        await wait(1.2)
        // The rival's row is full now: it flares.
        await model.previewPlay("[\(stance("o", 5)),\(stance("p", 3))]")
        // A slow camera hears the next stop only when it is done with the last picture,
        // and the film is cut by when it heard: let it catch up first.
        await hold("\(name) fell")
        stop("\(name) blows")
        await model.previewPlay("[\(blow("p", "blocked", "head")),\(blow("o", "blocked", "head"))]")
        await wait(0.5)
        await model.previewPlay("[\(blow("p", "hit")),\(blow("o", "hit"))]")
        await wait(0.5)
        await model.previewPlay("[\(blow("p", "blocked", "legs")),\(blow("o", "blocked", "legs"))]")
        await hold("\(name) done")
    }

    /// What a rune's blow comes to, whether the strike names it, and what it gives after.
    private static let runeBlows: [String: (out: String, isNamed: Bool, gifts: [(fx: String, value: Int)])] = [
        "wrath": ("hit", false, [("focus", 1)]), "blade": ("hit", true, []), "frenzy": ("hit", true, []),
        "headsman": ("crit", true, []), "beast": ("crit", true, []), "dagger": ("pierce", true, []),
        "bloodletting": ("hit", false, [("bleed", 6)]), "shadowstrike": ("crit", true, []),
        "venom": ("hit", false, [("poison", 7)]), "reaper": ("crit", true, []), "spark": ("hit", true, []),
        "flame": ("hit", false, [("burn", 8)]), "meteor": ("crit", true, []), "ram": ("hit", true, []),
        "challenge": ("hit", true, [("taunt", 1)]), "earthshatter": ("hit", false, [("stun", 1)]),
        "mail": ("hit", true, []), "endurance": ("blocked", true, [("heal", 22)]),
        "bulwark": ("blocked", true, [("heal", 13), ("focus", 1)]), "oath": ("hit", true, []),
        "evasion": ("blocked", true, [("focus", 2)]), "smoke": ("miss", true, []),
        "riposte": ("blocked", true, [("counter", 31)]), "vanish": ("miss", true, [("focus", 1)]),
        "barrier": ("hit", true, []), "mirror": ("blocked", true, [("reflect", 26)]), "frost": ("hit", false, [("freeze", 1)]),
        "stone": ("hit", true, []), "thorns": ("hit", false, [("reflect", 9)]), "fortify": ("blocked", true, [("heal", 26)]),
        "wall": ("hit", true, []), "unbreakable": ("hit", true, []), "bastion": ("hit", true, [("reflect", 14)]),
        "mana": ("", false, [("focus", 1)]), "flow": ("", false, [("focus", 1)]), "time": ("", false, [("focus", 1)]),
    ]

    private func spirits(_ name: String, _ model: DiceBattleViewModel) async {
        model.clockPaused = true
        let isFirst = name == "spirits-one"
        let yours = isFirst ? ["wrath", "blade", "frenzy", "headsman", "beast", "mail", "endurance", "bulwark", "oath"]
            : ["mana", "flow", "time", "spark", "flame", "meteor", "barrier", "mirror", "frost"]
        let theirs = isFirst ? ["ram", "challenge", "earthshatter", "stone", "thorns", "fortify", "wall", "unbreakable", "bastion"]
            : ["dagger", "bloodletting", "shadowstrike", "venom", "reaper", "evasion", "smoke", "riposte", "vanish"]
        await hold(name)
        Self.write(String(format: "[beat] white %.3f 0 0 0 0", Date().timeIntervalSince1970))
        isWhite = true
        await wait(1.5)
        isWhite = false
        await wait(1)
        for (side, runes) in [("p", yours), ("o", theirs)] {
            for rune in runes {
                guard let spirit = RuneSpirit(rune), let blow = Self.runeBlows[rune] else { continue }
                await land(rune, by: spirit.strikes ? side : side == "p" ? "o" : "p", out: blow.out,
                           named: blow.isNamed ? [rune] : [], gifts: blow.gifts.map { (rune, side, spirit.strikes, $0.fx, $0.value) }, model)
            }
        }
        // Two spirits in one blow: both names, and the answer.
        if isFirst {
            await land("headsman-into-bastion", by: "p", out: "crit", named: ["headsman", "bastion"], gifts: [("bastion", "o", false, "reflect", 21)], model)
        } else {
            await land("dagger-into-barrier", by: "o", out: "pierce", named: ["dagger", "barrier"], gifts: [], model)
        }
        await hold("\(name) done")
    }

    private func shouts(_ model: DiceBattleViewModel) async {
        model.clockPaused = true
        let store = UserDefaults.standard, kept = store.string(forKey: GameLanguage.storageKey)
        for language in GameLanguage.allCases {
            store.set(language.rawValue, forKey: GameLanguage.storageKey)
            model.previewCries([.player: (.crit, 0), .enemy: (.guarded, 0)])
            await wait(2)
            await hold("shouts \(language.rawValue) short")
            // The widest rows either of them has.
            model.previewCries([.player: (.hurt, 1), .enemy: (.ahead, 0)])
            await wait(2)
            await hold("shouts \(language.rawValue) long")
            model.previewCries([:])
            guard let last = HeroShouts.book(of: .human)[.fallen]?.first, let loser = model.defenderProfile else { continue }
            ending = DuelFinaleOverlay(
                finale: .init(won: true, loser: .enemy), loser: loser, winner: model.attackerProfile, startFrame: model.portraitFrames[.enemy],
                tally: DuelTally(rounds: 7, dealt: 1240, taken: 386), dice: DiceLook(skin: .dragonHoard, characterClass: .warrior),
                lastWords: .init(line: NPCLine(last.words(in: language), spoken: [], language: language), track: nil, seconds: 240))
            await wait(4)
            await hold("shouts \(language.rawValue) last words")
            ending = nil
            await wait(1)
        }
        // The same in the time it takes: a blow that lands is shouted over, then the end.
        Self.write(String(format: "[beat] white %.3f 0 0 0 0", Date().timeIntervalSince1970))
        isWhite = true
        await wait(1.5)
        isWhite = false
        await wait(1)
        await land("shout-blow", by: "p", out: "crit", named: ["headsman"], gifts: [], model)
        await wait(2)
        if let frame = model.portraitFrames[.enemy] {
            Self.write(String(format: "[beat] shout-last %.3f %.1f %.1f %.1f %.1f", Date().timeIntervalSince1970,
                              frame.midX, frame.midY, frame.width, UIScreen.main.bounds.width))
        }
        await model.previewEnd(won: true)
        await wait(10)
        if let kept { store.set(kept, forKey: GameLanguage.storageKey) } else { store.removeObject(forKey: GameLanguage.storageKey) }
        stop("shouts done")
        await wait(3)
    }

    /// One made-up blow. `[beat] <name> <when it landed> <portrait's middle x, y> <its width> <the screen's>`
    /// is for `scripts/film_frames.py`: no picture is taken, the film is cut there.
    private func land(_ name: String, by striker: String, out: String, named: [String],
                      gifts: [(rune: String, side: String, strikes: Bool, fx: String, value: Int)], _ model: DiceBattleViewModel) async {
        let hp = #""hp":{"p":180,"o":170}"#
        var events = gifts.map {
            #"{"t":"rune","side":"\#($0.side)","die":"\#($0.strikes ? "a" : "d")","rune":"\#($0.rune)","fx":"\#($0.fx)","value":\#($0.value),"focus":\#(min(5, 2 + $0.value)),\#(hp)}"#
        }
        let lands = out == "hit" || out == "crit" || out == "pierce"
        if !out.isEmpty {
            let runes = named.map { "\"\($0)\"" }.joined(separator: ",")
            events.insert(#"{"t":"strike","from":"\#(striker)","die":"a","out":"\#(out)","dmg":\#(lands ? out == "crit" ? 84 : 46 : 0),"zone":"chest","guard":"\#(lands ? "head" : "chest")","opens":false,"halved":false,"runes":[\#(runes)],"heal":0,\#(hp)}"#, at: 0)
        }
        // A waking rune shows itself over its owner, a blow over the one it is meant for.
        let side: DuelSide = out.isEmpty ? (gifts.first?.side == "p" ? .player : .enemy) : striker == "p" ? .enemy : .player
        let json = "[\(events.joined(separator: ","))]"
        model.stands?.clear()
        let played = Task { await model.previewPlay(json) }
        if !out.isEmpty {
            for stage in [DiceBattleViewModel.StrikeShield.Stage?.none, .up] {
                var waited = 0.0
                while model.strikeShield?.stage == stage, waited < 8 { await wait(0.004); waited += 0.004 }
            }
        }
        if let frame = model.portraitFrames[side] {
            Self.write(String(format: "[beat] %@ %.3f %.1f %.1f %.1f %.1f", name, Date().timeIntervalSince1970,
                              frame.midX, frame.midY, frame.width, UIScreen.main.bounds.width))
        }
        await played.value
        await wait(0.5)
    }

    private func crowd(_ model: DiceBattleViewModel) async {
        model.clockPaused = true
        for (side, name) in [(DuelSide.player, "yours"), (.enemy, "theirs")] {
            model.stands?.react(from: side, landed: true, crit: true)
            await wait(0.5)
            stop("crowd crit \(name)")
            await wait(0.4)
            Task { await model.pelt(side == .player ? .enemy : .player) }
            await wait(1.1)
            stop("crowd greens \(name)")
            await wait(4)
        }
        model.stands?.react(from: .player, landed: false, crit: false)
        await wait(0.5)
        stop("crowd block")
        await wait(3)
        model.stands?.celebrate(.player)
        model.finale = .init(won: true, loser: .enemy)
        await wait(3)
        stop("crowd victory")
        // A slow runner takes its picture ten seconds and more after the word.
        await wait(20)
    }

    /// The clock stands still until the slow camera has taken its picture.
    private func hold(_ name: String, _ model: DiceBattleViewModel) async {
        model.clockPaused = true
        stop(name)
        await wait(9)
        model.clockPaused = false
    }

    /// How many pictures the walk has asked for.
    @MainActor private static var pictures = 0

    private func stop(_ name: String) { Self.write("[tour] \(name)") }

    /// A stop that holds the screen until its picture is taken (`TOUR_ACK` of
    /// `scripts/living_tour.py`): a slow runner needs a minute and more for one.
    private func hold(_ name: String) async {
        stop(name)
        guard let path = ProcessInfo.processInfo.environment["TOUR_ACK"] else { return await wait(5) }
        for _ in 0..<360 {
            await wait(0.5)
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= Self.pictures { return }
        }
    }

    private func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    // MARK: The rolls

    private static func strike(_ out: String, _ expected: Int, opens: Bool = false) -> String {
        #"{"out":"\#(out)","expected":\#(expected),"miss_chance":0,"opens":\#(opens),"halved":false}"#
    }

    private static func side(_ id: String, hp: Int, max: Int, focus: Int, atk: String, grd: String? = nil, opened: Bool, boss: Bool = false, dots: String = "[]") -> String {
        #"{"id":"\#(id)","hp":\#(hp),"max_hp":\#(max),"focus":\#(focus),"atk":\#(atk),"grd":\#(grd ?? "[null,null,null,null,null,null]"),"opened":\#(opened),"stunned":false,"frozen":false,"dots":\#(dots),"boss":\#(boss)}"#
    }

    private static func match(_ name: String) -> DiceMatchView? {
        let bare = "[null,null,null,null,null,null]"
        let isBoss = name == "boss", isOpen = name == "open", isBroken = name == "broken"
        let focus = isOpen ? 5 : isBoss ? 4 : isBroken || name == "runes-window" ? 3 : 1
        // Faces: 0-1 head, 2-3 body, 4-5 legs. The rolls below show faces 4, 4 and 4, 2.
        let runes: [String]? = [
            "runes": [#"[null,"mage.spark",null,null,"mage.flame",null]"#, #"[null,null,"mage.barrier",null,"mage.frost",null]"#,
                      #"[null,null,null,null,"rogue.venom",null]"#, #"[null,null,"warrior.endurance",null,null,null]"#],
            "runes-window": [#"[null,"mage.spark",null,null,"mage.flame",null]"#, #"[null,null,"mage.barrier",null,"mage.frost",null]"#,
                             #"[null,null,null,null,"rogue.venom",null]"#, #"[null,null,"warrior.endurance",null,null,null]"#],
            // The great ones of the two classes in it lie on the faces that are up.
            "spirits-one": [#"[null,null,null,null,"warrior.beast",null]"#, #"[null,null,null,null,"warrior.oath",null]"#,
                            #"[null,null,null,null,"tank.earthshatter",null]"#, #"[null,null,"tank.bastion",null,null,null]"#],
            "shouts": [#"[null,null,null,null,"warrior.headsman",null]"#, bare, #"[null,null,null,null,"rogue.venom",null]"#, bare],
            "spirits-two": [#"[null,null,null,null,"mage.meteor",null]"#, #"[null,null,null,null,"mage.time",null]"#,
                            #"[null,null,null,null,"rogue.reaper",null]"#, #"[null,null,"rogue.vanish",null,null,null]"#],
            "runes-great": [#"[null,null,null,null,"warrior.beast",null]"#, #"[null,null,null,null,"mage.time",null]"#,
                            #"[null,null,null,null,"tank.earthshatter",null]"#, #"[null,null,"tank.bastion",null,null,null]"#],
        ][name]
        let roll = isOpen ? #"{"p":{"a":2,"d":0},"o":{"a":4,"d":3,"a2":null}}"#
            : isBoss ? #"{"p":{"a":0,"d":2},"o":{"a":2,"d":4,"a2":4}}"#
            : #"{"p":{"a":4,"d":4},"o":{"a":4,"d":2,"a2":null}}"#
        let mine = isOpen ? strike("blocked", 0) : isBoss ? strike("crit", 84) : strike("hit", 46, opens: true)
        let theirs = isBoss ? strike("blocked", 0) : strike("hit", 40, opens: true)
        let second = isBoss ? strike("hit", 31, opens: true) : "null"
        let a = [strike("crit", 84), strike("crit", 84), strike("blocked", 0), strike("blocked", 0),
                 strike("hit", 46, opens: true), strike("hit", 46, opens: true)].joined(separator: ",")
        let d = [strike("hit", 40, opens: true), strike("hit", 40, opens: true), strike("hit", 40, opens: true),
                 strike("hit", 40, opens: true), strike("blocked", 0), strike("blocked", 0)].joined(separator: ",")
        let json = """
        {"round":\(isOpen ? 1 : 2),"max_rounds":15,"finished":false,"winner":null,"player_first":\(!isBroken),"omen":false,
         "roll":\(roll),"acted":null,"boss_next":\(isBoss ? "0" : "null"),
         "p":\(side("p", hp: 200, max: 220, focus: focus, atk: isBoss ? #"[null,null,null,null,"mage.flame",null]"# : runes?[0] ?? bare, grd: runes?[1], opened: isBroken || name == "empty" || name == "crowd", dots: name == "courage-dots" ? #"[{"kind":"poison","dmg":6,"rounds":2},{"kind":"bleed","dmg":9,"rounds":1}]"# : "[]")),
         "o":\(side("o", hp: 190, max: 210, focus: 3, atk: runes?[2] ?? bare, grd: runes?[3], opened: isBroken, boss: isBoss)),
         "preview":{"p":\(mine),"o":\(theirs),"o2":\(second)},
         "face_preview":{"a":[\(a)],"d":[\(d)],"d2":null},
         "focus_potion":\(isBoss ? #"{"price":4440,"used":false}"# : "null"),
         "courage":\(name.hasPrefix("courage") ? #"{"hero_blow":28,"foe_blow":-22}"# : "null"),
         "rules":{"reroll_cost":2,"set_face_cost":4,"focus_max":5,"window_ms":8000,"boss_phase2_hp":0.5}}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode(DiceMatchView.self, from: Data(json.utf8))
        } catch {
            print("[duel] \(error)")
            return nil
        }
    }
}
#endif
