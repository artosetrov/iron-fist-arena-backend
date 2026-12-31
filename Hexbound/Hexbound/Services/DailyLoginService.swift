import Foundation

@MainActor
final class DailyLoginService {
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - Get Status

    func getStatus() async -> DailyLoginData? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let data: DailyLoginData = try await APIClient.shared.get(
                APIEndpoints.dailyLogin,
                params: ["character_id": charId]
            )
            return data
        } catch {
            return nil
        }
    }

    // MARK: - Claim Reward

    func claimReward() async -> DailyLoginClaimResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: DailyLoginClaimResponse = try await APIClient.shared.post(
                APIEndpoints.dailyLoginClaim,
                body: ["character_id": charId]
            )

            appState.applyAuthoritativeRewardState(
                gold: response.gold,
                gems: response.gems
            )
            if response.reward.type == "consumable" || response.gift != nil {
                appState.cachedInventory = nil
            }

            return response
        } catch {
            appState.showToast(tr("Failed to claim reward", "Награду забрать не удалось"), subtitle: tr("Check connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
            return nil
        }
    }
}
