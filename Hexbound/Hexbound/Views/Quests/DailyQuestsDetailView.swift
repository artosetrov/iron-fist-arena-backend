import SwiftUI

/// The Library as a screen of its own, with the day's quests in the quest book on its table
/// (Art, 2026-12-28: the Library's circle took the place of the Daily Quests one; the list of
/// forged cards that was here became a sheet of the book, `QuestTodayPage`).
///
/// It is pushed, not laid over: toasts, level-ups and the claim's card come up above it. When
/// the day's chest is taken the paid board (`QuestBoardDone`) stands in its place, once; any
/// later visit finds the paid sheet.
struct DailyQuestsDetailView: View {
    /// The quest book opens by itself at the day's quests.
    var opensToday = true

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DailyQuestsViewModel?
    @State private var appearCount = 0

    var body: some View {
        ZStack {
            DarkFantasyTheme.loreNight.ignoresSafeArea()
            if let vm {
                if vm.isBoardUp {
                    QuestBoardDone(quests: vm.quests, bonus: vm.bonusReward,
                                   earnsXp: appState.currentCharacter?.earnsXp ?? true,
                                   plays: vm.boardPlays, onOver: { vm.boardOver() })
                        .transition(.opacity)
                } else {
                    LoreLibraryView(isOnWorldMap: appState.questsPlace == .map, today: vm, opensToday: opensToday)
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeOut(duration: MotionConstants.normal), value: vm?.isBoardUp)
        .claimRewardModal(config: Binding(
            get: { vm?.claimRewardConfig },
            set: { vm?.claimRewardConfig = $0 }
        ))
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if vm == nil { vm = DailyQuestsViewModel(appState: appState, cache: cache) }
            appearCount += 1
        }
        .task(id: appearCount) {
            // Again every time it is back on the screen: a fight may have moved a quest.
            guard appearCount > 0 else { return }
            await vm?.loadQuests()
        }
    }
}
