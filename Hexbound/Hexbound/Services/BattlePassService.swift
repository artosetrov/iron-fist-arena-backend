import Foundation

private struct BattlePassBuyPremiumResponse: Codable {
    struct BattlePassSummary: Codable {
        let id: String
        let premium: Bool
        let bpXp: Int
    }

    let battlePass: BattlePassSummary
    let gemsRemaining: Int
    let cost: Int
}

@MainActor
final class BattlePassService {
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func loadBattlePass() async -> BattlePassData? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            var bp: BattlePassData = try await APIClient.shared.get(
                APIEndpoints.battlePass,
                params: ["character_id": charId]
            )
            // Tag tracks
            var free = bp.freeRewards
            for i in free.indices { free[i].track = "free" }
            var premium = bp.premiumRewards
            for i in premium.indices { premium[i].track = "premium" }
            bp = BattlePassData(
                seasonName: bp.seasonName,
                currentLevel: bp.currentLevel,
                currentXp: bp.currentXp,
                xpToNext: bp.xpToNext,
                hasPremium: bp.hasPremium,
                freeRewards: free,
                premiumRewards: premium,
                premiumCostGems: bp.premiumCostGems
            )
            return bp
        } catch {
            return nil
        }
    }

    /// Claims all eligible rewards at the given BP level.
    /// Throws on failure so callers can show context-specific messages.
    func claimReward(level: Int) async throws -> BattlePassClaimResponse {
        guard let charId = appState.currentCharacter?.id else {
            throw BattlePassClaimError.noCharacter
        }
        do {
            let response: BattlePassClaimResponse = try await APIClient.shared.post(
                APIEndpoints.battlePassClaim(level),
                body: ["character_id": charId]
            )
            return response
        } catch let error as APIError {
            switch error {
            case .clientError(let code, let msg, _):
                if code == 400 && msg.contains("already claimed") {
                    throw BattlePassClaimError.alreadyClaimed
                } else if code == 400 && msg.contains("not yet reached") {
                    throw BattlePassClaimError.levelNotReached
                } else if code == 409 {
                    throw BattlePassClaimError.inventoryFull
                } else {
                    throw BattlePassClaimError.serverError(msg)
                }
            case .rateLimited:
                throw BattlePassClaimError.rateLimited
            case .unauthorized:
                throw BattlePassClaimError.unauthorized
            default:
                throw BattlePassClaimError.serverError(error.localizedDescription)
            }
        } catch let error as DecodingError {
            throw BattlePassClaimError.serverError(error.localizedDescription)
        }
    }

    func buyPremium() async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let response: BattlePassBuyPremiumResponse = try await APIClient.shared.post(
                APIEndpoints.battlePassBuyPremium,
                body: ["character_id": charId]
            )
            if var char = appState.currentCharacter {
                char.gems = response.gemsRemaining
                appState.currentCharacter = char
            }
            return true
        } catch let error as APIError {
            let subtitle: String
            switch error {
            case .clientError(_, let msg, _), .serverError(_, let msg):
                if msg.contains("Not enough gems") {
                    subtitle = tr("Not enough gems", "Не хватает камней")
                } else if msg.contains("already premium") {
                    subtitle = tr("Already premium", "Премиум уже куплен")
                } else if msg.contains("No active season") {
                    subtitle = tr("No active season available", "Сезон сейчас не идёт")
                } else {
                    subtitle = msg
                }
            default:
                subtitle = error.localizedDescription
            }
            appState.showToast(tr("Failed to buy premium", "Не удалось купить премиум"), subtitle: subtitle, type: .error)
            return false
        } catch {
            appState.showToast(tr("Failed to buy premium", "Не удалось купить премиум"), subtitle: tr("Check connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
            return false
        }
    }
}

// MARK: - Claim Errors

enum BattlePassClaimError: LocalizedError {
    case noCharacter
    case alreadyClaimed
    case levelNotReached
    case inventoryFull
    case rateLimited
    case unauthorized
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .noCharacter: tr("No active character", "Нет активного героя")
        case .alreadyClaimed: tr("Already claimed", "Уже забрано")
        case .levelNotReached: tr("Level not reached yet", "Уровень ещё не взят")
        case .inventoryFull: tr("Inventory full", "Сумка полна")
        case .rateLimited: tr("Too many requests", "Слишком много запросов")
        case .unauthorized: tr("Session expired", "Сессия истекла")
        case .serverError(let msg): msg
        }
    }

    /// User-facing subtitle for the toast
    var toastSubtitle: String {
        switch self {
        case .alreadyClaimed: tr("This reward was already collected", "Эту награду уже забрали")
        case .levelNotReached: tr("Earn more XP to unlock this level", "Набери опыта, чтобы открыть этот уровень")
        case .inventoryFull: tr("Free up inventory space first", "Сначала освободи место в сумке")
        case .rateLimited: tr("Wait a moment and try again", "Подожди немного и попробуй снова")
        case .unauthorized: tr("Please log in again", "Войди заново")
        case .noCharacter: tr("Select a character first", "Сначала выбери героя")
        case .serverError(let msg): msg
        }
    }
}
