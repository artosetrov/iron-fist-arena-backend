#if DEBUG
import SwiftUI

// MARK: - The city without a server

/// Opens the hub's city straight from the launch and lets its places and people speak, for
/// the pictures of `.github/workflows/city-pictures.yml`:
///
///     CITY_PREVIEW=1       the walk; `[tour] <name>` marks a picture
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
    /// Set by the talk on the screen: a question by its place, nil = a tap on the bubble.
    static var press: ((Int?) -> Void)?

    @Environment(AppState.self) private var appState
    @State private var stage = CityStage()
    @State private var isReady = false
    /// A building's keeper, over the city as he is over his own house.
    @State private var keeper: CityTalk.Keeper?
    @State private var isAsking = false
    /// The same bubble elsewhere: hosts in their scenes, a coach, the gate.
    @State private var gallery = 0

    var body: some View {
        ZStack {
            DarkFantasyTheme.worldDock.ignoresSafeArea()
            if isReady {
                LivingCityView(stage: stage, isActive: true, onOpen: { _ in }, onGate: {})
                    .ignoresSafeArea()
            }
            if let keeper {
                Color.clear
                    .allowsHitTesting(false)
                    .keeperTalkCover(isPresented: $isAsking, keeper: keeper)
                    .id(keeper.id)
            }
            if gallery > 0 { page }
        }
        .task {
            MockData.injectIntoAppState(appState)
            isReady = true
            if Self.mode == "1" { await walk() }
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
        for number in 1...4 {
            gallery = number
            await stop("bubbles \(number)")
        }
        say("end")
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
        try? await Task.sleep(for: .seconds(Self.hold))
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
