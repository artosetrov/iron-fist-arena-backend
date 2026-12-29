import Foundation

private struct LeaderboardResponse: Codable {
    let rating: [LeaderboardEntry]
    let level: [LeaderboardEntry]
    let gold: [LeaderboardEntry]
    /// The asking hero's place on each board; nil from an older server.
    let mine: [String: Int]?
}

/// The boards, and where the hero stands on each, in the hundred or past it.
struct LadderBoards {
    let entries: [String: [LeaderboardEntry]]
    let places: [String: Int]
}

@MainActor
final class LeaderboardService {
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func loadLeaderboard() async -> LoadOutcome<LadderBoards> {
        do {
            let response: LeaderboardResponse = try await APIClient.shared.get(
                APIEndpoints.leaderboard,
                params: ["limit": "100", "character_id": appState.currentCharacter?.id].compactMapValues { $0 }
            )
            var result: [String: [LeaderboardEntry]] = [
                "rating": response.rating,
                "level": response.level,
                "gold": response.gold,
            ]
            for key in result.keys {
                guard var entries = result[key] else { continue }
                for i in entries.indices where entries[i].rank == 0 {
                    entries[i].rank = i + 1
                }
                result[key] = entries
            }
            return .loaded(LadderBoards(entries: result, places: response.mine ?? [:]))
        } catch {
            // Never return an empty dictionary here: the caller would assign and
            // cache it, wiping a good leaderboard on one failed refresh.
            return .failed(error)
        }
    }

    func searchPlayers(query: String) async throws -> [LeaderboardSearchResult] {
        let response: LeaderboardSearchResponse = try await APIClient.shared.get(
            APIEndpoints.leaderboardSearch,
            params: ["q": query]
        )
        return response.results
    }
}
