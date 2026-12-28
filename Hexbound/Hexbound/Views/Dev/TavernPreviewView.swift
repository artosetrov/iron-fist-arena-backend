#if DEBUG
import SwiftUI

// MARK: - The tavern without a server

/// Opens the tavern straight from the launch and walks it, for the pictures of
/// `.github/workflows/tavern-pictures.yml`:
///
///     TAVERN_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     TAVERN_PREVIEW=hand    only the tavern, to try it by hand
///
/// No server answers: the chest is a made-up one, and a door out of the tavern leads to a
/// screen that cannot load.
struct TavernPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["TAVERN_PREVIEW"] }

    enum Ask {
        case look(CGFloat), spot(TavernMap.Spot), remark(TavernMap.Spot), room, mannequin, chests, hall
    }

    /// Set by `TavernDetailView`.
    static var ask: ((Ask) -> Void)?

    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var isReady = false

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.mainPath) {
            Group {
                if isReady { TavernDetailView() } else { DarkFantasyTheme.bgAbyss.ignoresSafeArea() }
            }
            .navigationDestination(for: AppRoute.self) { MainRouterView.destination(for: $0) }
        }
        .task {
            MockData.injectIntoAppState(appState)
            UserDefaults.standard.removeObject(forKey: "tavern.lookedAround")
            language = .en
            Self.own(tier: 1)
            isReady = true
            if Self.mode == "1" { await walk() }
        }
    }

    /// The four chests as the server sells them (`STASH_CHESTS`).
    private static let chests: [(key: String, name: String, slots: Int, price: Int)] = [
        ("pauper", "Pauper's Crate", 20, 1500), ("traveler", "Traveler's Case", 40, 6000),
        ("bone", "Bone Chest", 70, 18000), ("gem", "Gem Vault", 100, 45000),
    ]

    @MainActor private static func own(tier: Int) {
        let paid = tier > 0 ? chests[tier - 1].price : 0
        let offers = chests.enumerated().map { index, chest in
            ChestStore.Offer(tier: index + 1, key: chest.key, name: chest.name, slots: chest.slots,
                             cost: index + 1 > tier ? chest.price - paid : nil)
        }
        ChestStore.shared.previewLoaded()
        ChestStore.shared.bought(tier: tier, slots: tier > 0 ? chests[tier - 1].slots : 0, offers: offers)
    }

    @MainActor private func walk() async {
        await wait(8)
        await hold("the bar")
        for (name, x) in [("the stairs", 700.0), ("the table", 3000.0), ("the hearth", 4000.0)] {
            Self.ask?(.look(CGFloat(x)))
            await hold(name)
        }
        Self.ask?(.look(TavernMap.bar))
        Self.ask?(.remark(.gretta))
        await wait(3)
        await hold("a remark")
        for spot in [TavernMap.Spot.grotmund, .gretta, .mort, .portrait, .slab, .helm] {
            Self.ask?(.spot(spot))
            await wait(5)
            await hold("talk " + spot.rawValue)
        }
        // Grotmund again: his first question opens the way up.
        Self.ask?(.spot(.grotmund))
        await wait(2)
        CityPreviewView.press?(0)
        await wait(6)
        await hold("a door in a talk")
        language = .ru
        Self.ask?(.spot(.thorgul))
        await wait(5)
        await hold("talk in russian")
        Self.ask?(.spot(.tapestry))
        await wait(5)
        await hold("a thing in russian")
        language = .en
        for tier in 1...4 {
            Self.own(tier: tier)
            appState.currentCharacter?.level = tier == 1 ? 3 : 25
            Self.ask?(.room)
            await wait(3)
            await hold("room \(tier)")
        }
        Self.ask?(.mannequin)
        await wait(5)
        await hold("the mannequin")
        Self.own(tier: 2)
        Self.ask?(.chests)
        await hold("a bigger chest")
        Self.ask?(.hall)
        await hold("back in the hall")
        Self.write("[tour] end")
    }

    // MARK: The walk

    /// How many pictures the walk has asked for.
    @MainActor private static var pictures = 0

    /// A stop that holds the screen until its picture is taken (`TOUR_ACK` of
    /// `scripts/living_tour.py`).
    @MainActor private func hold(_ name: String) async {
        await wait(2)
        Self.pictures += 1
        Self.write("[tour] \(name)")
        guard let path = ProcessInfo.processInfo.environment["TOUR_ACK"] else { return await wait(5) }
        for _ in 0..<240 {
            await wait(0.5)
            let text = try? String(contentsOfFile: path, encoding: .utf8)
            let taken = text.flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= Self.pictures { return }
        }
    }

    private func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    private static func write(_ line: String) {
        FileHandle.standardOutput.write(Data("\(line)\n".utf8))
    }
}
#endif
