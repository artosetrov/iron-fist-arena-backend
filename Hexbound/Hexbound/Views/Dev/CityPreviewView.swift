#if DEBUG
import SwiftUI

// MARK: - The city without a server

/// Opens the hub's city straight from the launch and lets its places and people speak, for
/// the pictures of `.github/workflows/city-pictures.yml`:
///
///     CITY_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     CITY_PREVIEW=quest   only Grotmund's quest and a closed boss's card, a short walk
///     CITY_PREVIEW=hand    only the city, to tap it by hand
///
/// No hub lies over it and no server answers: a door leads nowhere.
struct CityPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["CITY_PREVIEW"] }

    /// What the walk asks of the city in a finger's stead.
    enum Ask {
        case spot(String), walker(String), nobody
    }

    /// Set by `LivingCityView`.
    static var ask: ((Ask) -> Void)?
    /// The camera to an x of the city, at once. Set by `LivingCityView`.
    static var fly: ((CGFloat) -> Void)?
    /// Set by the talk on the screen: a question by its place, nil = a tap on the bubble.
    static var press: ((Int?) -> Void)?

    @Environment(AppState.self) private var appState
    @State private var stage = CityStage()
    @State private var isReady = false
    /// A building's keeper, over the city as he is over his own house.
    @State private var keeper: CityTalk.Keeper?
    @State private var isAsking = false
    /// Grotmund's quest over the city: 1 under way, 2 done.
    @State private var quest = 0
    @State private var isQuestOpen = false
    /// The same bubble elsewhere: hosts in their scenes, a coach, the gate.
    @State private var gallery = 0

    var body: some View {
        ZStack {
            DarkFantasyTheme.worldDock.ignoresSafeArea()
            if isReady {
                LivingCityView(stage: stage, isActive: true, rail: .zero, goals: [], onQuest: { _ in }, onOpen: { _ in }, onGate: {})
                    .ignoresSafeArea()
            }
            if let keeper {
                Color.clear
                    .allowsHitTesting(false)
                    .keeperTalkCover(isPresented: $isAsking, keeper: keeper)
                    .id(keeper.id)
            }
            Color.clear
                .allowsHitTesting(false)
                .fullScreenCover(isPresented: $isQuestOpen) { questTalk.presentationBackground(.clear) }
            if gallery > 0 { page }
        }
        .task {
            MockData.injectIntoAppState(appState)
            isReady = true
            if Self.mode == "1" { await walk() }
            if Self.mode == "quest" {
                try? await Task.sleep(for: .seconds(8))
                await questStops()
                gallery = 5
                await stop("a closed boss's card")
                say("end")
            }
        }
    }

    @MainActor private func look(at x: CGFloat) {
        stage.fly(.init(center: CGPoint(x: x, y: CityMap.size.height / 2), duration: 0))
    }

    @MainActor private func walk() async {
        // The painting unpacks and the camera glides to the arena.
        try? await Task.sleep(for: .seconds(8))
        say("the city")
        try? await Task.sleep(for: .seconds(Self.hold))
        for spot in CityMap.spots {
            look(at: spot.point.x)
            try? await Task.sleep(for: .seconds(1))
            Self.ask?(.spot(spot.id))
            await stop(spot.name)
        }
        // Who walks there, from close by: their painted steps and the side they show.
        let closeUps: [(String, CGFloat, CGFloat)] = [
            ("walkers of the square", 620, 520), ("walkers of the square, a moment later", 620, 520),
            ("the knight", 1232, 530), ("the gravedigger", 1715, 540), ("the night feeder", 1390, 285),
        ]
        for (name, x, y) in closeUps {
            stage.fly(.init(center: CGPoint(x: x, y: y), zoom: 2, duration: 0))
            await stop(name)
        }
        // The butcher keeps to his stall by the fountain; the others are met where they are.
        look(at: 647)
        for id in ["butcher", "rat", "knight", "thief"] {
            Self.ask?(.walker(id))
            await stop("talk with the " + id)
        }
        // The thief tells his tale: the answer, then the first line of it.
        Self.press?(3)
        await stop("a tale begins")
        Self.press?(nil)
        try? await Task.sleep(for: .seconds(1))
        Self.press?(nil)
        await stop("a tale goes on")
        Self.ask?(.nobody)
        for id in ["arena", "shop", "tavern"] {
            keeper = CityTalk.keeper(id)
            try? await Task.sleep(for: .seconds(1))
            withTransaction(.keeperTalk) { isAsking = true }
            await stop("keeper of the " + id)
            withTransaction(.keeperTalk) { isAsking = false }
            try? await Task.sleep(for: .seconds(1))
        }
        await questStops()
        for number in 1...5 {
            gallery = number
            await stop("bubbles \(number)")
        }
        say("end")
    }

    @MainActor private func questStops() async {
        for number in 1...2 {
            quest = number
            withTransaction(.keeperTalk) { isQuestOpen = true }
            // Typed to the end.
            try? await Task.sleep(for: .seconds(4))
            await stop(number == 1 ? "a quest under way" : "a quest done")
            withTransaction(.keeperTalk) { isQuestOpen = false }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private var questTalk: some View {
        let isDone = quest == 2
        return QuestTalk(message: isDone ? "Well done. Your reward is waiting: claim it below."
                                         : "Dungeons lurk beneath the city. Defeat the first floor boss.") {
            TutorialQuestBanner(questId: "first_dungeon", title: "Into the Depths", goal: "Clear floor 1 of a dungeon",
                                npcMessage: "", destination: "Dungeon", rewardGold: isDone ? 300 : 0,
                                progress: isDone ? 1 : 0, target: 1, isCompleted: isDone, rewardClaimed: false,
                                onTap: {}, onClaim: {})
        }
    }

    /// The last boss behind his chains: the light behind him must not show an edge.
    private var closedBoss: some View {
        let tint = DarkFantasyTheme.worldTint("infernal_throne")
        return WorldPointCard(metrics: WorldCardMetrics(screenHeight: UIScreen.main.bounds.height), shape: .boss, tint: tint,
                              turn: "closed", isUp: true, onClose: {}, isChained: true) {
            if let boss = DungeonInfo.fallback.last?.bosses.last {
                BossArtImage(boss: boss).colorMultiply(DarkFantasyTheme.worldChained)
                    .shadow(color: tint.opacity(0.6), radius: 10)
            }
        } window: {
            WorldHallWindow(asset: WorldMap.windowAsset(for: "infernal_throne"))
        } aside: {
            EmptyView()
        } content: {
            Text("Infernal Throne")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.worldLine)
                .frame(height: 180, alignment: .top)
        }
        .padding(.horizontal, WorldCardMetrics.margin)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }

    @ViewBuilder private var page: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()
            switch gallery {
            case 1:
                VStack(spacing: LayoutConstants.spaceXL) {
                    ShopkeeperHeader(style: .shop, title: "Shop", tagline: "Goblin trading post", keeperName: "Snirk",
                                     keeperImage: NPCSpeaker.merchant.portrait, lines: ShopkeeperLines.merchant, startIndex: 0)
                    NPCSpeechBubble(speaker: .chronicler, message: "2 warriors ask to raise a banner with you. Answer below.")
                        .padding(.horizontal, LayoutConstants.screenPadding)
                    Spacer()
                }
            case 2:
                BlackMarketStage(state: .loading)
                    .frame(height: 430)
            case 3:
                NPCGuideOverlay(onBackdropTap: {}) {
                    NPCGuideWidget(npcTitle: "Arena Master", onDismiss: {}, npcImageName: NPCSpeaker.arena.portrait,
                                   plainMessage: NPCHint.arena.message, ctaLabel: "Fight", onCTA: {},
                                   steps: NPCFrameSteps(index: 0, count: 3))
                }
            case 5:
                closedBoss
            default:
                TutorialView()
            }
        }
        .id(gallery)
    }

    /// How long a stop stands after it is named. A runner without a GPU photographs late:
    /// with five seconds the first pictures of a walk showed the stop after their own.
    private static let hold: Double = 10

    @MainActor private func stop(_ name: String) async {
        try? await Task.sleep(for: .seconds(3))
        say(name)
        await photographed()
    }

    /// The photographer's note of the last picture it took (`scripts/living_tour.py`).
    private static var ackPath: String? { ProcessInfo.processInfo.environment["TOUR_ACK"] }
    /// How many pictures the walk has asked for.
    private static var pictures = 0

    /// Waits until this stop's picture is taken; without a photographer, a moment to look.
    @MainActor private func photographed() async {
        guard let path = Self.ackPath else {
            try? await Task.sleep(for: .seconds(Self.hold))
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
