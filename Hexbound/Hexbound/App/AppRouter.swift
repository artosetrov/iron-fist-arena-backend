import SwiftUI

/// Interactive combat opponent type — drives server-side logic fork in
/// /pvp/match/start + /strike + /complete. Raw values match the backend's
/// `opponent_type` string enum, so this encodes directly to the wire.
enum InteractiveOpponentType: String, Hashable, Codable, Sendable {
    case pvp
    case bot
    case dungeonBoss = "dungeon_boss"
    /// Dice combat in a Dungeon Rush combat room — settled by /dungeon-rush/fight.
    case dungeonRush = "dungeon_rush"
    /// Dice combat in a Descent fight — taken back by /dungeon-rush/v2/act settle_fight.
    case descent
    /// A beast hiding at a point of the open world.
    case worldBeast = "world_beast"
    /// The one a quest sends the hero to: the Knot under the tavern (`FaceDoorQuest`).
    case questBoss = "quest_boss"

    /// One monster on a stage, not a rival in the duel header.
    var isBoss: Bool { self == .dungeonBoss || self == .worldBeast || self == .questBoss }
}

enum AppRoute: Hashable, Codable {
    // Auth
    case login
    case register
    case onboarding

    // Hub
    case hub
    case hero
    case stanceSelector
    case buyStatPoints

    // Combat
    case combat
    case combatResult
    case loot
    /// Interactive Combat v1 — match-lifecycle fight screen.
    /// `opponentType` lets the same UI drive PvP, bot, and dungeon boss fights —
    /// the server forks its logic in /pvp/match/start by reading this field.
    /// `.pvp` — real opponent, ELO + revenge queue.
    /// `.bot` — NPC bot (npc_* ids), client-side AI picks server-side zones,
    /// no ELO swing, no revenge queue.
    /// `.dungeonBoss` — boss from an active DungeonRun. `dungeonRunId` must be
    /// set. Server advances the run's floor counter on win.
    case interactiveBattle(
        characterId: String,
        opponentId: String,
        attackerMaxHp: Int,
        defenderMaxHp: Int,
        opponentType: InteractiveOpponentType = .pvp,
        dungeonRunId: String? = nil,
        /// Arena revenge: the revenge entry the duel spends.
        revengeId: String? = nil,
        /// Guild-hall challenge: the challenge the duel accepts.
        challengeId: String? = nil,
        /// A friend's duel link: its code. No rating, no rewards.
        friendCode: String? = nil,
        /// The fight of a place beyond the wall: the go opened there. No rating.
        deedSessionId: String? = nil,
        /// Today's free rematch: the match just lost by a hair to this rival.
        rematchOf: String? = nil,
        /// Header for a rival who isn't in the arena's opponent list.
        rival: DuelRivalHint? = nil,
        /// HP a fight starts with when it isn't full (The Descent): the bars
        /// are right before the server answers.
        attackerHp: Int? = nil,
        defenderHp: Int? = nil,
        /// A live duel this screen did not open itself: a table that keeps my
        /// chair, or a challenge I sent and wait on (`LiveDuelModels.swift`).
        live: LiveDuelEntry? = nil
    )

    // Arena
    case arena

    // Shop
    case shop
    case blackMarket
    case currencyPurchase(initialTab: Int = 0)
    case premiumPurchase

    // Dungeon
    case dungeonMap
    case dungeonTrail
    case dungeonRoom
    case dragonLair

    // Social
    case guildHall
    /// `fromProfile` / `fromThread`: the profile and the conversation link to each
    /// other. When the screen underneath already is the other one, its button goes
    /// back to it instead of pushing a new copy: Back used to walk message, profile,
    /// message, profile through every copy (Art, 2026-12-24).
    case guildHallMessage(characterId: String, characterName: String, avatar: String? = nil, characterClass: String? = nil, fromProfile: Bool = false)
    case characterProfile(characterId: String, characterName: String, fromThread: Bool = false)

    // Minigames
    case tavern
    /// Under the tavern: the forty-second well, the Knot's nest (`FaceDoorQuest`).
    case tavernCellar
    case stash
    case shellGame
    case fortuneWheel
    case fortuneTable
    case goldMine
    case dungeonRush

    // Inbox
    case inbox

    // Quests & Achievements
    case dailyLogin
    case dailyQuests
    /// The Library from its circle; `dailyQuests` is the same room with the quest book open.
    case library
    case achievements

    // Leaderboard
    case leaderboard

    // Battle Pass
    case battlePass

    // Session Summary
    case sessionSummary(characterId: String)

    // Settings
    case settings
    case appearanceEditor

    // Guest upgrade
    case upgradeGuest

    // Tutorial
    case tutorial

