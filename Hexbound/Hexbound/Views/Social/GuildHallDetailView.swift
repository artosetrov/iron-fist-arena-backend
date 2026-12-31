import SwiftUI

struct GuildHallDetailView: View {
    /// Deep-link: if set, auto-opens SCROLLS tab with this character's thread
    var openMessageTo: String?
    var messageName: String?
    var messageAvatar: String?
    var messageCharacterClass: String?
    /// The rival's profile lies right under this conversation: his portrait goes
    /// back to it instead of pushing a second one.
    var openedFromProfile = false
    /// For pictures of the screen without a server (`DuelPreviewView`, scene `scrolls`):
    /// the model comes filled, nothing is loaded or asked again, no keyboard comes up.
    var isStill = false

    @Environment(AppState.self) var appState
    @Environment(GameDataCache.self) var cache
    @State var vm: GuildHallViewModel?
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    /// Received message picked from the context menu for reporting.
    @State var reportedMessage: DirectMessageItem?
    @FocusState var isComposeFieldFocused: Bool

    var body: some View {
        ZStack {
            // A conversation happens in the pigeon loft, the same room as the
            // mail (2026-12-26; the raven post before that); the hall itself
            // keeps its painted header.
            if vm?.selectedTab == .scrolls, vm?.activeThreadCharacterId != nil {
                ScreenBackdrop(image: "bg-pigeon-loft", scrim: .text)
            } else {
                DarkFantasyTheme.bgPrimary.ignoresSafeArea()
            }

            if let vm {
                // Thread view is full-screen, replaces the tabs entirely
                if vm.selectedTab == .scrolls, vm.activeThreadCharacterId != nil {
                    threadView(vm)
                        .transaction { $0.animation = nil }
                } else if openMessageTo != nil, vm.activeThreadCharacterId == nil {
                    // Deep-link mode: show loading while thread opens (don't flash Guild Hall UI)
                    VStack {
                        Spacer()
                        HexPulseLoader(.compact)
                            .tint(DarkFantasyTheme.gold)
                        Text(tr("Opening conversation...", "Открываем разговор..."))
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                            .padding(.top, LayoutConstants.spaceSM)
                        Spacer()
                    }
                } else {
                    // The hall scrolls away; the banner tabs pin under the
                    // nav bar (2026-11-04, canvas "A · Зал гильдии").
                    ScrollView {
                        LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                            GuildHallHeader()

                            Section {
                                VStack(spacing: LayoutConstants.sectionGap) {
                                    chroniclerLine(vm)
                                        .padding(.horizontal, LayoutConstants.screenPadding)

                                    switch vm.selectedTab {
                                    case .allies: alliesTab(vm)
                                    case .scrolls: scrollsTab(vm)
                                    case .duels: duelsTab(vm)
                                    }

                                    Spacer().frame(height: LayoutConstants.spaceLG)
                                }
                                .padding(.top, LayoutConstants.spaceSM)
                            } header: {
                                bannerTabs(vm)
                                    .padding(.horizontal, LayoutConstants.screenPadding)
                                    .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)
                                    .background(DarkFantasyTheme.bgPrimary)
                            }
                        }
                    }
                    .transaction { $0.animation = nil }
                }
            } else {
                HexPulseLoader(.compact)
                    .tint(DarkFantasyTheme.gold)
            }
        }
        .duelCodeEntry(isPresented: Binding(
            get: { vm?.isEnteringDuelCode ?? false },
            set: { vm?.isEnteringDuelCode = $0 }
        ))
        .navigationBarBackButtonHidden(true)
        // Opaque, in the screen's own colour: the hall header scrolls up
        // beneath the bar, and nothing should show through behind the back button.
        .toolbarBackground(DarkFantasyTheme.bgPrimary, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar(vm?.activeThreadCharacterId != nil ? .hidden : .visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
        }
        .task {
            guard !isStill, let charId = appState.currentCharacter?.id else { return }
            // Reuse the view model on re-appear (back from a profile, a duel…)
            // instead of rebuilding it — a fresh VM reset every tab to its
            // loading state and refetched all three lists (latency pass
            // 2026-10-15). The loads below now revalidate in place.
            let viewModel: GuildHallViewModel
            if let existing = vm {
                viewModel = existing
            } else {
                viewModel = GuildHallViewModel(characterId: charId, appState: appState)
                viewModel.cache = cache
                vm = viewModel
            }

            // Deep-link: open message thread instantly (conversations load in background)
            if let targetId = openMessageTo, let targetName = messageName {
                viewModel.selectedTab = .scrolls
                // Open thread immediately — don't wait for conversations to load
                await viewModel.openThread(characterId: targetId, characterName: targetName, avatar: messageAvatar, characterClass: messageCharacterClass)
            } else {
                // Parallel prefetch all tabs for instant switching
                async let friendsTask: () = viewModel.loadFriends()
                async let challengesTask: () = viewModel.loadChallenges()
                async let scrollsTask: () = viewModel.loadConversations()
                async let metTask: () = viewModel.loadMetWarriors(cache: cache)
                _ = await (friendsTask, challengesTask, scrollsTask, metTask)
            }
        }
        .onChange(of: vm?.selectedTab) { _, newTab in
            guard let vm else { return }
            if newTab == .duels, vm.duelsLoadState == .idle {
                Task { await vm.loadChallenges() }
            }
            if newTab == .scrolls, vm.scrollsLoadState == .idle {
                Task { await vm.loadConversations() }
            }
        }
        .onChange(of: vm?.sendMessageError) { _, error in
            if let error {
                appState.showToast(error, type: .error)
                vm?.sendMessageError = nil
            }
        }
        .onChange(of: vm?.actionError) { _, error in
            if let error {
                appState.showToast(error, type: .error)
                vm?.actionError = nil
            }
        }
        // Duel result sheet removed — challenge fights now navigate to CombatDetailView
        // for full combat playback, then CombatResultDetailView shows the outcome.
    }

    // MARK: - Banner tabs & the Chronicler

    func bannerTabs(_ vm: GuildHallViewModel) -> some View {
        let tabs = GuildHallViewModel.Tab.allCases
        return GuildBannerTabs(
            items: tabs.enumerated().map { index, tab in
                GuildBannerTabs.Item(id: index, title: tab.rawValue.tr, emblem: tab.emblem, badge: vm.badgeCount(for: tab))
            },
            selectedIndex: Binding(
                get: { tabs.firstIndex(of: vm.selectedTab) ?? 0 },
                set: { newValue in
                    if tabs.indices.contains(newValue) {
                        vm.selectedTab = tabs[newValue]
                    }
                }
            )
        )
    }

    /// The keeper of the guild roll says one thing about the open tab.
    func chroniclerLine(_ vm: GuildHallViewModel) -> some View {
        NPCSpeechBubble(speaker: .chronicler, message: chroniclerMessage(vm), isTranslated: true)
    }

    func chroniclerMessage(_ vm: GuildHallViewModel) -> String {
        switch vm.selectedTab {
        case .allies:
            let asking = vm.incomingRequests.count
            if asking > 0 {
                return asking == 1
                    ? language("A warrior asks to raise a banner with you. Answer below.", "Воин просит поднять с тобой знамя. Ответь ниже.")
                    : language("\(asking) warriors ask to raise a banner with you. Answer below.", "Просят поднять с тобой знамя: \(asking). Ответь ниже.")
            }
            if vm.friends.isEmpty {
                if case .error = vm.loadState { return language("The roll of banners is lost for a moment. Try again below.", "Свиток знамён куда-то делся. Попробуй ещё раз ниже.") }
                if vm.loadState != .loaded { return language("Let me find the roll of banners…", "Сейчас найду свиток знамён…") }
            }
            let foughtWait = vm.allySuggestions.isEmpty ? "" : language(" Warriors you fought wait below.", " Ниже ждут те, с кем ты дрался.")
            if vm.friends.isEmpty {
                return vm.allySuggestions.isEmpty
                    ? language("No banners in this hall yet. Rivals from the arena make the best allies.", "Знамён тут пока нет. Лучшие союзники выходят из бывших соперников.")
                    : language("No banners in this hall yet.\(foughtWait)", "Знамён тут пока нет.\(foughtWait)")
            }
            return language("\(vm.friendCount) of \(vm.maxFriends) banners raised.\(foughtWait)", "Знамён поднято: \(vm.friendCount) из \(vm.maxFriends).\(foughtWait)")
        case .scrolls:
            let unread = vm.scrollsBadgeCount
            if unread > 0 {
                return unread == 1
                    ? language("One scroll still sealed. The wax is warm.", "Один свиток не вскрыт. Воск ещё тёплый.")
                    : language("\(unread) scrolls still sealed. The wax is warm.", "Не вскрыто свитков: \(unread). Воск ещё тёплый.")
            }
            return vm.conversations.isEmpty
                ? language("No scrolls yet. You can write to anyone, ally or rival.", "Свитков пока нет. Писать можно любому: и союзнику, и сопернику.")
                : language("Every letter you have traded, kept under seal.", "Вся твоя переписка. Под печатью. Я не читал.")
        case .duels:
            let calls = vm.duelsBadgeCount
            if calls > 0 {
                return calls == 1
                    ? language("A challenge is nailed to the door. You have a day to answer.", "К двери прибит вызов. На ответ у тебя день.")
                    : language("\(calls) challenges are nailed to the door. You have a day to answer.", "Вызовов прибито к двери: \(calls). На ответ у тебя день.")
            }
            return language("Call out an ally or a rival. The winner takes the rating.", "Вызови союзника или соперника. Рейтинг забирает победитель.")
        }
    }

    // MARK: - Helpers

    /// `seed` (the hero's id) gives a hero without a resolvable skin a stable
    /// face from the pool instead of a letter on a plate.
    func characterAvatar(name: String, className: String? = nil, avatar: String? = nil, seed: String? = nil) -> some View {
        AvatarImageView(
            skinKey: avatar,
            characterClass: CharacterClass(rawValue: className ?? "warrior") ?? .warrior,
            size: 40,
            deterministicSeed: seed ?? name
        )
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
        .frame(width: 40, height: 40)
    }

}

extension GuildHallViewModel.Tab {
    /// The empty-state emblem that rides on the tab's banner.
    var emblem: String {
        switch self {
        case .allies: "empty-allies"
        case .scrolls: "empty-scrolls"
        case .duels: "empty-duels"
        }
    }
}

extension GuildHallViewModel {
    func badgeCount(for tab: Tab) -> Int {
        switch tab {
        case .allies: alliesBadgeCount
        case .scrolls: scrollsBadgeCount
        case .duels: duelsBadgeCount
        }
    }
}
