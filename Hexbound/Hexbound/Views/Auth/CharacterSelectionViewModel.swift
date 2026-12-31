import SwiftUI

@MainActor @Observable
final class CharacterSelectionViewModel {
    var characters: [Character] = []
    var selectedCharacterId: String?
    var isLoading = true
    var error: String?

    var selectedCharacter: Character? {
        characters.first { $0.id == selectedCharacterId }
    }

    var slotsUsed: Int { characters.count }
    var slotsLeft: Int { max(0, 5 - slotsUsed) }
    var canCreateNewHero: Bool { slotsLeft > 0 }

    // MARK: - Load Characters

    func loadCharacters(appState: AppState? = nil) async {
        isLoading = true
        error = nil

        #if DEBUG
        if let heroes = DuelPreviewView.gateRoster {
            characters = heroes
            selectedCharacterId = heroes.first?.id
            isLoading = false
            return
        }
        if let hero = DuelPreviewView.gateHero {
            characters = [hero]
            selectedCharacterId = hero.id
            isLoading = false
            return
        }
        #endif

        do {
            let result: CharactersListResponse = try await APIClient.shared.get(APIEndpoints.characters)
            let decoded = result.characters

            // Sort by level descending (highest level first)
            characters = decoded.sorted { $0.level > $1.level }
            appState?.userCharacters = characters

            // Auto-select: prefer just-created character, fall back to first
            if selectedCharacterId == nil {
                if let justCreated = appState?.currentCharacter?.id,
                   characters.contains(where: { $0.id == justCreated }) {
                    selectedCharacterId = justCreated
                } else {
                    selectedCharacterId = characters.first?.id
                }
            }

            isLoading = false
        } catch {
            // User-facing copy is generic; DEBUG builds get the underlying reason
            // so we can actually see what's wrong in the next run.
            #if DEBUG
            self.error = tr("Failed to load heroes\n\(error.localizedDescription)", "Герои не загрузились\n\(error.localizedDescription)")
            print("[CharacterSelectionVM] loadCharacters error: \(error)")
            #else
            self.error = tr("Failed to load heroes", "Герои не загрузились")
            #endif
            isLoading = false
        }
    }

    // MARK: - Delete Character

    var isDeletingCharacter = false
    var deleteError: String?

    /// Permanently deletes a character. Returns true on success.
    func deleteCharacter(id: String, appState: AppState) async -> Bool {
        guard !isDeletingCharacter else { return false } // prevent double-tap
        isDeletingCharacter = true
        deleteError = nil

        do {
            try await APIClient.shared.delete(APIEndpoints.character(id))
            // The title screen's plate must not call a hero who is gone.
            if let name = characters.first(where: { $0.id == id })?.characterName, LastHero.saved?.name == name {
                LastHero.forget()
            }
            // Remove from local list immediately
            characters.removeAll { $0.id == id }
            // The opening film and the hero count in Settings read the shared list.
            appState.userCharacters.removeAll { $0.id == id }
            // If deleted hero was selected, auto-select first remaining
            if selectedCharacterId == id {
                selectedCharacterId = characters.first?.id
            }
            isDeletingCharacter = false
            return true
        } catch {
            deleteError = tr("Failed to delete hero", "Героя удалить не удалось")
            isDeletingCharacter = false
            return false
        }
    }

    /// How long the gate may stay shut over a slow connection. Past it the gate
    /// opens anyway and the hub fills in as the answers come.
    private static let longestWait: Duration = .seconds(8)

    /// What the hub shows, being loaded behind the shut gate.
    @MainActor
    final class WorldLoad {
        fileprivate(set) var isDone = false
    }

    /// First half of ENTER: the hero is chosen and everything the hub shows starts
    /// loading: the game's data, the arrival's paintings, the city. Nothing on the
    /// screen changes yet. Nil when the hero has vanished from the list.
    func beginLoading(characterId: String, appState: AppState, cache: GameDataCache) -> WorldLoad? {
        guard let character = characters.first(where: { $0.id == characterId }) else { return nil }

        // Set the character on appState
        appState.currentCharacter = character
        appState.userCharacters = characters

        let load = WorldLoad()
        Task { [appState, cache] in
            #if DEBUG
            // The gate's preview has no server: a made-up wait, so it can be filmed.
            if DuelPreviewView.gateHero != nil {
                try? await Task.sleep(for: DuelPreviewView.gateWait)
                load.isDone = true
                return
            }
            #endif
            // The paintings are already on their way (`prepareEntrance`): this only
            // waits for the last of the three.
            await GameInitService(appState: appState, cache: cache).loadGameData()
            _ = await CityArt.renderer()
            await GateArt.finishLoading()
            load.isDone = true
        }
        return load
    }

    /// The gate stays shut until the load is done (Art, 2026-12-27), or the longest
    /// wait is over. False: the session ended meanwhile, there is nowhere to go.
    func waitForWorld(_ load: WorldLoad, appState: AppState) async -> Bool {
        let clock = ContinuousClock()
        let start = clock.now
        while !load.isDone, clock.now - start < Self.longestWait {
            guard appState.currentScreen == .characterSelect, !appState.showSessionExpiredModal else { return false }
            try? await Task.sleep(for: .milliseconds(30))
        }
        return appState.currentScreen == .characterSelect && !appState.showSessionExpiredModal
    }

    /// Second half of ENTER: the hub takes the screen.
    func enter(appState: AppState) {
        PerfTrace.shared.begin(.gateToHub)
        appState.currentScreen = .game
    }
}
