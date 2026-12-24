import SwiftUI

struct DailyQuestsDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DailyQuestsViewModel?
    @State private var showQuestBurst = false
    @State private var burstQuestId: String?
    @State private var appearCount = 0

    var body: some View {
        ZStack {
            // The quest board's room (2026-12-20, canvas board Д1).
            ScreenBackdrop(image: "bg-quest-board")

            if let vm {
                VStack(spacing: 0) {
                    // Reset timer on a forged tag; "All Done!" carries its own.
                    if !(vm.allClaimed && vm.bonusClaimedToday) || vm.quests.isEmpty {
                        TimelineView(.periodic(from: .now, by: 60)) { _ in
                            ForgedTag(text: "New quests in \(timeUntilReset())",
                                      icon: "icon-hourglass", ink: DarkFantasyTheme.gold, height: 28)
                        }
                        .padding(.top, LayoutConstants.spaceSM)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Daily quests reset: \(vm.resetTimeText)")
                    }

                    if vm.quests.isEmpty {
                        // No data to show. Decide between skeleton and error:
                        // - If we have a real errorMessage → show the themed
                        //   error state with the hud-daily-quests asset.
                        // - Otherwise → skeleton (covers first-load and the
                        //   window before `.task` fires loadQuests()).
                        if vm.errorMessage != nil {
                            ErrorStateView(
                                assetIcon: "hud-daily-quests",
                                assetUsesOriginalColor: true,
                                title: "Failed to Load",
                                message: "We couldn't load today's quests. Tap retry to try again.",
                                retryAction: { Task { await vm.loadQuests() } }
                            )
                        } else {
                            ScrollView {
                                LazyVStack(spacing: LayoutConstants.spaceSM) {
                                    ForEach(0..<4, id: \.self) { _ in
                                        SkeletonQuestCard()
                                    }
                                }
                                .padding(.horizontal, LayoutConstants.screenPadding)
                                .padding(.vertical, LayoutConstants.spaceSM)
                            }
                        }
                    } else if vm.allClaimed && vm.bonusClaimedToday {
                        // "All Done!" ceremony — only when every quest is claimed
                        // AND the bonus is already collected for today.
                        allDoneCeremony(vm: vm)
                            .transition(.opacity)
                    } else {
                        // Quest cards scroll; the daily chest stays pinned at
                        // the bottom so the "finish them all" goal is always in view.
                        VStack(spacing: 0) {
                            ScrollView {
                                LazyVStack(spacing: LayoutConstants.spaceMD) {
                                    ForEach(Array(vm.sortedQuests.enumerated()), id: \.element.id) { index, quest in
                                        questCard(quest, vm: vm)
                                            .staggeredAppear(index: index)
                                    }
                                }
                                .padding(.horizontal, LayoutConstants.screenPadding - LayoutConstants.spaceXS)
                                .padding(.top, LayoutConstants.spaceMS)
                                // Clear of the chest's art, which rises over the panel.
                                .padding(.bottom, LayoutConstants.spaceXL)
                            }

                            chestBar(vm: vm)
                        }
                        .transition(.opacity)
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
                Text("Daily Quests")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .onAppear {
            if vm == nil { vm = DailyQuestsViewModel(appState: appState, cache: cache) }
            appearCount += 1
            SFXManager.shared.play(.scrollUnfurl)
        }
        .task(id: appearCount) {
            // Reload quests every time view appears (e.g., after PvP/dungeon)
            guard appearCount > 0 else { return }
            await vm?.loadQuests()
        }
    }

    // MARK: - Quest Banner Art

    /// Painted scene behind a quest card's title (2026-10-18,
    /// `docs/08_prompts/QUEST_BANNERS_PROMPTS.md`): one per quest type, the
    /// subject on the right, the left side dark for the text. nil for a type
    /// without art — the banner keeps its plain fill.
    private func questBannerAsset(for questType: String) -> String? {
        switch questType {
        case "pvp_wins":          return "quest-banner-pvp"
        case "dungeons_complete": return "quest-banner-dungeon"
        case "gold_spent":        return "quest-banner-shop"
        case "item_upgrade":      return "quest-banner-upgrade"
        case "consumable_use":    return "quest-banner-alchemy"
        case "shell_game_play":   return "quest-banner-shell"
        case "gold_mine_collect": return "quest-banner-mine"
        default:                  return nil
        }
    }

    // MARK: - Helpers

    private func timeUntilReset() -> String {
        let now = Date()
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        guard let tomorrow = utc.date(byAdding: .day, value: 1, to: now),
              let midnight = utc.date(from: utc.dateComponents([.year, .month, .day], from: tomorrow))
        else { return "" }
        let remaining = Int(midnight.timeIntervalSince(now))
        let h = remaining / 3600
        let m = (remaining % 3600) / 60
        return "\(h)h \(m)m"
    }

    // MARK: - Layout

    private static let bannerHeight: CGFloat = 92
    private static let bannerTextWidth: CGFloat = 220
    private static let chestArtSize: CGFloat = 84
    /// How far the chest rises over the panel's top edge.
    private static let chestRise: CGFloat = 34
    /// CLAIM on a card and on the chest: a 44 pt plate.
    private static let actionHeight: CGFloat = 44
    private static let goButtonMinHeight: CGFloat = 28   // + compactOutline padding = 44pt target


    // MARK: - Quest Type → Destination Mapping

    private func destinationRoute(for quest: Quest) -> AppRoute? {
        switch quest.type {
        case "pvp_wins":
            return .arena
        case "dungeons_complete":
            return .dungeonMap
        case "gold_spent":
            return .shop
        case "consumable_use", "item_upgrade":
            return .hero
        case "shell_game_play":
            // The store build ships without the Shell Game; the server stops
            // issuing this quest too (backend lib/game/gambling.ts).
            return AppConstants.gamblingMinigamesEnabled ? .shellGame : nil
        case "gold_mine_collect":
            return .goldMine
        default:
            return nil
        }
    }

    /// CTA copy for the "go do it" button on an unfinished quest.
    private func destinationLabel(for quest: Quest) -> String {
        switch quest.type {
        case "pvp_wins":          return "To the Arena"
        case "dungeons_complete": return "To the Dungeons"
        case "gold_spent":        return "To the Shop"
        case "consumable_use",
             "item_upgrade":      return "To the Hero"
        case "shell_game_play":   return "To the Tavern"
        case "gold_mine_collect": return "To the Mine"
        default:                  return "Go"
        }
    }

    private func navigate(to destination: AppRoute) {
        if destination == .shop {
            appState.shopInitialTab = 0
        }
        if destination == .dungeonMap {
            // Mirror the hub ADVENTURES button: Back from the dungeons leads
            // to the city, not to the quests.
            var path = NavigationPath()
            path.append(AppRoute.dungeonMap)
            appState.mainPath = path
        } else {
            appState.mainPath.append(destination)
        }
    }

    // MARK: - Quest Card (Д1 — the painted banner on a forged card)

    @ViewBuilder
    private func questCard(_ quest: Quest, vm: DailyQuestsViewModel) -> some View {
        let isClaiming = vm.claimingQuestId == quest.id
        let destination = destinationRoute(for: quest)

        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            questBanner(quest)

            if !quest.rewardClaimed {
                progressRow(quest)
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                rewardTags(quest)
                Spacer(minLength: 0)
                if quest.canClaim {
                    Button {
                        HapticManager.success()
                        SFXManager.shared.play(.uiQuestComplete)
                        showQuestBurst = true
                        burstQuestId = quest.id
                        Task { await vm.claimQuest(quest) }
                    } label: {
                        Text("Claim")
                            .tracking(2)
                            .padding(.horizontal, LayoutConstants.spaceSM)
                            .frame(minHeight: Self.actionHeight)
                    }
                    .buttonStyle(.compactPrimary)
                    .buttonLoading(isClaiming)
                    .disabled(isClaiming)
                    .accessibilityLabel(Text("Claim reward"))
                } else if quest.rewardClaimed {
                    Text("Claimed")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textStatusGood)
                } else if let destination {
                    Button {
                        navigate(to: destination)
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text(destinationLabel(for: quest))
                            Image("ui-arrow-right")
                                .resizable()
                                .scaledToFit()
                                .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                        }
                        .frame(minHeight: Self.goButtonMinHeight)
                    }
                    .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                }
            }
        }
        .padding(LayoutConstants.spaceMD)
        .opacity(quest.rewardClaimed ? 0.62 : 1)
        .forgedPanel(small: true, glow: quest.canClaim ? DarkFantasyTheme.goldGlow : .clear)
        .overlay(alignment: .topTrailing) {
            // Handed in: the green seal stamped across the card's corner.
            if quest.rewardClaimed {
                Image("slot-seal-claimed")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 66, height: 66)
                    .rotationEffect(.degrees(-14))
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                    .offset(x: -10, y: 10)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            if showQuestBurst && burstQuestId == quest.id {
                GeometryReader { geo in
                    RewardBurstView(style: .claim, isActive: $showQuestBurst)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        .allowsHitTesting(false)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Title and task over the quest's painted scene, which fills the whole
    /// banner; a gold hairline frames it inside the card.
    private func questBanner(_ quest: Quest) -> some View {
        ZStack {
            DarkFantasyTheme.bgTertiary

            if let art = questBannerAsset(for: quest.type) {
                // Pinned right so the subject is never the part that's cropped.
                Color.clear
                    .overlay(alignment: .trailing) {
                        Image(art)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                    }
                    .clipped()
                    .accessibilityHidden(true)

                // Keeps the title and task readable over the painting.
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgSecondary.opacity(0.9), location: 0),
                        .init(color: DarkFantasyTheme.bgSecondary.opacity(0.66), location: 0.45),
                        .init(color: DarkFantasyTheme.bgSecondary.opacity(0), location: 0.8)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .accessibilityHidden(true)
            }

            HStack {
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(quest.title)
                        .font(DarkFantasyTheme.section)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text(quest.description)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: Self.bannerTextWidth, alignment: .leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
        }
        .frame(height: Self.bannerHeight)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .stroke(DarkFantasyTheme.gold.opacity(DarkFantasyTheme.opacityStrong), lineWidth: 1)
        )
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2, y: 1)
    }

    /// The kit's forged bar plus the count it stands for — "1 / 4", never a bare bar.
    private func progressRow(_ quest: Quest) -> some View {
        let done = min(quest.progress, quest.target)
        let fraction = quest.target > 0 ? Double(done) / Double(quest.target) : 0
        return HStack(spacing: LayoutConstants.spaceSM) {
            ForgedProgressBar(fraction: fraction, height: 22)
            Text("\(done) / \(quest.target)")
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(quest.canClaim ? DarkFantasyTheme.goldBright : DarkFantasyTheme.xpRing)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress \(done) of \(quest.target)")
    }

    /// At the level cap XP goes nowhere: no reward tag for it.
    private var earnsXp: Bool { appState.currentCharacter?.earnsXp ?? true }

    /// The quest's rewards, each on a forged tag.
    private func rewardTags(_ quest: Quest) -> some View {
        HStack(spacing: LayoutConstants.spaceXS + 2) {
            if quest.rewardGold > 0 {
                rewardTag(asset: "icon-gold", value: quest.rewardGold, color: DarkFantasyTheme.goldBright, label: "gold")
            }
            if quest.rewardXp > 0, earnsXp {
                rewardTag(asset: "icon-xp", value: quest.rewardXp, color: DarkFantasyTheme.xpRing, label: "XP")
            }
            if let gems = quest.rewardGems, gems > 0 {
                rewardTag(asset: "icon-gems", value: gems, color: DarkFantasyTheme.cyan, label: "gems")
            }
        }
    }

    private func rewardTag(asset: String, value: Int, color: Color, label: String) -> some View {
        ForgedTag(text: "\(value)", icon: asset, ink: color, height: 28)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(value) \(label)")
    }

    // MARK: - Daily Chest (pinned)

    /// The day's chest on a forged panel: the chest rises over its top edge,
    /// one seal per quest handed in, the chest's own rewards, CLAIM when all are in.
    @ViewBuilder
    private func chestBar(vm: DailyQuestsViewModel) -> some View {
        // CLAIM on its own row: beside the chest and three reward tags it pushed
        // the whole screen wider than the phone (QA 2026-12-24).
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
                Image(vm.bonusClaimedToday ? "rush2-chest-gold-open" : "rush2-chest-gold-closed")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: Self.chestArtSize, height: Self.chestArtSize)
                    .shadow(color: vm.canClaimBonus ? DarkFantasyTheme.goldGlow : .clear, radius: 14)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 3)
                    .padding(.top, -Self.chestRise)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: LayoutConstants.spaceXS + 2) {
                    HStack {
                        Text("Daily Chest")
                            .font(DarkFantasyTheme.cardTitle)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .tracking(0.5)
                        Spacer(minLength: 0)
                        Text("\(vm.claimedCount) / \(vm.quests.count)")
                            .font(DarkFantasyTheme.numeral)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .monospacedDigit()
                    }

                    // One socket per quest: the green seal once it is handed in.
                    HStack(spacing: LayoutConstants.spaceXS + 2) {
                        ForEach(0..<vm.quests.count, id: \.self) { index in
                            Image(index < vm.claimedCount ? "slot-seal-claimed" : "fk-icon-round-disabled")
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 28, height: 28)
                        }
                    }
                    .accessibilityHidden(true)

                    if vm.bonusClaimedToday {
                        TimelineView(.periodic(from: .now, by: 60)) { _ in
                            Text("Claimed · next chest in \(timeUntilReset())")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textStatusGood)
                        }
                    } else {
                        // Real chest amounts from GET /api/quests/daily
                        // (`daily_bonus_reward`); the old hard-coded 500 / 10
                        // left out the 300 XP the server also grants.
                        let chest = vm.bonusReward
                        HStack(spacing: LayoutConstants.spaceXS + 2) {
                            if chest.gold > 0 {
                                rewardTag(asset: "icon-gold", value: chest.gold, color: DarkFantasyTheme.goldBright, label: "gold")
                            }
                            if chest.xp > 0, earnsXp {
                                rewardTag(asset: "icon-xp", value: chest.xp, color: DarkFantasyTheme.xpRing, label: "XP")
                            }
                            if chest.gems > 0 {
                                rewardTag(asset: "icon-gems", value: chest.gems, color: DarkFantasyTheme.cyan, label: "gems")
                            }
                        }
                    }
                }
            }

            if vm.canClaimBonus {
                Button {
                    HapticManager.success()
                    SFXManager.shared.play(.uiQuestComplete)
                    Task { await vm.claimBonus() }
                } label: {
                    Text("Claim")
                        .tracking(2)
                        .frame(maxWidth: .infinity, minHeight: Self.actionHeight)
                }
                .buttonStyle(.compactPrimary)
                .buttonLoading(vm.isClaimingBonus)
                .disabled(vm.isClaimingBonus)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD + LayoutConstants.spaceXS)
        .padding(.vertical, LayoutConstants.spaceMD)
        .forgedPanel(glow: vm.canClaimBonus ? DarkFantasyTheme.goldGlow : .clear)
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceXS)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Daily chest, \(vm.claimedCount) of \(vm.quests.count) quests claimed")
    }

    // MARK: - All Done Ceremony

    /// Celebratory state shown when every quest is claimed AND the daily bonus has been collected.
    /// Uses a large victory asset instead of a plain SF Symbol and reuses the ornamental card system.
    @ViewBuilder
    private func allDoneCeremony(vm: DailyQuestsViewModel) -> some View {
        ScrollView {
            VStack(spacing: LayoutConstants.spaceLG) {
                Spacer(minLength: LayoutConstants.spaceXL)

                // Hero asset — large victory artwork
                Image("result-victory")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(maxWidth: 280)
                    .shadow(color: DarkFantasyTheme.gold.opacity(0.35), radius: 24)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 12, y: 6)
                    .accessibilityLabel("All daily quests completed")

                // Ornamental title + subtitle
                OrnamentalTitle(
                    "All Done!",
                    subtitle: "You've claimed every quest and today's bonus."
                )

                // Reset countdown card
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text("New quests in")
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                        .textCase(.uppercase)
                        .tracking(1.5)

                    TimelineView(.periodic(from: .now, by: 60)) { _ in
                        Text(timeUntilReset())
                            .font(DarkFantasyTheme.numeral)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .monospacedDigit()
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, LayoutConstants.spaceLG)
                .padding(.horizontal, LayoutConstants.spaceLG)
                .forgedPanel(glow: DarkFantasyTheme.goldGlow)
                .padding(.horizontal, LayoutConstants.screenPadding)

                Spacer(minLength: LayoutConstants.spaceXL)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
