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
        case spot(String), walker(String)
    }

    /// Set by `LivingCityView`.
    static var ask: ((Ask) -> Void)?

    @Environment(AppState.self) private var appState
    @State private var stage = CityStage()
    @State private var isReady = false
    /// A building's keeper, asked on his own sheet.
    @State private var keeper: CityTalk.Keeper?

    var body: some View {
        ZStack {
            DarkFantasyTheme.worldDock.ignoresSafeArea()
            if isReady {
                LivingCityView(stage: stage, isActive: true, onOpen: { _ in }, onGate: {})
                    .ignoresSafeArea()
            }
            if let keeper {
                KeeperTalkSheet(keeper: keeper)
            }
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
        for id in ["shop", "tavern"] {
            keeper = CityTalk.keeper(id)
            await stop("keeper of the " + id)
        }
        say("end")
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
