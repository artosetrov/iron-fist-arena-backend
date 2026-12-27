import Foundation
import SwiftUI

struct DungeonActiveRunSnapshot: Decodable {
    let id: String
    let dungeonId: String
    let difficulty: String
    let currentFloor: Int
}

struct DungeonProgressSnapshot: Decodable {
    /// The furthest boss ever beaten: what opens the next dungeon.
    let progress: [String: Int]
    /// This time through each dungeon; nil from a server before 2026-12-25.
    let laps: [DungeonLap]?
    /// Hidden things still lying in each dungeon; nil from an older server.
    let finds: [DungeonFinds]?
    let activeRun: DungeonActiveRunSnapshot?
}

struct DungeonStartEnemySnapshot: Decodable {
    let id: String?
    let name: String?
    let level: Int?
    let maxHp: Int?
}

struct DungeonStartFloorSnapshot: Decodable {
    let number: Int
    let enemies: [DungeonStartEnemySnapshot]?
    let isBoss: Bool
}

struct DungeonStartResponse: Decodable {
    let runId: String
    let dungeonId: String?
    let currentFloor: Int
    let floor: DungeonStartFloorSnapshot?
}

struct DungeonFightRewardsSnapshot: Decodable {
    let gold: Int?
    let xp: Int?
    let totalGold: Int?
    let totalXp: Int?
    let floorsCleared: Int?
    let hpPercent: Double?
}

struct DungeonCombatResultEntry: Decodable {
    let enemyName: String
    let won: Bool
    let turns: Int
}

struct DungeonFightResponse: Decodable {
    let player: CombatFighter
    let enemy: CombatFighter
    let combatLog: [CombatLog]
    let result: CombatResultInfo
    let rewards: DungeonFightRewardsSnapshot?
    let loot: [CombatLootItem]?
    let source: String?
    let victory: Bool
    let message: String?
    let combatResults: [DungeonCombatResultEntry]?
    let floorCleared: Int?
    let dungeonComplete: Bool?
    let playerHpPercent: Double?
    let nextFloor: DungeonStartFloorSnapshot?

    var combatData: CombatData {
        CombatData(
            player: player,
            enemy: enemy,
            combatLog: combatLog,
            result: result,
            rewards: CombatRewards(gold: rewards?.gold, xp: rewards?.xp),
            loot: loot,
            source: source
        )
    }
}

struct RushEnemySnapshot: Decodable {
    let name: String
    let level: Int
}

struct RushRoomSnapshot: Decodable {
    let index: Int
    let type: String
    let resolved: Bool
    let seed: Int
}

struct RushBuffSnapshot: Decodable {
    let id: String
    let name: String
    let stat: String
    let value: Int
    let icon: String
}

struct RushArtifactSnapshot: Decodable {
    let id: String
    let name: String
    let description: String
    let icon: String
}

struct DungeonRushRewardsSnapshot: Decodable {
    let gold: Int?
    let xp: Int?
    let totalGold: Int?
    let totalXp: Int?
    let floorsCleared: Int?
}

struct DungeonRushStateResponse: Decodable {
    let active: Bool?
    let runId: String?
    let currentFloor: Int?
    let currentEnemy: RushEnemySnapshot?
    let message: String?
    let resumed: Bool?
    let rooms: [RushRoomSnapshot]?
    let currentRoomIndex: Int?
    let buffs: [RushBuffSnapshot]?
    let artifacts: [RushArtifactSnapshot]?
    let pendingArtifactChoices: [RushArtifactSnapshot]?
    let currentHpPercent: Int?
    let totalRooms: Int?
    let rewards: DungeonRushRewardsSnapshot?
}

struct DungeonRushNextRoomSnapshot: Decodable {
    let index: Int
    let type: String
    let seed: Int
}

struct DungeonRushFightResponse: Decodable {
    let player: CombatFighter
    let enemy: CombatFighter
    let combatLog: [CombatLog]
    let result: CombatResultInfo
    let rewards: DungeonRushRewardsSnapshot?
    let loot: [CombatLootItem]?
    let source: String?
    let victory: Bool
    let message: String?
    let roomIndex: Int?
    let roomType: String?
    let currentHpPercent: Int?
    let rushComplete: Bool?
    let currentXp: Int?
    let leveledUp: Bool?
    let newLevel: Int?
    let statPointsAwarded: Int?
    let passivePointsAwarded: Int?
    let nextRoom: DungeonRushNextRoomSnapshot?
    let nextEnemy: RushEnemySnapshot?
    let buffs: [RushBuffSnapshot]?
    let artifacts: [RushArtifactSnapshot]?
    let artifactChoices: [RushArtifactSnapshot]?

