import SwiftUI

struct AchievementsDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: AchievementsViewModel?
    @State private var achievementHint: NPCHint?
    /// The Book (lore) opens over this screen: the chronicler keeps both.
    @State private var showBook = false
    /// Every thing found, and its tale.
    @State private var showCollection = false

    var body: some View {
        ZStack {
            ScreenBackdrop(image: "bg-hall-of-champions", scrim: .text)

            if let vm {
                VStack(spacing: 0) {
                    // How far you are, as a forged bar with the count set in it.
                    HStack(spacing: LayoutConstants.spaceSM) {
                        ForgedProgressBar(
                            fraction: vm.totalCount > 0 ? Double(vm.completedCount) / Double(vm.totalCount) : 0,
                            height: 26
                        )
                        .overlay {
                            Text(tr("\(vm.completedCount) / \(vm.totalCount) Earned", "Получено: \(vm.completedCount) / \(vm.totalCount)"))
                                .font(DarkFantasyTheme.numeral)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                        }
                        if vm.unclaimedCount > 0 {
                            ForgedTag(text: tr("\(vm.unclaimedCount) to Claim", "Забрать: \(vm.unclaimedCount)"), ink: DarkFantasyTheme.goldBright, height: 28)
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.vertical, LayoutConstants.spaceXS)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Achievements: \(vm.completedCount) of \(vm.totalCount) completed, \(vm.unclaimedCount) to claim")

                    Button {
                        showCollection = true
                    } label: {
                        ForgedTag(text: tr("The Collection", "Коллекция"), ink: DarkFantasyTheme.goldBright, height: 28)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Every item you have found, with its tale")

                    // Tab switcher with badge overlays (H4 fix)
                    tabSwitcherWithBadges(vm: vm)
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)

                    // What this page is and how to earn from it, in one line.
                    HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                        Image("slot-seal-claimed")
                            .resizable().scaledToFit()
                            .frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                        Text(tr("\(AchievementsViewModel.tabBlurbs[vm.selectedTab]) When a bar is full, tap Claim for the reward.", "\(AchievementsViewModel.tabBlurbs[vm.selectedTab]) Когда полоса заполнится, жми «Забрать»."))
                            .font(DarkFantasyTheme.tale)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding + LayoutConstants.spaceXS)
                    .padding(.bottom, LayoutConstants.spaceXS)
                    .animation(.easeInOut(duration: 0.2), value: vm.selectedTab)

                    // Content
                    if vm.isLoading && vm.achievements.isEmpty {
                        ScrollView {
                            LazyVStack(spacing: LayoutConstants.spaceSM) {
                                ForEach(0..<5, id: \.self) { _ in
                                    SkeletonAchievementCard()
                                }
                            }
                            .padding(.horizontal, LayoutConstants.screenPadding)
                            .padding(.vertical, LayoutConstants.spaceSM)
                        }
                    } else if vm.showsErrorState {
                        ErrorStateView.loadFailed(message: vm.errorMessage) { Task { await vm.loadAchievements() } }
                    } else if vm.filteredAchievements.isEmpty {
                        EmptyStateView.noAchievements
                    } else {
                        ScrollView {
                            LazyVStack(spacing: LayoutConstants.spaceSM) {
                                ForEach(Array(vm.filteredAchievements.enumerated()), id: \.element.id) { index, achievement in
                                    AchievementCardView(
                                        achievement: achievement,
                                        onClaim: {
                                            Task { await vm.claim(achievement) }
                                        }
                                    )
                                    .staggeredAppear(index: index)
                                }
                            }
                            .padding(.horizontal, LayoutConstants.screenPadding)
                            .padding(.top, LayoutConstants.spaceSM)
                            .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM) // M3 fix: safe area
                        }
                        .transition(.opacity) // M2 fix: was .opacity.combined(with: .scale(0.98))
                    }
                }
                .transaction { $0.animation = nil }
            }
        }
        .claimRewardModal(config: Binding(
            get: { vm?.claimRewardConfig },
            set: { vm?.claimRewardConfig = $0 }
        ))
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                // Between the arrow and The Book it was cut to "Achieve…".
                Text(tr("Achievements", "Летопись"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showBook = true
                } label: {
                    ForgedTag(text: tr("The Book", "Книга"), ink: DarkFantasyTheme.goldBright, height: 28)
                        .frame(minHeight: 44)
                }
                .accessibilityLabel("Open the Book of Skargath")
            }
            .noGlassPlatter()
        }
        .fullScreenCover(isPresented: $showBook) {
            LoreLibraryView()
                .environment(appState)
        }
        .fullScreenCover(isPresented: $showCollection) {
            ItemCollectionView()
                .environment(appState)
        }
        .contextualHint(achievementHint)
        .task {
            if vm == nil { vm = AchievementsViewModel(appState: appState, cache: cache) }
            await vm?.loadAchievements()
            if let vm { achievementHint = ContextualHintProvider.achievementsHint(hasUnclaimedRewards: vm.unclaimedCount > 0) }
        }
    }

    // MARK: - Tab Switcher with Badge Overlays (H4 fix)

    @ViewBuilder
    private func tabSwitcherWithBadges(vm: AchievementsViewModel) -> some View {
        TabSwitcher(
            tabs: AchievementsViewModel.tabs,
            selectedIndex: Binding(
                get: { vm.selectedTab },
                set: { vm.selectedTab = $0 }
            )
        )
        .accessibilityLabel("Achievement tabs: \(AchievementsViewModel.tabs.joined(separator: ", "))")
        .accessibilityValue("Current tab: \(AchievementsViewModel.tabs[vm.selectedTab])")
        .overlay {
            // Badge overlays for unclaimed counts per tab
            GeometryReader { geo in
                let tabWidth = geo.size.width / CGFloat(AchievementsViewModel.tabs.count)
                ForEach(AchievementsViewModel.tabs.indices, id: \.self) { index in
                    let count = vm.unclaimedCountForTab(index)
                    if count > 0 && index != vm.selectedTab {
                        Text("\(count)")
                            .font(DarkFantasyTheme.badge)
                            .foregroundStyle(DarkFantasyTheme.badgeStudInk)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(DarkFantasyTheme.danger))
                            .overlay(Circle().stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1.5))
                            .position(
                                x: tabWidth * CGFloat(index) + tabWidth - 14,
                                y: 6
                            )
                            .allowsHitTesting(false)
                    }
                }
            }
        }
    }
}
