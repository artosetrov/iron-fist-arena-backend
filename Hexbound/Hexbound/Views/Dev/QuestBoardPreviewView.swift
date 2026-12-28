#if DEBUG
import SwiftUI

// MARK: - The finished board without a server

/// Walks the paid quest board straight from the launch, for the pictures of
/// `.github/workflows/quest-board-pictures.yml`:
///
///     QUEST_BOARD_PREVIEW=1
///
/// `[tour] <name>` marks a picture.
struct QuestBoardPreviewView: View {
    static var isOn: Bool { ProcessInfo.processInfo.environment["QUEST_BOARD_PREVIEW"] == "1" }

    private struct Stop {
        let name: String
        let quests: [Quest]
        var plays = false
        var open: QuestBoardDone.Preview?
        var earnsXp = true
        /// Seconds from the screen's first moment to the picture.
        var wait: Double = 5
        /// Seconds after the picture: a ceremony is read from the film (`film_frames.py`).
        var film: Double = 0
        /// The screen of the stop before, some time later.
        var isLater = false
    }

    @Environment(AppState.self) private var appState
    @State private var stop: Stop?

    private static func quest(_ type: String, _ title: String, _ task: String, gold: Int, xp: Int, gems: Int) -> Quest {
        Quest(id: type, type: type, title: title, description: task, icon: "", target: 1, progress: 1,
              completed: true, rewardClaimed: true, rewardGold: gold, rewardXp: xp, rewardGems: gems)
    }

    private static let mine = quest("gold_mine_collect", "Gold Miner", "Collect from the gold mine 2 times", gold: 1100, xp: 100, gems: 2)
    private static let three = [
        quest("pvp_wins", "Warrior", "Win 3 PvP battles", gold: 300, xp: 150, gems: 0),
        quest("dungeons_complete", "Dungeon Crawler", "Complete a dungeon", gold: 250, xp: 200, gems: 0),
        mine
    ]
    private static let others = [
        quest("gold_spent", "Big Spender", "Spend 1674 gold", gold: 0, xp: 100, gems: 5),
        quest("item_upgrade", "Blacksmith", "Upgrade 2 items", gold: 200, xp: 100, gems: 0),
        quest("consumable_use", "Alchemist", "Use 3 consumables", gold: 150, xp: 80, gems: 0)
    ]

    private static let walk = [
        Stop(name: "found done", quests: three),
        Stop(name: "the board plays", quests: three, plays: true, wait: 0, film: 9),
        Stop(name: "played to its last seal", quests: three, wait: 1, isLater: true),
        Stop(name: "a notice up close", quests: three, open: .notice(mine)),
        Stop(name: "the longest words up close", quests: others, open: .notice(others[1])),
        Stop(name: "the chest is poked", quests: three, open: .chest),
        Stop(name: "the other quests", quests: others),
        Stop(name: "two quests at the level cap", quests: Array(others.prefix(2)), earnsXp: false)
    ]

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let stop {
                QuestBoardDone(quests: stop.quests, bonus: DailyBonusReward(gold: 500, xp: 300, gems: 3),
                               earnsXp: stop.earnsXp, plays: stop.plays, preview: stop.open)
                    .id(stop.name)
            }
        }
        .task { await tour() }
    }

    private func tour() async {
        MockData.injectIntoAppState(appState)
        // The first look at the room is a cold one.
        stop = Self.walk[0]
        try? await Task.sleep(for: .seconds(6))
        for (index, next) in Self.walk.enumerated() {
            if next.plays {
                appState.currencyFlights.withhold(.gold, 500)
                appState.currencyFlights.withhold(.gems, 3)
            }
            if !next.isLater { stop = next }
            try? await Task.sleep(for: .seconds(next.wait))
            say(next.name)
            let started = Date.now
            await photographed(index + 1)
            try? await Task.sleep(for: .seconds(max(0, next.film - Date.now.timeIntervalSince(started))))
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
