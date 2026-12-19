import SwiftUI

/// Full-page opponent profile (replaced a modal sheet, removed 2026-10-14).
/// Pushed via AppRoute.characterProfile onto the NavigationStack.
/// Shows portrait+equipment card, action buttons with new friend UX, PvP stats, and stats.
struct CharacterProfileView: View {
    let characterId: String
    let characterName: String

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var profile: OpponentProfile?
    @State private var isLoading = true
    @State private var errorMessage: String?

    // Friendship state
    @State private var friendshipState: FriendshipButtonState = .none

    // Challenge state
    @State private var challengeSent = false

    // Friend chip animation
    @State private var showFriendChip = false

    /// Report sheet. UGC reporting is required by App Store guideline 1.2, and
    /// this profile is the only place a player can be reported as a person
    /// rather than through one of their messages (GuildHallScrollsTab).
    @State private var showReportDialog = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            if isLoading {
                loadingView
            } else if let error = errorMessage {
                errorView(error)
            } else if let profile {
                profilePage(profile)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            ToolbarItem(placement: .principal) {
                Text(characterName)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .task {
            await loadProfile()
        }
        .transaction { $0.animation = nil }
    }

    // MARK: - Loading / Error

    private var loadingView: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            HexPulseLoader(.compact)
                .tint(DarkFantasyTheme.gold)
                .scaleEffect(1.3)
            Text("Loading profile...")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(DarkFantasyTheme.cinematicTitle)
                .foregroundStyle(DarkFantasyTheme.danger)

            Text(message)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button("Retry") { Task { await loadProfile() } }
                .buttonStyle(.primary)
        }
        .padding(LayoutConstants.screenPadding)
    }

    // MARK: - Main Page

    private func profilePage(_ profile: OpponentProfile) -> some View {
        ScrollView {
            VStack(spacing: LayoutConstants.spaceMD) {
                // Portrait + equipment grid
                IntegratedCharacterCard(
                    display: profile,
                    equippedItems: profile.equipment ?? [],
                    backdrop: "bg-hero-hall",
                    portraitInfo: {
                        CharacterPortraitRankInfo(
                            rank: profile.pvpRank,
                            rating: profile.pvpRating
                        )
                    },
                    footer: {
                        HPBarView(
                            currentHp: profile.currentHp,
                            maxHp: profile.maxHp,
                            size: .large,
                            label: "HP"
                        )
                    }
                )

                // Friend status chip — appears below card when request sent or is friend
                friendStatusRow

                // Action buttons
                actionButtons

                // Report — low-emphasis, required for UGC (App Store 1.2)
                reportButton(profile)

                // PvP stats — unified full widget
                PvPStatsWidget(.full, data: profile)

                GoldDivider()

                // Base stats with player comparison
                baseStatsSection(profile)

                GoldDivider()

                // Derived stats
                derivedStatsSection(profile)

                Spacer(minLength: LayoutConstants.spaceLG)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceMD)
            .padding(.bottom, LayoutConstants.spaceLG)
        }
    }

    // MARK: - Report

    private func reportButton(_ profile: OpponentProfile) -> some View {
        Button {
            showReportDialog = true
        } label: {
            HStack(spacing: LayoutConstants.spaceXS) {
                Image(systemName: "flag")
                Text("Report player")
            }
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textTertiary)
            .frame(maxWidth: .infinity)
            .frame(height: LayoutConstants.buttonHeightMD)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Report this player")
        .reportPlayerDialog(
            isPresented: $showReportDialog,
            targetId: profile.id,
            targetName: profile.characterName,
            context: .profile
        )
    }

    // MARK: - Friend Status Row (new UX)

    @ViewBuilder
    private var friendStatusRow: some View {
        switch friendshipState {
        case .requestSent:
            HStack(spacing: LayoutConstants.spaceXS) {
                Image("hud-inbox")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                Text("Request Sent")
                    .font(DarkFantasyTheme.body.bold())
            }
            .foregroundStyle(DarkFantasyTheme.gold)
            .padding(.horizontal, LayoutConstants.spaceSM + 2)
            .padding(.vertical, LayoutConstants.spaceXS)
            .background(
                Capsule()
                    .fill(DarkFantasyTheme.gold.opacity(0.1))
                    .overlay(Capsule().stroke(DarkFantasyTheme.gold.opacity(0.3), lineWidth: 1))
            )
            .opacity(showFriendChip ? 1 : 0)
            .scaleEffect(showFriendChip ? 1 : 0.85)
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: showFriendChip)
            .frame(maxWidth: .infinity, alignment: .leading)

        case .requestReceived:
            HStack(spacing: LayoutConstants.spaceXS) {
                Image("hud-inbox")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                Text("Wants to be an ally")
                    .font(DarkFantasyTheme.body.bold())
            }
            .foregroundStyle(DarkFantasyTheme.success)
            .padding(.horizontal, LayoutConstants.spaceSM + 2)
            .padding(.vertical, LayoutConstants.spaceXS)
            .background(
                Capsule()
                    .fill(DarkFantasyTheme.success.opacity(0.1))
                    .overlay(Capsule().stroke(DarkFantasyTheme.success.opacity(0.3), lineWidth: 1))
            )
            .frame(maxWidth: .infinity, alignment: .leading)

        case .friends:
            HStack(spacing: LayoutConstants.spaceXS) {
                Image(systemName: "person.2.fill")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                Text("Ally")
                    .font(DarkFantasyTheme.body.bold())
            }
            .foregroundStyle(DarkFantasyTheme.success)
            .padding(.horizontal, LayoutConstants.spaceSM + 2)
            .padding(.vertical, LayoutConstants.spaceXS)
            .background(
                Capsule()
                    .fill(DarkFantasyTheme.success.opacity(0.1))
                    .overlay(Capsule().stroke(DarkFantasyTheme.success.opacity(0.3), lineWidth: 1))
            )
            .frame(maxWidth: .infinity, alignment: .leading)

        default:
            EmptyView()
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Row 1: Challenge (full width)
            Button { sendChallenge() } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    if challengeSent {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Challenge Sent")
                    } else {
                        GameGlyph("flame.fill")
                        Text("Challenge")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(challengeSent)

            // Row 2: Message + dynamic friend button
            HStack(spacing: LayoutConstants.spaceSM) {
                // Message always present
                Button(action: navigateToMessage) {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image("hud-inbox")
                            .resizable()
                            .scaledToFit()
                            .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                        Text("Message")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)

                // Friend button — changes shape by state
                friendActionButton
            }
        }
    }

    @ViewBuilder
    private var friendActionButton: some View {
        switch friendshipState {
        case .none:
            Button { sendFriendRequest() } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(systemName: "person.badge.plus")
                    Text("Add Ally")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)

        case .requestSent:
            // Button disappears — chip shows above
            EmptyView()

        case .requestReceived:
            Button { acceptFriendRequest() } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(systemName: "checkmark")
                    Text("Accept")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)

        case .friends:
            // Show ··· context menu (remove/block)
            Menu {
                Button(role: .destructive) {
                    removeFriend()
                } label: {
                    Label("Remove Ally", systemImage: "person.badge.minus")
                }
            } label: {
                Text("···")
                    .font(DarkFantasyTheme.section.bold())
                    .frame(width: 52, height: 44)
            }
            .buttonStyle(.neutral)

        case .blocked, .blockedBy:
            Button {} label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(systemName: "hand.raised.fill")
                    Text("Blocked")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.neutral)
            .disabled(true)

        case .maxReached:
            Button {} label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(systemName: "person.crop.circle.badge.exclamationmark")
                    Text("List Full")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.neutral)
            .disabled(true)
        }
    }

    // MARK: - PvP Section (moved to PvPStatsWidget)

    // MARK: - Base Stats

    private func baseStatsSection(_ profile: OpponentProfile) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForEach(StatGroup.allCases, id: \.self) { group in
                VStack(spacing: LayoutConstants.spaceSM) {
                    StatGroupHeader(group.rawValue)
                    ForEach(group.stats, id: \.self) { stat in
                        OpponentStatCell(
                            stat: stat,
                            value: profile.statValue(for: stat),
                            playerValue: playerStatValue(for: stat)
                        )
                    }
                }
            }
        }
    }

    private func playerStatValue(for stat: StatType) -> Int {
        guard let c = appState.currentCharacter else { return 0 }
        switch stat {
        case .strength:     return c.strength ?? 0
        case .agility:      return c.agility ?? 0
        case .vitality:     return c.vitality ?? 0
        case .endurance:    return c.endurance ?? 0
        case .intelligence: return c.intelligence ?? 0
        case .wisdom:       return c.wisdom ?? 0
        case .luck:         return c.luck ?? 0
        case .charisma:     return c.charisma ?? 0
        }
    }

    @ViewBuilder
    // MARK: - Stat Cells & Headers (uses shared OpponentStatCell, StatGroupHeader components)

    // MARK: - Derived Stats

    private func derivedStatsSection(_ profile: OpponentProfile) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            sectionHeader("DERIVED STATS")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: LayoutConstants.spaceSM) {
                derivedRow("Attack", value: "\(profile.attackPower) \(profile.damageTypeName)", color: DarkFantasyTheme.statBarFill)
                derivedRow("Armor", value: "\(profile.armor ?? 0)", color: DarkFantasyTheme.statBarFill)
                derivedRow("Magic Resist", value: "\(profile.magicResist ?? 0)", color: DarkFantasyTheme.statBarFill)
                derivedRow("Crit", value: String(format: "%.1f%%", profile.critChance), color: DarkFantasyTheme.statBarFill)
                derivedRow("Dodge", value: String(format: "%.1f%%", profile.dodgeChance), color: DarkFantasyTheme.statBarFill)
            }
        }
    }

    @ViewBuilder
    private func derivedRow(_ label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            Text(value)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.vertical, LayoutConstants.spaceXS)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary.opacity(0.5),
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.2,
                cornerRadius: LayoutConstants.radiusSM
            )
        )
        .innerBorder(cornerRadius: LayoutConstants.radiusSM - 1, inset: 1, color: DarkFantasyTheme.borderMedium.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .tracking(2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func navigateToMessage() {
        appState.mainPath.append(AppRoute.guildHallMessage(
            characterId: characterId,
            characterName: characterName,
            avatar: profile?.avatar,
            characterClass: profile?.characterClass.rawValue
        ))
    }

    private func sendFriendRequest() {
        guard let charId = appState.currentCharacter?.id else { return }

        // Optimistic: show sent state instantly
        let previousState = friendshipState
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            friendshipState = .requestSent
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                showFriendChip = true
            }
        }
        SFXManager.shared.play(.uiConfirm)
        HapticManager.success()
        appState.showToast("Request Sent", subtitle: "\(characterName) will be notified", type: .info)

        // Fire API in background
        let targetId = characterId
        Task {
            let errorMsg = await SocialService.shared.sendFriendRequest(
                characterId: charId,
                targetId: targetId
            )
            if let errorMsg {
                // Revert on failure
                HapticManager.error()
                withAnimation { self.friendshipState = previousState }
                self.showFriendChip = false
                let reason: String
                switch errorMsg {
                case "Already friends or request pending":
                    reason = "Request already sent"
                    self.friendshipState = .requestSent
                    self.showFriendChip = true
                case "Friend list full":
                    reason = "Ally list full (max 50)"
                    self.friendshipState = .maxReached
                case "Cannot send request":
                    reason = "This player is unavailable"
                case "Too many requests today":
                    reason = "Request limit reached today (20/day)"
                case "Cooldown active":
                    reason = "Wait 24h before resending"
                default:
                    reason = errorMsg
                }
                self.appState.showToast("Failed to send request", subtitle: reason, type: .error)
            }
        }
    }

    private func acceptFriendRequest() {
        guard let charId = appState.currentCharacter?.id else { return }

        // Optimistic: show friends state instantly
        withAnimation { friendshipState = .friends }
        showFriendChip = true
        HapticManager.success()

        // Fire API in background
        let targetId = characterId
        Task {
            let success = await SocialService.shared.acceptFriendRequest(
                characterId: charId,
                requesterId: targetId
            )
            if !success {
                withAnimation { self.friendshipState = .requestReceived }
                self.showFriendChip = false
                self.appState.showToast("Failed to accept request", type: .error)
            }
        }
    }

    private func removeFriend() {
        guard let charId = appState.currentCharacter?.id else { return }

        // Optimistic: remove instantly
        withAnimation { friendshipState = .none }
        showFriendChip = false
        HapticManager.light()

        // Fire API in background
        let targetId = characterId
        Task {
            let success = await SocialService.shared.removeFriend(characterId: charId, friendId: targetId)
            if !success {
                withAnimation { self.friendshipState = .friends }
                self.showFriendChip = true
                self.appState.showToast("Failed to remove ally", type: .error)
            }
        }
    }

    private func sendChallenge() {
        guard !challengeSent else { return } // double-tap guard
        guard let charId = appState.currentCharacter?.id else { return }

        // Optimistic: show sent state instantly
        challengeSent = true
        SFXManager.shared.play(.uiConfirm)
        HapticManager.light()
        appState.showToast("Challenge Sent", subtitle: "\(characterName) — 24h to respond", type: .info)

        // Fire API in background
        let targetId = characterId
        Task {
            do {
                _ = try await ChallengeService.shared.sendChallenge(
                    characterId: charId,
                    targetId: targetId,
                    message: nil
                )
            } catch {
                self.challengeSent = false
                self.appState.showToast(
                    "Failed to send challenge",
                    subtitle: "Try again later",
                    type: .error,
                    actionLabel: "Retry",
                    action: { self.sendChallenge() }
                )
            }
        }
    }

    // MARK: - Data Loading

    private func loadProfile() async {
        // Phase 2 (2026-04-13): cache-first with stale-while-revalidate.
        // If we have a cached profile <60s old, show it instantly and
        // refetch silently in the background. Otherwise show the loader.
        if let cached = cache.cachedOpponentProfile(characterId: characterId) {
            profile = cached
            isLoading = false
            errorMessage = nil
        } else {
            isLoading = true
            errorMessage = nil
        }

        do {
            let response: OpponentProfileResponse = try await APIClient.shared.get(
                APIEndpoints.characterProfile(characterId)
            )
            profile = response.profile
            cache.cacheOpponentProfile(characterId: characterId, profile: response.profile)
        } catch {
            // Only surface the error when we have nothing to display.
            // Stale cache is better than a failed-load screen.
            if profile == nil {
                errorMessage = "Failed to load profile"
            }
        }

        isLoading = false

        // Fetch friendship status in parallel
        if let charId = appState.currentCharacter?.id {
            let state = await SocialService.shared.getFriendshipStatus(
                characterId: charId,
                targetId: characterId
            )
            friendshipState = state
            // Show chip immediately if already in relationship state
            if state == .requestSent || state == .friends || state == .requestReceived {
                showFriendChip = true
            }
        }
    }
}
