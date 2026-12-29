import SwiftUI

/// Another player's profile (redone 2026-12-24, Art: "templated and awkward …
/// use the ready elements from my own profile"). The hero screen's pieces: HERO
/// with the hero himself, big, in his hall behind the slots (2026-12-27, as on your
/// own screen), his HP on his chest, his rank under the slots; the armory behind the other tab;
/// STATUS with the arena's pre-fight comparison, then every stat on the same
/// two bars. What you can do to him stays under the thumb: ally, message, challenge.
/// Pushed via AppRoute.characterProfile onto the NavigationStack.
struct CharacterProfileView: View {
    let characterId: String
    let characterName: String
    /// The conversation with him lies right under this screen: Message goes back
    /// to it instead of pushing a second one.
    var openedFromThread = false

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var profile: OpponentProfile?
    @State private var loadFailed = false
    @State private var friendshipState: FriendshipButtonState = .none
    @State private var challengeSent = false
    @State private var selectedTab = 0
    @State private var stageScroll = HeroStageScroll()
    @State private var inspectedItem: Item?
    @State private var isConfirmingRemoval = false

    /// Report sheet. UGC reporting is required by App Store guideline 1.2, and
    /// this profile is the only place a player can be reported as a person
    /// rather than through one of their messages (GuildHallScrollsTab).
    @State private var showReportDialog = false

    var body: some View {
        ZStack {
            if selectedTab == 0, let profile {
                HeroStage(character: profile, scroll: stageScroll)
                    .greyWhenAway(profile.id == appState.currentCharacter?.id ? nil : profile.eye)
            } else {
                // The same armory as behind your own hero: dark, so everything on it reads.
                ScreenBackdrop(image: "bg-armory")
            }

            VStack(spacing: 0) {
                header
                if let profile {
                    profilePage(profile)
                } else if loadFailed {
                    Spacer()
                    EmptyStateScene(
                        art: "empty-scrolls",
                        title: "No word of this hero",
                        message: "The raven came back empty. Check your connection and try again.",
                        actionLabel: "Try Again",
                        action: { Task { await loadProfile() } }
                    )
                    Spacer()
                } else {
                    Spacer()
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                    Spacer()
                }
            }
            .transaction { $0.animation = nil }

            if let item = inspectedItem {
                ItemDetailSheet(
                    item: item,
                    comparedItem: nil,
                    playerGems: 0,
                    upgradeChances: [],
                    onEquip: {}, onUnequip: {}, onSell: {}, onUse: {},
                    onUpgrade: { _ in }, onRepair: {},
                    onClose: { inspectedItem = nil },
                    viewMode: true
                )
                .zIndex(ZLayer.modal)
            }
        }
        // Dialogs hang on the whole screen. On a button inside the scroll the
        // next blocks were drawn over them (Art, 2026-12-24).
        .reportPlayerDialog(
            isPresented: $showReportDialog,
            targetId: characterId,
            targetName: characterName,
            context: .profile
        )
        .forgedDialog(
            "Part ways?",
            isPresented: $isConfirmingRemoval,
            medal: .flag,
            message: "\(characterName) will no longer be your ally.",
            actions: [
                ForgedDialogAction(title: "Remove Ally", role: .destructive) { removeFriend() },
                .cancel("Keep"),
            ]
        )
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await loadProfile() }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            HubLogoButton()
            Spacer()
            if profile?.isBot != true, let tag = friendshipTag {
                ForgedTag(text: tag.text, icon: tag.icon, ink: tag.ink)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .frame(minHeight: LayoutConstants.touchMin)
    }

    private var friendshipTag: (text: String, icon: String?, ink: Color)? {
        switch friendshipState {
        case .none: nil
        case .requestSent: ("Request sent", "icon-stamina-timer", DarkFantasyTheme.ladderYouFill)
        case .requestReceived: ("Wants to be allies", "icon-guild", DarkFantasyTheme.ladderYouFill)
        case .friends: ("Ally", "icon-guild", DarkFantasyTheme.success)
        case .blocked, .blockedBy: ("Blocked", "icon-padlock", DarkFantasyTheme.danger)
        case .maxReached: ("Ally list full", "icon-guild", DarkFantasyTheme.ladderSub)
        }
    }