    var combatData: CombatData {
        CombatData(
            player: player,
            enemy: enemy,
            combatLog: combatLog,
            result: result,
            rewards: CombatRewards(gold: rewards?.gold, xp: rewards?.xp),
            loot: loot,
            source: source
        )
    }
}

struct RushShopItemSnapshot: Decodable {
    let slot: Int
    let type: String
    let name: String
    let icon: String
    let description: String
    let price: Int
    let purchased: Bool
}

struct RushShopPurchaseItemSnapshot: Decodable {
    let name: String
    let type: String
    let icon: String
}

struct DungeonRushResolveResponse: Decodable {
    let type: String?
    let action: String?
    let artifact: RushArtifactSnapshot?
    let artifacts: [RushArtifactSnapshot]?
    let currentRoomIndex: Int?
    let items: [RushShopItemSnapshot]?
    let playerGold: Int?
    let currentHpPercent: Int?
    let buffs: [RushBuffSnapshot]?
    let rewards: DungeonRushRewardsSnapshot?
    let currentXp: Int?
    let leveledUp: Bool?
    let newLevel: Int?
    let statPointsAwarded: Int?
    let passivePointsAwarded: Int?
    let rushComplete: Bool?
    let nextRoom: DungeonRushNextRoomSnapshot?
    let nextEnemy: RushEnemySnapshot?
    let gold: Int?
    let xp: Int?
    let hpChange: Int?
    let buffGranted: RushBuffSnapshot?
    let eventId: String?
    let eventName: String?
    let eventIcon: String?
    let description: String?
}

struct DungeonRushShopBuyResponse: Decodable {
    let purchased: Bool
    let slot: Int
    let item: RushShopPurchaseItemSnapshot?
    let currentHpPercent: Int
    let buffs: [RushBuffSnapshot]?
    let playerGold: Int?
    let shopPurchased: [Int]?
}

private struct DungeonStartRequest: Encodable {
    let characterId: String
    let dungeonId: String
    let difficulty: String
    /// The boss picked on a repeated lap; an open run turns to him.
    let floor: Int?
}

private struct DungeonAbandonRequest: Encodable {
    let characterId: String
}

private struct DungeonAbandonResponse: Decodable {
    let success: Bool
}

private struct DungeonFightRequest: Encodable {
    let characterId: String
    let runId: String
}

private struct DungeonRushStartRequest: Encodable {
    let characterId: String
}

private struct DungeonRushFightRequest: Encodable {
    let characterId: String
    let runId: String
    /// Dice combat: the finished `dungeon_rush` match that settles this room.
    /// Omitted (nil) → the server runs the classic auto-combat.
    var matchId: String? = nil
}

private struct DungeonRushResolveRequest: Encodable {
    let characterId: String
    let runId: String
    let action: String?
    let artifactId: String?
}

private struct DungeonRushShopBuyRequest: Encodable {
    let characterId: String
    let runId: String
    let slot: Int
}

private struct DungeonRushAbandonRequest: Encodable {
    let characterId: String
}

private struct DungeonRushAbandonResponse: Decodable {
    let abandoned: Bool
    let finalFloor: Int?
    let message: String?
}

private struct DungeonListResponse: Decodable {
    let dungeons: [DungeonCatalogEntry]
    let lootTables: [DungeonLootTable]?
}

private struct DungeonCatalogEntry: Decodable {
    let slug: String
    let name: String
    let description: String
    let levelReq: Int
    let energyCost: Int
    let sortOrder: Int
    let bosses: [DungeonCatalogBoss]
}

private struct DungeonCatalogBoss: Decodable {
    let name: String
    let level: Int
    let hp: Int
    let tagline: String?
    let description: String
    let imageUrl: String?
}

