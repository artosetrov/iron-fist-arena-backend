import SwiftUI

struct BattlePassDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: BattlePassViewModel?
    @State private var bpHint: NPCHint?

    var body: some View {
        ZStack {
            // Background image with dark overlay
            GeometryReader { geo in
                Image("bg-forge")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
            .ignoresSafeArea()
            DarkFantasyTheme.bgBackdrop
                .ignoresSafeArea()

            if let vm {
                Group {
                if vm.isLoading && vm.data == nil {
                    // Skeleton battle pass
                    ScrollView {
                        VStack(spacing: LayoutConstants.spaceMD) {
                            SkeletonRect(width: 120, height: 14)
                            SkeletonRect(height: 10)
                            SkeletonRect(height: 40, cornerRadius: LayoutConstants.radiusMD)
                            HStack(spacing: LayoutConstants.spaceSM) {
                                ForEach(0..<6, id: \.self) { _ in
                                    SkeletonBPNode()
                                }
                            }
                        }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.spaceSM)
                    }
                } else if vm.errorMessage != nil {
                    ErrorStateView.loadFailed { Task { await vm.loadBattlePass() } }
                } else if let _ = vm.data {
                    ScrollView {
                        VStack(spacing: LayoutConstants.spaceMD) {
                            // Season + Level + XP Bar
                            headerSection(vm: vm)

                            // Premium button
                            if !vm.hasPremium {
                                premiumButton(vm: vm)
                            }

                            // Free Rewards
                            rewardTrackSection(
                                title: "Free Rewards",
                                rewards: vm.freeRewards,
                                vm: vm
                            )

                            // Premium Rewards
                            rewardTrackSection(
                                title: "Premium Rewards",
                                rewards: vm.premiumRewards,
                                vm: vm
                            )
                        }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.spaceSM)
                    }
                } else {
                    EmptyStateView.generic(title: "No Battle Pass", message: "The battle pass isn't available right now. Check back later!")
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
                Text("Battle Pass")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .contextualHint(bpHint)
        .task {
            if vm == nil { vm = BattlePassViewModel(appState: appState, cache: cache) }
            await vm?.loadBattlePass()
            updateBPHint()
        }
    }

    // MARK: - Contextual Hint

    private func updateBPHint() {
        guard let vm else { return }
        let allRewards = vm.freeRewards + vm.premiumRewards
        let hasUnclaimed = allRewards.contains { vm.rewardState($0) == .claimable }
        bpHint = ContextualHintProvider.battlePassHint(hasUnclaimedRewards: hasUnclaimed)
    }

    // MARK: - Header + XP (combined ornamental panel)

    @ViewBuilder
    private func headerSection(vm: BattlePassViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Season name
            Text(vm.seasonName)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .accessibilityLabel("Season: \(vm.seasonName)")

            // Level + XP text
            HStack {
                Text("Level \(vm.currentLevel)")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .accessibilityLabel("Battle Pass level \(vm.currentLevel)")
                Spacer()
                Text("\(vm.currentXp) / \(vm.xpToNext) XP")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .accessibilityLabel("Experience: \(vm.currentXp) of \(vm.xpToNext)")
            }

            // XP Bar
            ForgedProgressBar(fraction: vm.xpProgress)
                .animation(
                    .easeOut(duration: MotionConstants.progressFillDuration(deltaPercent: vm.xpProgress * 100)),
                    value: vm.xpProgress
                )
            .accessibilityLabel("Experience progress")
            .accessibilityValue("\(Int(vm.xpProgress * 100))% complete")
        }
        .padding(LayoutConstants.spaceMD)
        .forgedPanel()
    }

    // MARK: - Premium Button

    @ViewBuilder
    private func premiumButton(vm: BattlePassViewModel) -> some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            appState.mainPath.append(AppRoute.currencyPurchase(initialTab: 2))
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(systemName: "star.fill")
                Text("Upgrade to Premium")
            }
        }
        .buttonStyle(.primary)
        .shimmer(color: DarkFantasyTheme.gold, duration: 3)
        // The sheen follows the plate's cut corners instead of a square box
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG))
        .glowPulse(color: DarkFantasyTheme.goldBright, intensity: 0.5, isActive: true)
    }

    // MARK: - Reward Track

    @ViewBuilder
    private func rewardTrackSection(title: String, rewards: [BPReward], vm: BattlePassViewModel) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            Text(title)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        ForEach(Array(rewards.enumerated()), id: \.element.id) { index, reward in
                            BPRewardNodeView(
                                reward: reward,
                                state: vm.rewardState(reward)
                            ) {
                                HapticManager.medium()
                                SFXManager.shared.play(.chainBreak)
                                SFXManager.shared.play(.magicSpark)
                                Task { await vm.claimReward(reward) }
                            }
                            .id(reward.level)
                            .staggeredAppear(index: index)
                        }
                    }
                    .padding(.vertical, LayoutConstants.spaceXS)
                }
                // One is taken: the strip goes on to the next (its CLAIM stood half off the edge).
                .onChange(of: rewards.first(where: { vm.rewardState($0) == .claimable })?.level) { _, next in
                    guard let next else { return }
                    withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                        proxy.scrollTo(next, anchor: .center)
                    }
                }
                .onAppear {
                    // Scroll to first claimable or current level
                    let target = rewards.first(where: { vm.rewardState($0) == .claimable })?.level
                        ?? rewards.first(where: { $0.level >= vm.currentLevel })?.level
                    if let target {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                                proxy.scrollTo(target, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell()
    }
}
