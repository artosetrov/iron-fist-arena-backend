import SwiftUI

/// Compact banner showing an active daily quest relevant to the current screen.
/// Place at the top of ScrollView content on Arena, Dungeon, Shop, etc.
/// Automatically hides when quest is claimed or no matching quest exists.
/// Auto-reloads quests from server when cache is nil (after invalidation).
struct ActiveQuestBanner: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    /// Quest types that should appear on this screen (e.g. ["pvp_wins"])
    let questTypes: [String]

    /// `.banner` — the full-width strip (Dungeon, Shop, …).
    /// `.seal` — a painted scroll with a progress badge, for headers that have
    /// no room for a strip (Arena, 2026-12-17). Same data, same claim path.
    enum Style { case banner, seal }
    var style: Style = .banner

    @State private var claimingId: String?
    @State private var hasLoaded = false
    /// Preserve last-known quests so the banner stays visible during background reloads
    @State private var lastKnownQuests: [Quest] = []
    /// 0...1 fill for the Claim button loader. Animated from 0 → 1 while the
    /// claim API call is in flight, giving visible feedback without faking
    /// completion before the server confirms.
    @State private var claimProgress: CGFloat = 0

    /// Matching unclaimed quests from cache (nil = reload in progress → use lastKnownQuests)
    private var activeQuests: [Quest] {
        guard let quests = appState.cachedTypedQuests else { return lastKnownQuests }
        let matching = quests.filter { q in
            questTypes.contains(q.type) && !q.rewardClaimed
        }
        return matching
    }

    private var needsReload: Bool {
        appState.cachedTypedQuests == nil
    }

    var body: some View {
        // Bug #21: wrap in VStack so ForEach insert/remove transitions fire
        // cleanly and the banner has a stable layout container that fills
        // the full available width from its parent.
        VStack(spacing: LayoutConstants.spaceXS) {
            ForEach(style == .seal ? Array(activeQuests.prefix(1)) : activeQuests) { quest in
                questView(quest)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .top)),
                        removal: .opacity.combined(with: .scale(scale: 0.96))
                    ))
            }
        }
        .animation(MotionConstants.smooth, value: activeQuests.map(\.id))
        .animation(MotionConstants.smooth, value: activeQuests.map(\.rewardClaimed))
        .onAppear {
            syncLastKnown()
            if needsReload {
                Task { await reloadQuests() }
            }
        }
        .onChange(of: appState.cachedTypedQuests) { _, newVal in
            if newVal == nil {
                // Cache invalidated — keep showing lastKnownQuests, reload in background
                Task { await reloadQuests() }
            } else {
                // Fresh data arrived — update snapshot
                syncLastKnown()
            }
        }
    }

    /// Snapshot current matching quests so they survive cache invalidation
    private func syncLastKnown() {
        guard let quests = appState.cachedTypedQuests else { return }
        lastKnownQuests = quests.filter { q in
            questTypes.contains(q.type) && !q.rewardClaimed
        }
    }

    // MARK: - Reload

    private func reloadQuests() async {
        let service = QuestService(appState: appState)
        // Silent refresh for the Hub banner — failure here just leaves the
        // previous cached banner on screen until the next successful load.
        _ = try? await service.loadQuests()
    }

    // MARK: - Banner

    @ViewBuilder
    private func questView(_ quest: Quest) -> some View {
        switch style {
        case .banner: questBanner(quest)
        case .seal: questSeal(quest)
        }
    }

    // MARK: - Seal

    /// Scroll + badge. Tap claims a finished quest; otherwise it says what the
    /// quest wants, so the badge never has to carry the description.
    private func questSeal(_ quest: Quest) -> some View {
        let claimable = quest.canClaim
        let isClaimingThis = claimingId == quest.id
        return Button {
            if claimable {
                claimQuest(quest)
            } else {
                HapticManager.selection()
                appState.showToast(quest.dayName(GameTongue.shared.language), subtitle: quest.dayTask(GameTongue.shared.language), type: .quest)
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                Image("arena-quest-scroll")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 52, height: 36)
                    .shadow(color: claimable ? DarkFantasyTheme.goldBright.opacity(0.7) : .clear, radius: 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                Text(claimable ? tr("CLAIM", "ЗАБРАТЬ") : "\(quest.progress)/\(quest.target)")
                    .font(DarkFantasyTheme.body.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize()
                    .foregroundStyle(DarkFantasyTheme.bgAbyss)
                    .padding(.horizontal, LayoutConstants.spaceXS)
                    .background(Capsule().fill(claimable ? DarkFantasyTheme.goldBright : DarkFantasyTheme.cyan))
            }
            .frame(width: 64, height: LayoutConstants.touchComfortable + 4)
            .opacity(isClaimingThis ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(claimingId != nil)
        .accessibilityLabel(
            claimable
                ? tr("Claim quest reward: \(quest.dayName(GameTongue.shared.language))", "Забрать награду за задание: \(quest.dayName(GameTongue.shared.language))")
                : tr("Quest \(quest.dayName(GameTongue.shared.language)): \(quest.dayTask(GameTongue.shared.language)), \(quest.progress) of \(quest.target)", "Задание \(quest.dayName(GameTongue.shared.language)): \(quest.dayTask(GameTongue.shared.language)), \(quest.progress) из \(quest.target)")
        )
    }

    @ViewBuilder
    private func questBanner(_ quest: Quest) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image("arena-quest-scroll")
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: quest.canClaim ? .gold : .round))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(quest.dayName(GameTongue.shared.language))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(quest.dayTask(GameTongue.shared.language))
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: LayoutConstants.spaceXS)

            // Progress / Claim
            if quest.canClaim {
                let isClaimingThis = claimingId == quest.id
                Button {
                    claimQuest(quest)
                } label: {
                    Text(tr("Claim", "Забрать"))
                        .frame(maxWidth: .infinity)
                        .background(alignment: .leading) {
                            // Progress-fill loader — visible only while API call
                            // is in flight. Uses background so it clips to the
                            // button shape without inflating layout via GeometryReader.
                            GeometryReader { geo in
                                Rectangle()
                                    .fill(Color.white.opacity(0.22))
                                    .frame(width: geo.size.width * (isClaimingThis ? claimProgress : 0))
                            }
                            .allowsHitTesting(false)
                        }
                }
                .buttonStyle(.compactPrimary)
                .frame(width: 120, height: 40)
                .disabled(claimingId != nil)
            } else {
                // The count sits inside the bar, as on the achievement rows.
                ForgedProgressBar(fraction: max(0.02, Double(quest.progressFraction)), height: 22)
                    .frame(width: 92)
                    .overlay {
                        Text("\(quest.progress)/\(quest.target)")
                            .font(DarkFantasyTheme.numeral)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .padding(.horizontal, LayoutConstants.spaceSM)
                    }
            }
        }
        // Bug #21: force full-width so the banner spans screen edges
        // consistently with other shop section elements. The outer
        // .padding(.horizontal, screenPadding) in ShopDetailView handles
        // the safe-area gap.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        // A forged strip like the hub's First Win Bonus (Art, 2026-12-22).
        .forgedWell(tint: DarkFantasyTheme.gold)
    }

    // MARK: - Claim

    /// Latency pass (2026-10-15): optimistic, via
    /// `QuestService.claimQuestOptimistically` — the banner slides out and
    /// the CLAIMED modal opens on the tap; a server refusal brings the
    /// banner back, withdraws the modal and toasts the reason. (BUG-51's
    /// original complaint — celebrating on failure and a stale HUD — is
    /// handled there by rollback + authoritative totals.) The 0.9 s fake
    /// progress fill that used to stand in for the round trip is gone.
    private func claimQuest(_ quest: Quest) {
        guard claimingId == nil else { return }
        claimingId = quest.id
        HapticManager.success()
        SFXManager.shared.play(.uiQuestComplete)

        Task {
            let service = QuestService(appState: self.appState)
            await service.claimQuestOptimistically(quest, cache: cache)
            claimingId = nil
            syncLastKnown()
        }
    }
}