private extension DungeonCatalogEntry {
    func toDungeonInfo() -> DungeonInfo {
        let parsedBosses: [BossInfo] = bosses.enumerated().map { idx, boss in
            // `image_url` holds the xcassets name of the portrait
            // (e.g. "boss-ice-lich-portrait"); the full-body sprite follows the
            // naming convention "<slug>-full". Views fall back to the portrait
            // when the full asset is missing (UIImage(named:) check).
            let portrait = {
                guard let imageUrl = boss.imageUrl, !imageUrl.isEmpty else {
                    return "boss-generic-portrait"
                }
                return imageUrl
            }()
            let full: String = portrait.hasSuffix("-portrait")
                ? String(portrait.dropLast("-portrait".count)) + "-full"
                : portrait

            return BossInfo(
                id: idx + 1,
                name: boss.name,
                level: boss.level,
                hp: boss.hp,
                description: boss.description,
                portraitImage: portrait,
                fullImage: full,
                loot: LootPreview.pay(floor: idx + 1),
                // Training Camp floors 1–9 are sparring partners; only the
                // last one is a boss. The bundled list already says so —
                // the server catalog didn't, so a warm cache made every
                // training dummy a "BOSS" again.
                isRealBoss: !(slug.contains("training") && idx + 1 < bosses.count),
                tagline: boss.tagline
            )
        }

        let icon: String = {
            if slug.contains("training") { return GameIcon.battle }
            if slug.contains("catacomb") { return "skull.fill" }
            if slug.contains("volcanic") || slug.contains("forge") { return "flame.fill" }
            if slug.contains("fungal") || slug.contains("grotto") { return "leaf.fill" }
            if slug.contains("scorched") || slug.contains("mine") { return "hammer.fill" }
            if slug.contains("frozen") || slug.contains("abyss") { return "snowflake" }
            if slug.contains("light") || slug.contains("realm") { return "sparkles" }
            if slug.contains("shadow") { return "moon.fill" }
            if slug.contains("clockwork") || slug.contains("citadel") { return "gearshape.fill" }
            if slug.contains("abyssal") || slug.contains("depth") { return "drop.fill" }
            if slug.contains("infernal") || slug.contains("throne") { return "crown.fill" }
            return "building.2.fill"
        }()

        let themeColor: Color = {
            switch sortOrder {
            case 0: return DarkFantasyTheme.glowArena
            case 1: return DarkFantasyTheme.glowMystic
            case 2: return DarkFantasyTheme.glowForge
            case 3: return DarkFantasyTheme.glowNature
            case 4: return DarkFantasyTheme.glowVolcanic
            case 5: return DarkFantasyTheme.glowIce
            case 6: return DarkFantasyTheme.glowTreasure
            case 7: return DarkFantasyTheme.glowShadow
            case 8: return DarkFantasyTheme.glowStone
            case 9: return DarkFantasyTheme.bgDungeonDeep
            default: return DarkFantasyTheme.glowBlood
            }
        }()

        return DungeonInfo(
            id: slug,
            name: name,
            icon: icon,
            description: description,
            minLevel: levelReq,
            maxLevel: parsedBosses.last?.level ?? (levelReq + 10),
            energyCost: energyCost,
            bosses: parsedBosses,
            themeColor: themeColor,
            rewardIcons: ["coloncurrencysign.circle.fill", "sword", "shield.fill", "diamond.fill"]
        )
    }
}

@MainActor
final class DungeonService {
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - List Dungeons (Dynamic)

    /// Every dungeon the player can see, the built-in starters included, with
    /// the drops the server rolls.
    func listDungeons() async -> [DungeonInfo]? {
        guard let result: DungeonListResponse = try? await APIClient.shared.get(
            APIEndpoints.dungeonsList
        ), !result.dungeons.isEmpty else { return nil }
        let tables = result.lootTables ?? []
        return DungeonInfo.merged(withServer: result.dungeons.map { $0.toDungeonInfo() })
            .map { dungeon in dungeon.withLoot(tables.first { $0.dungeonId == dungeon.id }) }
    }

    // MARK: - World Beasts

    /// Who hides at the points of the open world. Empty on an older server.
    func worldBeasts() async -> [WorldBeast] {
        guard let charId = appState.currentCharacter?.id else { return [] }
        let result: WorldBeastsResponse? = try? await APIClient.shared.get(
            APIEndpoints.worldBeasts,
            params: ["character_id": charId]
        )
        return result?.beasts ?? []
    }