    // Dev (routed to UnavailableRouteView in Release builds)
    case screenCatalog
    case designSystem
    case cardsCatalog
    case progressBarsCatalog
    case badgesCatalog
    case componentsCatalog
    case modalsCatalog
}

extension AppRoute {
    /// Bounded push deep-link parser for string payloads sent by the admin
    /// campaign tool. Only supports routes that can be opened without extra
    /// typed payload like character IDs.
    static func pushDeepLink(from rawRoute: String) -> AppRoute? {
        guard let route = parsePushDeepLink(rawRoute) else { return nil }
        // A push can never open a game the build does not ship.
        if !AppConstants.gamblingMinigamesEnabled, AppConstants.gamblingRoutes.contains(route) {
            return .tavern
        }
        return route
    }

    private static func parsePushDeepLink(_ rawRoute: String) -> AppRoute? {
        let normalized = rawRoute
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")

        switch normalized {
        case "hub":
            return .hub
        case "hero":
            return .hero
        case "arena":
            return .arena
        case "shop":
            return .shop
        case "black-market", "blackmarket":
            return .blackMarket
        case "guild-hall", "guildhall":
            return .guildHall
        case "tavern":
            return .tavern
        case "stash":
            return .stash
        case "shell-game", "shellgame":
            return .shellGame
        case "fortune-wheel", "fortunewheel":
            return .fortuneWheel
        case "fortune-table", "fortunetable":
            return .fortuneTable
        case "gold-mine", "goldmine":
            return .goldMine
        case "dungeon-rush", "dungeonrush":
            return .dungeonRush
        case "inbox":
            return .inbox
        case "daily-quests", "dailyquests", "quests":
            return .dailyQuests
        case "achievements":
            return .achievements
        case "leaderboard", "ranks":
            return .leaderboard
        case "battle-pass", "battlepass":
            return .battlePass
        case "settings":
            return .settings
        default:
            return nil
        }
    }
}

// MARK: - Main Router

