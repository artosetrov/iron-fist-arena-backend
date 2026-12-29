import SwiftUI

struct BattlePassDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: BattlePassViewModel?
    @State private var bpHint: NPCHint?
    @State private var asksPremium = false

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
                                VStack(spacing: LayoutConstants.spaceXS) {
                                    premiumButton(vm: vm)
                                    premiumWaiting(vm: vm)
                                }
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
        .forgedDialog(
            "Open Premium Rewards?",
            isPresented: $asksPremium,
            medal: .key,
            message: premiumMessage,
            actions: premiumActions
        )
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

    private static func seasonEnd(_ days: Int) -> String {
        days == 0 ? "Ends today" : days == 1 ? "Ends tomorrow" : "Ends in \(days) days"
    }

    @ViewBuilder
    private func headerSection(vm: BattlePassViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Season name
            Text(vm.seasonName)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .accessibilityLabel("Season: \(vm.seasonName)")
            // The premium row is sold until the season ends: the day has to be in sight
            // (QA 2026-12-29, fourteen days before the end and not a word of it).
            if let days = vm.data?.daysLeft() {
                Text(Self.seasonEnd(days))
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(days <= 14 ? DarkFantasyTheme.textWarning : DarkFantasyTheme.textTertiary)
            }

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

    // The premium row is opened for gems (`/battle-pass/buy-premium`). The button
    // used to lead to the shop's monthly Premium Pass, which costs money and does
    // not open this row (QA 2026-12-28).
    private var premiumCost: Int { vm?.data?.premiumCostGems ?? 0 }
    private var gemsShort: Int { max(0, premiumCost - (appState.currentCharacter?.gems ?? 0)) }

    private var premiumMessage: String {
        let price = gemsShort > 0
            ? "It costs \(premiumCost) gems, you are \(gemsShort) short."
            : "\(premiumCost) gems open the premium row until this season ends."
        guard let vm, !vm.waitingPremium.isEmpty else { return price }
        let worth = vm.waitingPremiumWorth.replacingOccurrences(of: " · ", with: ", ")
        return price + " Your levels have already put aside \(worth)."
    }

    /// What the levels already passed have put aside on the premium row.
    @ViewBuilder
    private func premiumWaiting(vm: BattlePassViewModel) -> some View {
        let count = vm.waitingPremium.count
        if count > 0 {
            VStack(spacing: LayoutConstants.space2XS) {
                Text(count == 1 ? "1 reward already waits for you" : "\(count) rewards already wait for you")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Text(vm.waitingPremiumWorth)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }
    }

    private var premiumActions: [ForgedDialogAction] {
        if gemsShort > 0 {
            return [
                ForgedDialogAction(title: "To the Gems") {
                    appState.mainPath.append(AppRoute.currencyPurchase(initialTab: 1))
                },
                .cancel(),
            ]
        }
        return [
            ForgedDialogAction(title: "Open — \(premiumCost) Gems") { vm?.buyPremium() },
            .cancel(),
        ]
    }

    @ViewBuilder
    private func premiumButton(vm: BattlePassViewModel) -> some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            asksPremium = true
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("Open Premium Rewards")
                if let cost = vm.data?.premiumCostGems {
                    Image("icon-gems")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                    Text("\(cost)")
                        .monospacedDigit()
                }
            }
        }
        .buttonStyle(.primary)
        .disabled(vm.isBuyingPremium || vm.data?.premiumCostGems == nil)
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
