//
//  PassiveTreeService.swift
//  Hexbound
//
//  API client for the passive skill tree (Talents tab).
//  Wraps /api/passives/{tree,character,unlock,respec}.
//

import Foundation

@MainActor
final class PassiveTreeService {
    private struct UnlockBody: Encodable {
        let characterId: String
        let nodeId: String
        /// Talents v2: nil (or omitted) = first-time unlock at rank 1. Pass 2/3
        /// to rank up an already-unlocked ranked node.
        let rank: Int?
    }

    /// Talents v2: respec can be the free-weekly path or a paid gem path.
    /// `useFree == false` forces the paid path even when the free respec is
    /// available (lets the player save their free respec for later in the week).
    private struct RespecV2Body: Encodable {
        let characterId: String
        let useFree: Bool?
    }

    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - Catalog (tree definition)

    /// Fetches the full passive-tree catalog (nodes + connections). Backend caches 10 min.
    func loadTree() async -> PassiveTreeResponse? {
        do {
            let response: PassiveTreeResponse = try await APIClient.shared.get(APIEndpoints.passivesTree)
            return response
        } catch {
            #if DEBUG
            print("[PassiveTreeService] loadTree error: \(error)")
            #endif
            appState.showToast(tr("Failed to load talent tree", "Дерево талантов не загрузилось"), subtitle: tr("Check connection", "Проверь связь"), type: .error)
            return nil
        }
    }

    // MARK: - Character unlocks

    /// Fetches the current character's unlocked nodes + available points. Backend caches 5 min.
    func loadCharacterPassives(characterId: String) async -> CharacterPassiveResponse? {
        do {
            let response: CharacterPassiveResponse = try await APIClient.shared.get(
                APIEndpoints.passivesCharacter,
                params: ["character_id": characterId]
            )
            return response
        } catch {
            #if DEBUG
            print("[PassiveTreeService] loadCharacterPassives error: \(error)")
            #endif
            appState.showToast(tr("Failed to load talents", "Таланты не загрузились"), subtitle: tr("Check connection", "Проверь связь"), type: .error)
            return nil
        }
    }

    // MARK: - Unlock node

    /// Spends one or more passive points to unlock a node OR rank it up.
    ///
    /// Talents v2 (2026-04-19): pass `rank: nil` (or 1) for a first-time unlock,
    /// `rank: 2` or `3` for rank-ups. Server validates that the target rank is
    /// exactly `currentRank + 1` and that the character has enough SP.
    func unlock(
        characterId: String,
        nodeId: String,
        rank: Int? = nil
    ) async -> PassiveUnlockResponse? {
        do {
            let response: PassiveUnlockResponse = try await APIClient.shared.post(
                APIEndpoints.passivesUnlock,
                body: UnlockBody(characterId: characterId, nodeId: nodeId, rank: rank)
            )
            HapticManager.light()
            return response
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Failed to unlock talent", "Талант не открылся"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Failed to unlock talent", "Талант не открылся"), type: .error)
            return nil
        }
    }

    // MARK: - Active Slots (Interactive Combat v1)

    /// Fetches equipped active-skill slots for a character.
    func loadActiveSlots(characterId: String) async -> ActiveSlotsResponse? {
        do {
            let response: ActiveSlotsResponse = try await APIClient.shared.get(
                APIEndpoints.passivesActiveSlots,
                params: ["character_id": characterId]
            )
            return response
        } catch {
            #if DEBUG
            print("[PassiveTreeService] loadActiveSlots error: \(error)")
            #endif
            // Silent fail — feature degrades gracefully if endpoint unavailable.
            return nil
        }
    }

    // MARK: - Unlock premium (4th) active slot

    // MARK: - Respec

    /// Refunds all points, deletes all unlocked nodes.
    ///
    /// Talents v2 (2026-04-19): if `useFree == true` and the character has a
    /// free respec available, no gems are spent; otherwise `RESPEC_GEM_COST`
    /// gems are deducted. `useFree: nil` defers to server default (true).
    func respec(
        characterId: String,
        useFree: Bool? = nil
    ) async -> PassiveRespecResponse? {
        do {
            let decoded: PassiveRespecResponse = try await APIClient.shared.post(
                APIEndpoints.passivesRespec,
                body: RespecV2Body(characterId: characterId, useFree: useFree)
            )
            HapticManager.medium()
            return decoded
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Failed to respec talents", "Таланты не сбросились"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Failed to respec talents", "Таланты не сбросились"), type: .error)
            return nil
        }
    }
}
