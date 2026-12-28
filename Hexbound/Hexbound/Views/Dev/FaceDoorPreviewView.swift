#if DEBUG
import SwiftUI

// MARK: - The quest of the door without a server

/// Walks the screens of "The door with a face" straight from the launch, for the pictures of
/// `.github/workflows/face-door-pictures.yml`:
///
///     FACE_DOOR_PREVIEW=1
///
/// Every stage is pretended (`FaceDoorStore.pretend`); no server answers. `[tour] <name>` marks
/// a picture.
struct FaceDoorPreviewView: View {
    static var isOn: Bool { ProcessInfo.processInfo.environment["FACE_DOOR_PREVIEW"] == "1" }

    private enum Screen: Equatable {
        case nothing, tavern, talk(FaceDoorQuest.Stage), stamp, cellar, shard, nest, door
    }

    @Environment(AppState.self) private var appState
    @State private var scene: Screen = .nothing

    private static let walk: [(String, Screen, FaceDoorQuest.Stage)] = [
        ("the tavern", .tavern, .offered),
        ("gretta has work", .talk(.offered), .offered),
        ("gretta knows the well", .talk(.taken), .taken),
        ("quest taken", .stamp, .taken),
        ("the well", .cellar, .taken),
        ("half off its face", .shard, .knotSlain),
        ("the nest", .nest, .knotSlain),
        ("the nest is done", .nest, .jawWhole),
        ("the door without a jaw", .door, .taken),
        ("the door and the jaw", .door, .jawWhole),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                DarkFantasyTheme.bgAbyss.ignoresSafeArea()
                switch scene {
                case .nothing: EmptyView()
                case .tavern: TavernDetailView()
                case .talk(let stage): talk(stage)
                case .stamp: QuestTakenStamp(quest: "The Door with a Face", art: "door-face-shut", onClose: {})
                case .cellar: FaceDoorCellarView()
                case .shard: FaceDoorShardCard(isFromNest: false, onTake: {})
                case .nest: KnotNestView(isLive: true, onHalf: {}, onDoor: {})
                case .door: FaceDoorView(isActive: true, isStarting: false, onOpened: {}, onDown: {})
                }
            }
        }
        .task { await tour() }
    }

    private func talk(_ stage: FaceDoorQuest.Stage) -> some View {
        let who = TavernTalk.host("gretta", hero: TavernTalk.Hero(level: 4, hasChest: false, hasThumb: false, door: stage))
        return NPCTalkPanel(portrait: who.portrait, name: who.name, greeting: who.greeting, topics: who.topics,
                            bottomInset: LayoutConstants.safeAreaBottom, onBook: { _ in }, isQuest: who.isQuest)
            .id(stage)
            .ignoresSafeArea(edges: .bottom)
    }

    private func tour() async {
        MockData.injectIntoAppState(appState)
        try? await Task.sleep(for: .seconds(2))
        for (index, stop) in Self.walk.enumerated() {
            FaceDoorStore.shared.pretend(stop.2, for: appState.currentCharacter)
            scene = stop.1
            try? await Task.sleep(for: .seconds(6))
            say(stop.0)
            await photographed(index + 1)
        }
        say("end")
    }

    /// Waits for the photographer (`living_tour.py`); without one, a moment to look.
    private func photographed(_ number: Int) async {
        guard let path = ProcessInfo.processInfo.environment["TOUR_ACK"] else {
            try? await Task.sleep(for: .seconds(6))
            return
        }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(500))
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= number { return }
        }
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
