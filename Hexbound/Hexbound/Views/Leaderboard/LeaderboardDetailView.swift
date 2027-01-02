import SwiftUI

/// The hall of champions (2026-12-19, canvas "кит v2 и экраны", board Л1): the
/// painted hall behind it, the top three on a podium, everyone else on forged
/// rows, your own row pinned at the bottom. Search opens from the lens in the
/// header. Pieces: `LeaderboardRowView.swift`.
struct LeaderboardDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: LeaderboardViewModel?
    @State private var searchOpen = false
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        ZStack {
            // The hall of champions (2026-12-19).
            ScreenBackdrop(image: "bg-hall-of-champions")

            if let vm {
                VStack(spacing: 0) {
                    if searchOpen {
                        searchBar(vm: vm)
                    }

                    if !vm.isSearchActive {
                        TabSwitcher(
                            tabs: LeaderboardViewModel.tabs,
                            selectedIndex: Binding(
                                get: { vm.selectedTab },
                                set: { vm.selectedTab = $0 }
                            )
                        )
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)
                        .accessibilityLabel("Leaderboard tabs: \(LeaderboardViewModel.tabs.joined(separator: ", "))")
                        .accessibilityValue("Current tab: \(LeaderboardViewModel.tabs[vm.selectedTab])")
                    }

                    if vm.isSearchActive {
                        searchResultsContent(vm: vm)
                    } else if vm.showsErrorState {
                        ErrorStateView.loadFailed(message: vm.errorMessage) { Task { await vm.loadLeaderboard() } }
                    } else if vm.isLoading && vm.currentEntries.isEmpty {
                        LazyVStack(spacing: LayoutConstants.spaceXS) {
                            ForEach(0..<8, id: \.self) { index in
                                SkeletonLeaderboardRow()
                                    .staggeredAppear(index: index)
                            }
                        }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.spaceSM)
                        Spacer(minLength: 0)
                    } else if vm.currentEntries.isEmpty {
                        EmptyStateView.leaderboard
                    } else {
                        hall(vm: vm)
                    }
                }
                .transaction { $0.animation = nil }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(tr("Leaderboard", "Доска имён"))
                    .font(DarkFantasyTheme.section)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    toggleSearch()
                } label: {
                    // TODO: replace with asset — no painted lens in the catalog yet.
                    GameGlyph(searchOpen ? "xmark" : "magnifyingglass")
                        .font(DarkFantasyTheme.iconMedium)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
                .buttonStyle(.forgedIcon(.round))
                .accessibilityLabel(searchOpen ? "Close search" : "Search by name")
            }
            .noGlassPlatter()
        }
        .onAppear {
            AmbientManager.shared.setZone(.hallOfFame)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
        .task {
            if vm == nil { vm = LeaderboardViewModel(appState: appState, cache: cache) }
            await vm?.loadLeaderboard()
        }
    }

    // MARK: - The hall

    @ViewBuilder
    private func hall(vm: LeaderboardViewModel) -> some View {
        let kind = LadderValueKind(tabKey: LeaderboardViewModel.tabKeys[vm.selectedTab])
        let entries = vm.currentEntries
        let rest = Array(entries.dropFirst(3))

        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: LayoutConstants.spaceSM) {
                    LeaderboardPodium(
                        entries: Array(entries.prefix(3)),
                        valueKind: kind,
                        myCharacterId: vm.myCharacterId,
                        onTap: openProfile
                    )

                    ForgedDivider()
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.spaceXS)

                    LazyVStack(spacing: 6) {
                        ForEach(Array(rest.enumerated()), id: \.element.id) { index, entry in
                            let isMe = entry.characterId == vm.myCharacterId
                            LeaderboardRowView(
                                entry: entry,
                                isSelf: isMe,
                                valueKind: kind,
                                onTap: isMe ? nil : { openProfile(entry) }
                            )
                            .id(entry.characterId)
                            .staggeredAppear(index: min(index, 8))
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                }
                .padding(.bottom, LayoutConstants.spaceMD)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                pinnedSelf(vm: vm, kind: kind, proxy: proxy)
            }
        }
    }

    /// Your own row, always on screen: from the board when you are on it (a tap
    /// brings the list to you), else your hero with his place past the list's end.
    @ViewBuilder
    private func pinnedSelf(vm: LeaderboardViewModel, kind: LadderValueKind, proxy: ScrollViewProxy) -> some View {
        if let me = appState.currentCharacter {
            let mine = vm.currentEntries.first { $0.characterId == me.id }
            Group {
                if let mine {
                    LeaderboardRowView(entry: mine, isSelf: true, valueKind: kind) {
                        withAnimation(MotionConstants.smooth) {
                            proxy.scrollTo(mine.characterId, anchor: .center)
                        }
                    }
                } else {
                    LeaderboardRowView(
                        place: vm.myRank,
                        name: me.characterName,
                        characterClass: me.characterClass,
                        avatar: me.avatar,
                        level: me.level,
                        value: value(of: me, kind: kind),
                        tierKey: me.pvpRank.key,
                        valueKind: kind,
                        isSelf: true,
                        onTap: nil
                    )
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceLG)
            .padding(.bottom, LayoutConstants.spaceSM)
            .background {
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 0),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.92), location: 0.45),
                        .init(color: DarkFantasyTheme.bgPrimary, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
            }
        }
    }

    private func value(of hero: Character, kind: LadderValueKind) -> Int {
        switch kind {
        case .rating: hero.pvpRating
        case .level: hero.level
        case .gold: hero.gold
        }
    }

    private func openProfile(_ entry: LeaderboardEntry) {
        appState.mainPath.append(AppRoute.characterProfile(
            characterId: entry.characterId,
            characterName: entry.characterName
        ))
    }

    private func toggleSearch() {
        if searchOpen {
            vm?.clearSearch()
            isSearchFocused = false
            searchOpen = false
        } else {
            searchOpen = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { isSearchFocused = true }
        }
    }

    // MARK: - Search

    /// The name field in a forged trough, under the header.
    private func searchBar(vm: LeaderboardViewModel) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            // TODO: replace with asset — no painted lens in the catalog yet.
            GameGlyph("magnifyingglass")
                .font(DarkFantasyTheme.iconMedium)
                .foregroundStyle(DarkFantasyTheme.goldDim)
                .accessibilityHidden(true)

            TextField("", text: Binding(
                get: { vm.searchText },
                set: { vm.searchText = $0 }
            ), prompt: Text(tr("Search by name…", "Поиск по имени…"))
                .foregroundStyle(DarkFantasyTheme.ladderSub))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.ladderName)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($isSearchFocused)
                .onChange(of: vm.searchText) {
                    vm.onSearchTextChanged()
                }
                .submitLabel(.search)

            if vm.isSearchActive {
                Button {
                    vm.clearSearch()
                } label: {
                    GameGlyph("xmark")
                }
                .buttonStyle(.closeButton)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .frame(height: LayoutConstants.inputHeight)
        .forgedPanel(small: true, glow: isSearchFocused ? DarkFantasyTheme.gold.opacity(0.35) : .clear)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceXS)
        .padding(.bottom, LayoutConstants.spaceSM)
    }

    @ViewBuilder
    private func searchResultsContent(vm: LeaderboardViewModel) -> some View {
        let trimmedCount = vm.searchText.trimmingCharacters(in: .whitespaces).count

        if vm.isSearching {
            VStack(spacing: LayoutConstants.spaceMD) {
                Spacer()
                HexPulseLoader(.compact)
                    .tint(DarkFantasyTheme.gold)
                Text(tr("Searching...", "Ищем..."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderSub)
                Spacer()
            }
        } else if vm.searchError {
            VStack(spacing: LayoutConstants.spaceMD) {
                Spacer()
                Text(tr("Search failed", "Поиск не удался"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.ladderName)
                Button(tr("Retry", "Ещё раз")) { vm.retrySearch() }
                    .buttonStyle(.secondary)
                    .fixedSize()
                    .accessibilityLabel("Retry search")
                Spacer()
            }
        } else if vm.searchResults.isEmpty && trimmedCount >= 2 {
            VStack(spacing: LayoutConstants.spaceSM) {
                Spacer()
                Text(tr("No warriors found", "Бойцов не найдено"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.ladderName)
                Text(tr("Try a different name", "Попробуй другое имя"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderSub)
                Spacer()
            }
        } else if trimmedCount < 2 {
            VStack {
                Spacer()
                Text(tr("Type at least 2 characters", "Введи хотя бы 2 буквы"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderSub)
                Spacer()
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(Array(vm.searchResults.enumerated()), id: \.element.id) { index, result in
                        let isMe = result.characterId == vm.myCharacterId
                        LeaderboardRowView(
                            place: nil,
                            name: result.characterName,
                            characterClass: CharacterClass(rawValue: result.characterClass) ?? .warrior,
                            avatar: result.avatar,
                            level: result.level,
                            value: result.rating,
                            tierKey: nil,
                            valueKind: .rating,
                            isSelf: isMe,
                            eye: result.eye,
                            onTap: isMe ? nil : {
                                appState.mainPath.append(AppRoute.characterProfile(
                                    characterId: result.characterId,
                                    characterName: result.characterName
                                ))
                            }
                        )
                        .staggeredAppear(index: min(index, 8))
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.vertical, LayoutConstants.spaceSM)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }
}