    // MARK: - World Deeds

    /// What the map's spots cost and pay this hero today. nil while the server
    /// keeps the deeds shut, or is older than they are: then nothing is paid.
    func worldDeeds() async -> [WorldDeedOffer]? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        let result: WorldDeedsResponse? = try? await APIClient.shared.get(
            APIEndpoints.worldDeeds,
            params: ["character_id": charId]
        )
        guard let result, result.open else { return nil }
        return result.deeds
    }

    enum DeedStart {
        case go(WorldDeedGo)
        case outOfStamina
        case refused(String)
    }

    /// Opens a go at a spot's deed: the server takes the stamina and says
    /// whether the place still pays today.
    func startDeed(_ id: String) async -> DeedStart {
        guard let charId = appState.currentCharacter?.id else { return .refused("No hero") }
        do {
            let go: WorldDeedGo = try await APIClient.shared.post(
                APIEndpoints.worldDeedsStart,
                body: DeedStartBody(characterId: charId, deedId: id)
            )
            appState.currentCharacter?.currentStamina = go.stamina.current
            return .go(go)
        } catch let APIError.clientError(_, message, _) where message.localizedCaseInsensitiveContains("stamina") {
            return .outOfStamina
        } catch let error as APIError {
            return .refused(error.userMessage)
        } catch {
            return .refused("Something went wrong. Please try again.")
        }
    }

    /// Settles a go and returns what the server paid. Safe to repeat, so a
    /// lost answer is asked for again; nil when no word came back at all.
    func finishDeed(sessionId: String, win: Bool, share: Double) async -> WorldDeedPay? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        let body = DeedFinishBody(characterId: charId, sessionId: sessionId, win: win, share: share)
        for wait in [0.0, 1.0] {
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            do {
                let pay: WorldDeedPay = try await APIClient.shared.post(APIEndpoints.worldDeedsFinish, body: body)
                return pay
            } catch APIError.clientError {
                // The server has answered and refused: asking again changes nothing.
                return nil
            } catch {
                continue
            }
        }
        return nil
    }

    private struct DeedStartBody: Encodable {
        let characterId: String
        let deedId: String
    }

    private struct DeedFinishBody: Encodable {
        let characterId: String
        let sessionId: String
        let win: Bool
        let share: Double
    }

    // MARK: - Dungeon Progress

    func getProgress() async -> DungeonProgressSnapshot? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        return try? await APIClient.shared.get(
            APIEndpoints.dungeons,
            params: ["character_id": charId]
        )
    }

    // MARK: - Wake a cleared dungeon

    func wakeOffer(dungeonId: String) async -> DungeonWakeOffer? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        return try? await APIClient.shared.get(APIEndpoints.dungeonsWake, params: ["character_id": charId, "dungeon_id": dungeonId])
    }

    /// Everyone stands up again. Throws the server's refusal.
    func wake(dungeonId: String, pay: DungeonWakePay) async throws -> DungeonWakeResponse {
        guard let charId = appState.currentCharacter?.id else { throw APIError.unauthorized }
        return try await APIClient.shared.post(
            APIEndpoints.dungeonsWake,
            body: DungeonWakeRequest(characterId: charId, dungeonId: dungeonId, pay: pay.rawValue)
        )
    }

    /// Picks up the small thing hidden at a place, 1…10.
    func find(dungeonId: String, place: Int) async throws -> DungeonFindResponse {
        guard let charId = appState.currentCharacter?.id else { throw APIError.unauthorized }
        return try await APIClient.shared.post(
            APIEndpoints.dungeonsFind,
            body: DungeonFindRequest(characterId: charId, dungeonId: dungeonId, place: place)
        )
    }

    // MARK: - Start Dungeon

    /// POST /api/dungeons/abandon — deletes the character's active structured
    /// run (not Dungeon Rush; see `rushAbandon`). Returns true on success.
    func abandon() async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let response: DungeonAbandonResponse = try await APIClient.shared.post(
                APIEndpoints.dungeonsAbandon,
                body: DungeonAbandonRequest(characterId: charId)
            )
            return response.success
        } catch let error as APIError {
            if case .clientError(404, _, _) = error {
                // Nothing to abandon — treat as success so the player can retry.
                return true
            }
            appState.showToast("Couldn't abandon run", subtitle: "Check connection and try again", type: .error)
            return false
        } catch {
            appState.showToast("Couldn't abandon run", subtitle: "Check connection and try again", type: .error)
            return false
        }
    }

    func start(dungeonId: String, difficulty: String, floor: Int? = nil) async -> DungeonStartResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            return try await APIClient.shared.post(
                APIEndpoints.dungeonsStart,
                body: DungeonStartRequest(
                    characterId: charId,
                    dungeonId: dungeonId,
                    difficulty: difficulty,
                    floor: floor
                )
            )
        } catch let error as APIError {
            switch error {
            case .clientError(409, _, _):
                // Offer the exit right in the toast — before AUDIT-2026-10-13
                // H10 nothing on iOS called /dungeons/abandon, so a stuck run
                // locked every dungeon with no way out.
                appState.showToast(
                    "Active run exists",
                    subtitle: "Continue it, or abandon to start fresh",
                    type: .error,
                    actionLabel: "Abandon"
                ) { [weak self] in
                    Task { @MainActor in
                        guard let self else { return }
                        if await self.abandon() {
                            self.appState.showToast("Run abandoned", subtitle: "Tap Fight to start a new one", type: .info)
                        }
                    }
                }
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast("Failed to enter dungeon", subtitle: "Check connection and try again", type: .error)
            }
            return nil
        } catch {
            appState.showToast("Failed to enter dungeon", subtitle: "Check connection and try again", type: .error)
            return nil
        }
    }

    // MARK: - Fight Room

    func fight(runId: String) async -> DungeonFightResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            return try await APIClient.shared.post(
                APIEndpoints.dungeonsFight,
                body: DungeonFightRequest(characterId: charId, runId: runId)
            )
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast("Fight failed", subtitle: "Check connection and try again", type: .error)
            }
            return nil
        } catch {
            appState.showToast("Fight failed", subtitle: "Check connection and try again", type: .error)
            return nil
        }
    }

    // MARK: - Dungeon Rush

    func rushStatus() async -> DungeonRushStateResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        return try? await APIClient.shared.get(
            APIEndpoints.dungeonRushStatus,
            params: ["character_id": charId]
        )
    }

    func rushStart() async -> DungeonRushStateResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            return try await APIClient.shared.post(
                APIEndpoints.dungeonRushStart,
                body: DungeonRushStartRequest(characterId: charId)
            )
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast("Failed to start rush", subtitle: "Check connection and try again", type: .error)
            }
            return nil
        } catch {
            appState.showToast("Failed to start rush", subtitle: "Check connection and try again", type: .error)
            return nil
        }
    }

    func rushFight(runId: String, matchId: String? = nil) async -> DungeonRushFightResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            return try await APIClient.shared.post(
                APIEndpoints.dungeonRushFight,
                body: DungeonRushFightRequest(characterId: charId, runId: runId, matchId: matchId)
            )
        } catch {
            return nil
        }
    }

    func rushAbandon() async {
        guard let charId = appState.currentCharacter?.id else { return }
        let _: DungeonRushAbandonResponse? = try? await APIClient.shared.post(
            APIEndpoints.dungeonRushAbandon,
            body: DungeonRushAbandonRequest(characterId: charId)
        )
    }

    func rushResolve(runId: String, action: String? = nil, artifactId: String? = nil) async -> DungeonRushResolveResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            return try await APIClient.shared.post(
                APIEndpoints.dungeonRushResolve,
                body: DungeonRushResolveRequest(
                    characterId: charId,
                    runId: runId,
                    action: action,
                    artifactId: artifactId
                )
            )
        } catch {
            return nil
        }
    }

    func rushShopBuy(runId: String, slot: Int) async -> DungeonRushShopBuyResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            return try await APIClient.shared.post(
                APIEndpoints.dungeonRushShopBuy,
                body: DungeonRushShopBuyRequest(
                    characterId: charId,
                    runId: runId,
                    slot: slot
                )
            )
        } catch {
            return nil
        }
    }
}