struct MainRouterView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.mainPath) {
            HubView()
                // Every landing is one analytics event (see AnalyticsService.trackRoute).
                .onAppear { AnalyticsService.shared.trackRoute("hub") }
                .navigationDestination(for: AppRoute.self) { route in
                    MainRouterView.destination(for: route)
                        .onAppear { AnalyticsService.shared.trackRoute(AnalyticsService.screenName(route)) }
                }
        }
        .fullScreenCover(item: $state.bookPage) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
    }

    @ViewBuilder
    static func destination(for route: AppRoute) -> some View {
        switch route {
        // Hub
        case .hub: HubView()
        case .hero: HeroDetailView()
        case .stanceSelector: StanceSelectorDetailView()
        case .buyStatPoints: BuyStatPointsView()
        
        // Combat
        case .combat: CombatDetailView()
        case .combatResult: CombatResultDetailView()
        case .loot: LootDetailView()
        case .interactiveBattle(let characterId, let opponentId, let attackerMaxHp, let defenderMaxHp, let opponentType, let dungeonRunId, let revengeId, let challengeId, let friendCode, let deedSessionId, let rematchOf, let rival, let attackerHp, let defenderHp, let live):
            InteractiveBattleRouteView(
                characterId: characterId,
                opponentId: opponentId,
                attackerMaxHp: attackerMaxHp,
                defenderMaxHp: defenderMaxHp,
                opponentType: opponentType,
                dungeonRunId: dungeonRunId,
                revengeId: revengeId,
                challengeId: challengeId,
                friendCode: friendCode,
                deedSessionId: deedSessionId,
                rematchOf: rematchOf,
                rival: rival,
                attackerHp: attackerHp,
                defenderHp: defenderHp,
                live: live
            )
        
        // Arena
        case .arena: ArenaDetailView().keeperTalk("arena")
        
        // Shop
        case .shop: ShopDetailView().keeperTalk("shop")
        case .blackMarket: BlackMarketDetailView().keeperTalk("market")
        case .currencyPurchase(let tab): CurrencyPurchaseView(initialTab: tab)
        case .premiumPurchase: PremiumPurchaseView()
        
        // Dungeon
        case .dungeonMap: OpenWorldView()
        case .dungeonTrail: DungeonEntranceView()
        case .dungeonRoom: DungeonRoomDetailView()
        case .dragonLair: SkargathLairView()
        
        // Social
        case .guildHall: GuildHallDetailView()
        case .guildHallMessage(let characterId, let characterName, let avatar, let characterClass, let fromProfile):
            GuildHallDetailView(openMessageTo: characterId, messageName: characterName, messageAvatar: avatar, messageCharacterClass: characterClass, openedFromProfile: fromProfile)
        case .characterProfile(let characterId, let characterName, let fromThread):
            CharacterProfileView(characterId: characterId, characterName: characterName, openedFromThread: fromThread)

        // Minigames
        case .tavern: TavernDetailView().keeperTalk("tavern")
        case .tavernCellar: FaceDoorCellarView()
        case .stash: StashDetailView()
        // Not reachable from the store build (AppConstants.gamblingMinigamesEnabled);
        // a stray route lands in the tavern instead.
        case .shellGame:
            if AppConstants.gamblingMinigamesEnabled { ShellGameDetailView().keeperTalk("finch") } else { TavernDetailView().keeperTalk("tavern") }
        case .fortuneWheel:
            if AppConstants.gamblingMinigamesEnabled { FortuneWheelDetailView().keeperTalk("fortuna") } else { TavernDetailView().keeperTalk("tavern") }
        case .fortuneTable:
            if AppConstants.gamblingMinigamesEnabled { FortuneTableDetailView() } else { TavernDetailView() }
        case .goldMine: GoldMineDetailView()
        // 2026-10-17: Dungeon Rush v2 "The Descent" replaces the 12-room rush (v1 views stay for reference).
        case .dungeonRush: DescentDetailView()
        
        // Inbox
        case .inbox: InboxDetailView()

        // Quests & Achievements
        case .dailyLogin: DailyLoginDetailView() // BUG-53: route is legacy — modal is now a root overlay driven by appState.showDailyLoginPopup. Keep the case for the dev screen catalog.
        case .dailyQuests: DailyQuestsDetailView()
        case .library: DailyQuestsDetailView(opensToday: false)
        case .achievements: AchievementsDetailView().keeperTalk("chronicle")
        
        // Leaderboard
        case .leaderboard: LeaderboardDetailView().keeperTalk("umber").storyHears(.names)
        
        // Battle Pass
        case .battlePass: BattlePassDetailView().keeperTalk("herald").storyHears(.season)
        
        // Session Summary
        case .sessionSummary(let characterId):
            SessionSummaryNavigationWrapper(characterId: characterId)

        // Settings
        case .settings: SettingsDetailView()
        case .appearanceEditor: AppearanceEditorDetailView()
        case .upgradeGuest: UpgradeGuestView()
        
        // Dev screens
        #if DEBUG
        case .screenCatalog: ScreenCatalogView()
        case .designSystem: DesignSystemPreview()
        case .cardsCatalog: CardsCatalogView()
        case .progressBarsCatalog: ProgressBarsCatalogView()
        case .badgesCatalog: BadgesCatalogView()
        case .componentsCatalog: ComponentsCatalogView()
        case .modalsCatalog: ModalsCatalogView()
        #else
        case .screenCatalog, .designSystem,
             .cardsCatalog, .progressBarsCatalog, .badgesCatalog, .componentsCatalog, .modalsCatalog:
            UnavailableRouteView()
        #endif
        
        // Tutorial
        case .tutorial: TutorialView()

        // Auth (should not reach here in MainRouter)
        case .login, .register, .onboarding:
            UnavailableRouteView()
        }
    }
}

// MARK: - Auth Router

struct AuthRouterView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.authPath) {
            WelcomeView()
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .login: AuthView(initialMode: .signin)
                    case .register: AuthView(initialMode: .signup)
                    case .onboarding: OnboardingDetailView()
                    default: WelcomeView()
                    }
                }
        }
    }
}

// MARK: - Placeholder

struct UnavailableRouteView: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()
            
            VStack(spacing: 16) {
                GameGlyph("hammer.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(DarkFantasyTheme.gold)
                    .modifier(BounceEffectModifier())
                
                Text(tr("Unavailable", "Недоступно"))
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.gold)

                Text(tr("This screen isn't available right now.", "Этот экран сейчас недоступен."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LayoutConstants.spaceXL)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton {
                    if !appState.mainPath.isEmpty {
                        appState.mainPath.removeLast()
                    } else if !appState.authPath.isEmpty {
                        appState.authPath.removeLast()
                    }
                }
            }
            .noGlassPlatter()
        }
    }
}

// MARK: - Session Summary Navigation Wrapper

/// Wraps SessionSummaryView for NavigationStack routing, providing a dismiss closure
/// that pops the current route off the navigation path.
struct SessionSummaryNavigationWrapper: View {
    @Environment(AppState.self) private var appState
    let characterId: String

    var body: some View {
        SessionSummaryView(characterId: characterId) {
            if !appState.mainPath.isEmpty {
                appState.mainPath.removeLast()
            }
        }
        .navigationBarBackButtonHidden(true)
    }
}

// MARK: - Availability-safe bounce symbol effect

private struct BounceEffectModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.symbolEffect(.bounce, options: .repeating)
        } else {
            content
        }
    }
}
