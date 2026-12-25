import Metal
import SwiftUI

// MARK: - Which dungeons live

/// The dungeons that are living worlds (2026-12-24, Art: "the dungeon pages are
/// too boring, uniform and pixelated; every dungeon should be a world of its
/// own, every boss a place of his own, better than the new hub"; the prototype
/// is the artifact "Hexbound — живые подземелья").
///
/// A dungeon is one when it has a script (`Resources/LivingWorlds/worlds/<id>.js`
/// and `.json`) and its art (`Assets.xcassets/LivingWorlds/<id>`,
/// `scripts/living_worlds_art.py`). All others keep the painted trail and the
/// boss screen: those stay in the app on purpose, and they are also what the
/// player gets when a world cannot run or cannot be downloaded (`LivingPacks`).
@MainActor
enum LivingWorlds {
    /// The folder and prefix of a dungeon's art: "training-camp".
    nonisolated static func art(of dungeonId: String) -> String {
        dungeonId.replacingOccurrences(of: "_", with: "-")
    }

    static func isReady(_ dungeonId: String?) -> Bool {
        guard let dungeonId, !isSwitchedOff, hasMetal, LivingScript.hasWorld(dungeonId) else { return false }
        return UIImage(named: "lw-\(art(of: dungeonId))-pip-lit") != nil
    }

    private static let hasMetal = MTLCreateSystemDefaultDevice() != nil

    // MARK: Switch

    private static let switchKey = "livingWorldsOff"

    /// Back to the old dungeon screens; the screen catalog has the switch.
    static var isSwitchedOff: Bool {
        get { UserDefaults.standard.bool(forKey: switchKey) }
        set { UserDefaults.standard.set(newValue, forKey: switchKey) }
    }

    // MARK: First look

    private static func filmKey(_ dungeonId: String) -> String { "livingWorldSeen.\(dungeonId)" }

    /// The long flight over a world plays the first time this phone opens it.
    static func hasSeenFilm(_ dungeonId: String) -> Bool { UserDefaults.standard.bool(forKey: filmKey(dungeonId)) }
    static func setFilmSeen(_ dungeonId: String, _ isSeen: Bool = true) { UserDefaults.standard.set(isSeen, forKey: filmKey(dungeonId)) }
}

// MARK: - The way in

/// What stands behind `AppRoute.dungeonTrail`: the dungeon's living world, or
/// the painted trail while it has none (or its world broke down on this phone).
struct DungeonEntranceView: View {
    @Environment(AppState.self) private var appState
    /// Stays so until the player leaves: no world appears under his fingers.
    @State private var takesOldWay = false

    var body: some View {
        if let id = appState.selectedDungeonId, !takesOldWay, LivingWorlds.isReady(id) {
            let art = LivingPacks.shared.state(of: id)
            Group {
                if art == .here {
                    LivingDungeonView(dungeonId: id) { takesOldWay = true }
                } else {
                    LivingDoorView(dungeonId: id) { takesOldWay = true }
                }
            }
            .onChange(of: art) { _, art in if art == .failed { takesOldWay = true } }
        } else {
            DungeonTrailView()
        }
    }
}