    // MARK: - Page

    private func profilePage(_ profile: OpponentProfile) -> some View {
        VStack(spacing: 0) {
            TabSwitcher(tabs: ["HERO", "STATUS"], selectedIndex: $selectedTab)
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)

            ScrollView {
                VStack(spacing: LayoutConstants.sectionGap) {
                    if selectedTab == 0 {
                        heroTab(profile)
                    } else {
                        statusTab(profile)
                            .padding(.horizontal, LayoutConstants.screenPadding)
                    }
                }
                .padding(.vertical, LayoutConstants.spaceSM)
            }
            .id(selectedTab)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // A bot answers nobody: no letters, no allies, no challenges. He is fought in the arena.
            if profile.id != appState.currentCharacter?.id, profile.isBot != true { dock }
        }
    }

    @ViewBuilder
    private func heroTab(_ profile: OpponentProfile) -> some View {
        IntegratedCharacterCard(
            display: profile,
            equippedItems: profile.equipment ?? [],
            onTapSlot: { item in
                HapticManager.light()
                inspectedItem = item
            },
            portraitInfo: {
                // Nothing more on his chest: with the rank here too the name climbed
                // onto his chin.
                HPBarView(currentHp: profile.currentHp, maxHp: profile.maxHp, size: .large)
            }
        )
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { stageScroll.slotsTop = $0 }

        CharacterPortraitRankInfo(rank: profile.pvpRank, rating: profile.pvpRating)

        if let eye = profile.eye, profile.id != appState.currentCharacter?.id {
            RivalEyeNote(eye: eye, size: 44)
                .padding(.horizontal, LayoutConstants.screenPadding)
        }

        // What he wears, by name: what a player buys has to be seen.
        let hall = ForgedTag(text: "Hall: \(Self.title(profile.heroHallKey))", ink: DarkFantasyTheme.ladderName, height: 28)
        let frame = ForgedTag(text: "Frame: \(Self.title(PortraitFrameArt.worn(profile.portraitFrameKey).key))", ink: DarkFantasyTheme.ladderName, height: 28)
        VStack(spacing: LayoutConstants.spaceXS) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: LayoutConstants.spaceSM) { hall; frame }
                VStack(spacing: LayoutConstants.spaceXS) { hall; frame }
            }
            if let nest = profile.diceNestName {
                ForgedTag(text: "Dice nest: \(nest)", ink: DarkFantasyTheme.ladderName, height: 28)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)

        // Nobody to report behind a bot.
        if profile.id != appState.currentCharacter?.id, profile.isBot != true {
            // Low-emphasis, required for UGC (App Store 1.2)
            Button {
                showReportDialog = true
            } label: {
                Text("Report player")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// One panel, the arena's own: you against him, then his standing on a strip.
    @ViewBuilder
    private func statusTab(_ profile: OpponentProfile) -> some View {
        if let me = appState.currentCharacter, me.id != profile.id {
            ArenaVersusPanel(
                character: me,
                opponent: profile,
                winChance: ArenaOdds.winChance(char: me, opponent: profile),
                details: profile.versusDetails(me: me)
            )
            PvPStatsWidget(.compact, data: profile)
        } else {
            PvPStatsWidget(.full, data: profile)
        }
    }

    /// "war-chamber" → "War Chamber". The catalogs with the names are the
    /// owner's own requests; the keys say the same words.
    private static func title(_ key: String) -> String {
        key.replacingOccurrences(of: "-", with: " ").capitalized
    }

    // MARK: - Dock

    private var dock: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            allyButton

            Button(action: navigateToMessage) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    dockIcon("hud-inbox")
                    Text("Message")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)

            Button(action: sendChallenge) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    dockIcon("icon-fights")
                    Text(challengeSent ? "Sent" : "Challenge")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.fight)
            .disabled(challengeSent)
            .accessibilityLabel(challengeSent ? "Challenge sent" : "Challenge \(characterName)")
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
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

    /// One square plate for the ally business; the header's tag says where you stand.
    private var allyButton: some View {
        let ally: (icon: String, plus: Bool, label: String, action: (() -> Void)?) = switch friendshipState {
        case .none: ("icon-guild", true, "Add ally", { sendFriendRequest() })
        case .requestReceived: ("icon-guild", true, "Accept ally request", { acceptFriendRequest() })
        case .friends: ("icon-guild", false, "Remove ally", { isConfirmingRemoval = true })
        case .requestSent: ("icon-stamina-timer", false, "Ally request sent", nil)
        case .blocked, .blockedBy: ("icon-padlock", false, "Blocked", nil)
        case .maxReached: ("icon-guild", false, "Ally list full", nil)
        }
        return Button {
            ally.action?()
        } label: {
            Image(decorative: ally.icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 30, height: 30)
                .overlay(alignment: .bottomTrailing) {
                    if ally.plus {
                        Image(decorative: "slot-plus")
                            .resizable()
                            .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                            .offset(x: 6, y: 5)
                    }
                }
        }
        .buttonStyle(.forgedIcon(friendshipState == .requestReceived ? .gold : .iron, size: LayoutConstants.buttonHeightMD))
        .disabled(ally.action == nil)
        .opacity(ally.action == nil ? 0.6 : 1)
        .accessibilityLabel(ally.label)
    }

    private func dockIcon(_ asset: String) -> some View {
        Image(decorative: asset)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
    }

    // MARK: - Actions

    private func navigateToMessage() {
        if openedFromThread, !appState.mainPath.isEmpty {
            appState.mainPath.removeLast()
            return
        }
        appState.mainPath.append(AppRoute.guildHallMessage(
            characterId: characterId,
            characterName: characterName,
            avatar: profile?.avatar,
            characterClass: profile?.characterClass.rawValue,
            fromProfile: true
        ))
    }

    private func sendFriendRequest() {
        guard let charId = appState.currentCharacter?.id else { return }

        // Optimistic: show sent state instantly
        let previousState = friendshipState
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            friendshipState = .requestSent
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
                let reason: String
                switch errorMsg {
                case "Already friends or request pending":
                    reason = "Request already sent"
                    self.friendshipState = .requestSent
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
                self.appState.showToast("Failed to accept request", type: .error)
            }
        }
    }

    private func removeFriend() {
        guard let charId = appState.currentCharacter?.id else { return }

        // Optimistic: remove instantly
        withAnimation { friendshipState = .none }
        HapticManager.light()

        // Fire API in background
        let targetId = characterId
        Task {
            let success = await SocialService.shared.removeFriend(characterId: charId, friendId: targetId)
            if !success {
                withAnimation { self.friendshipState = .friends }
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
                let sent = try await ChallengeService.shared.sendChallenge(
                    characterId: charId,
                    targetId: targetId,
                    message: nil
                )
                // In the game right now: the call rings on their screen. Wait for
                // the answer at the curtain; taken up, the duel is fought live.
                if sent.defenderOnline == true {
                    LiveDuelCenter.waitForAnswer(
                        appState: appState,
                        isDiceOn: cache.interactiveCombatEnabled,
                        challengeId: sent.id,
                        rivalId: targetId,
                        rival: DuelRivalHint(name: profile?.characterName ?? characterName,
                                             level: profile?.level ?? 1,
                                             characterClass: profile?.characterClass ?? .warrior,
                                             avatar: profile?.avatar)
                    )
                }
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
        }
        loadFailed = false

        do {
            let response: OpponentProfileResponse = try await APIClient.shared.get(
                APIEndpoints.characterProfile(characterId),
                params: appState.currentCharacter.map { ["versus": $0.id] } ?? [:]
            )
            profile = response.profile
            cache.cacheOpponentProfile(characterId: characterId, profile: response.profile)
        } catch {
            // Only surface the error when we have nothing to display.
            // Stale cache is better than a failed-load screen.
            if profile == nil {
                loadFailed = true
            }
        }

        // Fetch friendship status in parallel
        if let charId = appState.currentCharacter?.id {
            let state = await SocialService.shared.getFriendshipStatus(
                characterId: charId,
                targetId: characterId
            )
            friendshipState = state
        }
    }
}
