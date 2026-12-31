import SwiftUI

extension GuildHallDetailView {
    // MARK: - Scrolls Tab (Messages)

    @ViewBuilder
    func scrollsTab(_ vm: GuildHallViewModel) -> some View {
        if vm.activeThreadCharacterId != nil {
            threadView(vm)
        } else {
            conversationsList(vm)
        }
    }

    @ViewBuilder
    func conversationsList(_ vm: GuildHallViewModel) -> some View {
        // Cache-first: show cached conversations immediately, skeleton only when empty
        if vm.conversations.isEmpty && (vm.scrollsLoadState == .idle || vm.scrollsLoadState == .loading) {
            VStack(spacing: LayoutConstants.sectionGap) {
                ForEach(0..<6, id: \.self) { _ in
                    SkeletonConversationCard()
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        } else if vm.conversations.isEmpty, case .error = vm.scrollsLoadState {
            VStack(spacing: LayoutConstants.spaceMD) {
                ErrorStateView(
                    message: "Failed to load scrolls",
                    retryAction: { Task { await vm.loadConversations() } }
                )
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        } else if vm.conversations.isEmpty && vm.scrollsLoadState == .loaded {
            // Messaging needs no friendship — backend only refuses blocked
            // pairs (api/social/messages). The profile button is "Message".
            EmptyStateScene(
                art: "empty-scrolls",
                title: "No scrolls yet",
                message: "Scrolls are private letters between warriors. Open anyone's profile and tap Message — they don't have to be your ally.",
                actionLabel: "Find a Warrior",
                action: { appState.mainPath.append(AppRoute.leaderboard) }
            )
        } else {
            VStack(spacing: LayoutConstants.spaceMS) {
                GuildSectionLabel(
                    title: "Letters",
                    trailing: vm.scrollsBadgeCount > 0 ? "\(vm.scrollsBadgeCount) unopened" : nil
                )
                ForEach(Array(vm.conversations.enumerated()), id: \.element.id) { index, convo in
                    conversationRow(convo, vm: vm, tilt: Self.letterTilts[index % Self.letterTilts.count])
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)

            writeScrollFooter(vm)
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, LayoutConstants.spaceSM)
        }
    }

    /// Letters lie a little askew, as if dropped on the table.
    static var letterTilts: [Double] { [-0.6, 0.5, -0.3, 0.4] }

    func conversationRow(_ convo: Conversation, vm: GuildHallViewModel, tilt: Double = 0) -> some View {
        Button {
            Task {
                await vm.openThread(
                    characterId: convo.otherCharacter.id,
                    characterName: convo.otherCharacter.characterName,
                    avatar: convo.otherCharacter.avatar,
                    characterClass: convo.otherCharacter.characterClass
                )
            }
        } label: {
            GuildLetterRow(
                name: convo.otherCharacter.characterName,
                characterClass: convo.otherCharacter.classEnum,
                line: convo.lastMessage.content,
                when: formatMessageTime(convo.lastMessage.createdAt),
                unread: convo.unreadCount,
                tilt: tilt
            )
        }
        .buttonStyle(GuildPressStyle())
    }

    /// Anyone can be written to (backend only refuses blocked pairs): allies
    /// straight from a list, anyone else from the Leaderboard.
    @ViewBuilder
    func writeScrollFooter(_ vm: GuildHallViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            EmptyStateArt(asset: "empty-scrolls", size: 96)
                .opacity(0.85)

            Text("A scroll reaches any warrior — an ally or a rival.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                .multilineTextAlignment(.center)

            if vm.friends.isEmpty {
                Button {
                    appState.mainPath.append(AppRoute.leaderboard)
                } label: {
                    Text("Write a Scroll")
                }
                .buttonStyle(.secondary)
            } else {
                Menu {
                    Section("Your allies") {
                        ForEach(vm.friends) { friend in
                            Button(friend.characterName) {
                                Task {
                                    await vm.openThread(
                                        characterId: friend.id,
                                        characterName: friend.characterName,
                                        avatar: friend.avatar,
                                        characterClass: friend.characterClass
                                    )
                                }
                            }
                        }
                    }
                    Button("Find a warrior on the Leaderboard") {
                        appState.mainPath.append(AppRoute.leaderboard)
                    }
                } label: {
                    Text("Write a Scroll")
                }
                .menuStyle(.button)
                .buttonStyle(.secondary)
                .menuIndicator(.hidden)
            }
        }
    }

    // MARK: - Thread (the raven post, 2026-12-19)
    //
    // Canvas "кит v2 и экраны", boards С1 / С2 (Art: the messenger looked
    // templated). Over the raven post (`ScreenBackdrop` in GuildHallDetailView):
    // the rival's name and arch in the header, the relationship on forged tags
    // beside a DUEL plate, their letters on iron, yours on parchment sealed
    // with red wax once delivered, a duel they sent you as a card in the
    // thread, quick replies and the field on smoke plates, send on gold.
    // The fights the two had lie between the letters, each on its day
    // (2026-12-31, `GuildHallThreadFights.swift`).

    @ViewBuilder
    func threadView(_ vm: GuildHallViewModel) -> some View {
        VStack(spacing: 0) {
            threadHeader(vm)
            threadStatusRow(vm)

            if case .error = vm.threadLoadState {
                Spacer()
                VStack(spacing: LayoutConstants.spaceMS) {
                    Text("The raven came back empty")
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                    Text("Failed to load messages")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                    Button("Retry") {
                        if let targetId = vm.activeThreadCharacterId,
                           let name = vm.activeThreadCharacterName {
                            Task { await vm.openThread(characterId: targetId, characterName: name, avatar: vm.activeThreadCharacterAvatar, characterClass: vm.activeThreadCharacterClass) }
                        }
                    }
                    .buttonStyle(.secondary)
                    .fixedSize()
                }
                Spacer()
            } else if vm.activeThread.isEmpty && vm.threadFights.isEmpty && !vm.isLoadingThreadMessages {
                Spacer()
                threadEmptyState
                if let duel = incomingDuel(vm) {
                    duelCard(duel, vm: vm)
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.sectionGap)
                }
                Spacer()
            } else if vm.activeThread.isEmpty && vm.threadFights.isEmpty && vm.isLoadingThreadMessages {
                Spacer()
                VStack(spacing: LayoutConstants.spaceSM) {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                    Text("Loading messages...")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                }
                Spacer()
            } else {
                // Letters (the backend sends them oldest first) and the fights the
                // two had, in one line of time, a tag before each new day.
                let entries = threadEntries(vm)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: LayoutConstants.spaceMS) {
                            ForEach(entries) { entry in
                                Group {
                                    switch entry {
                                    case .day(let name):
                                        dateDivider(name)
                                    case .letter(let msg):
                                        messageBubble(msg, vm: vm)
                                    case .fight(let fight):
                                        fightNote(fight)
                                    }
                                }
                                .id(entry.id)
                                .transition(.asymmetric(
                                    insertion: .move(edge: .bottom).combined(with: .opacity),
                                    removal: .opacity
                                ))
                            }

                            if let duel = incomingDuel(vm) {
                                duelCard(duel, vm: vm)
                                    .id("duel-\(duel.id)")
                                    .padding(.top, LayoutConstants.spaceSM)
                            }
                        }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.spaceSM)
                        .padding(.bottom, LayoutConstants.spaceSM)
                    }
                    .defaultScrollAnchor(.bottom)
                    .onChange(of: vm.activeThread.count + vm.threadFights.count) { _, _ in
                        // Auto-scroll to the newest letter or fight
                        if let lastId = threadEntries(vm).last?.id {
                            withAnimation(MotionConstants.snappy) {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }
            }

            threadComposer(vm)
        }
        // On the whole screen, not on the letters: an overlay covers only the
        // view it hangs on, and the header and the field lay over the dialog.
        .reportPlayerDialog(
            isPresented: Binding(
                get: { reportedMessage != nil },
                set: { if !$0 { reportedMessage = nil } }
            ),
            targetId: reportedMessage?.senderId ?? "",
            targetName: vm.activeThreadCharacterName ?? "player",
            context: .message,
            contextId: reportedMessage?.id
        )
        .onAppear {
            guard !isStill else { return }
            // Auto-focus compose field with short delay for keyboard animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                isComposeFieldFocused = true
            }
            // Start polling for new incoming messages every 5 seconds
            vm.startThreadPolling()
            // A duel this warrior sent shows in the thread; opened from a
            // deep link the duels have not been read yet.
            if vm.duelsLoadState != .loaded {
                Task { await vm.loadChallenges() }
            }
        }
        .onDisappear {
            vm.stopThreadPolling()
        }
    }

    // MARK: - Header

    func threadHeader(_ vm: GuildHallViewModel) -> some View {
        let cls = CharacterClass(rawValue: vm.activeThreadCharacterClass ?? "")
        let name = vm.activeThreadCharacterName ?? "Unknown"

        return HStack(spacing: LayoutConstants.spaceMS) {
            // Back — unified HubLogoButton with custom action
            HubLogoButton {
                if openMessageTo != nil {
                    if !appState.mainPath.isEmpty {
                        appState.mainPath.removeLast()
                    }
                } else {
                    vm.closeThread()
                }
            }

            VStack(spacing: 2) {
                Text(name)
                    .font(DarkFantasyTheme.scrollThreadName)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let cls {
                    Text(cls.displayName)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                }
            }
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
            .frame(maxWidth: .infinity)

            // The rival in his arch — opens the profile.
            Button {
                guard let charId = vm.activeThreadCharacterId else { return }
                HapticManager.light()
                if openedFromProfile, charId == openMessageTo, !appState.mainPath.isEmpty {
                    appState.mainPath.removeLast()
                } else {
                    appState.mainPath.append(AppRoute.characterProfile(
                        characterId: charId,
                        characterName: name,
                        fromThread: true
                    ))
                }
            } label: {
                ArchPortrait(
                    avatar: vm.activeThreadCharacterAvatar,
                    characterClass: cls ?? .warrior,
                    size: CGSize(width: 46, height: 54),
                    seed: vm.activeThreadCharacterId
                )
                .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(name)'s profile")
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceXS)
        .padding(.bottom, LayoutConstants.spaceSM)
    }

    /// Where the two of you stand, on forged tags, and a DUEL plate.
    func threadStatusRow(_ vm: GuildHallViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceSM) {
                if let stats = vm.relationshipStats {
                    let tag = friendshipTag(stats.friendshipStatus)
                    ForgedTag(text: tag.text, icon: tag.icon, ink: tag.ink)
                    ForgedTag(text: "\(stats.pvp.wins) – \(stats.pvp.losses)", icon: "icon-fights", ink: DarkFantasyTheme.ladderPlace)
                        .accessibilityLabel("\(stats.pvp.wins) wins, \(stats.pvp.losses) losses against them")
                }

                Spacer(minLength: 0)

                if vm.relationshipStats?.friendshipStatus != "blocked" {
                    let sent = vm.threadPartnerChallengeSent
                    Button {
                        vm.challengeThreadPartner()
                    } label: {
                        HStack(spacing: 6) {
                            Image(decorative: "icon-fights")
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 20, height: 20)
                            Text(sent ? "SENT" : "DUEL")
                        }
                    }
                    .buttonStyle(.compactFight)
                    .disabled(sent)
                    .accessibilityLabel(sent ? "Duel sent" : "Challenge \(vm.activeThreadCharacterName ?? "them") to a duel")
                }
            }
            ForgedDivider()
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceXS)
    }

    func friendshipTag(_ status: String) -> (text: String, icon: String?, ink: Color) {
        switch status {
        case "accepted":
            return ("ALLIES", "icon-guild", DarkFantasyTheme.success)
        case "pending_sent":
            return ("REQUEST SENT", "icon-hourglass", DarkFantasyTheme.ladderYouFill)
        case "pending_received":
            return ("WANTS TO BE ALLIES", "icon-guild", DarkFantasyTheme.ladderYouFill)
        case "blocked":
            return ("BLOCKED", "icon-padlock", DarkFantasyTheme.danger)
        default:
            return ("STRANGER", nil, DarkFantasyTheme.ladderSub)
        }
    }

    // MARK: - Empty

    var threadEmptyState: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            EmptyStateArt(asset: "empty-scrolls", size: 180)

            Text("Start the conversation")
                .font(DarkFantasyTheme.scrollThreadName)
                .foregroundStyle(DarkFantasyTheme.ladderName)

            Text("Send a quick message or write your own scroll.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.ladderSub)
                .multilineTextAlignment(.center)
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
        .padding(.horizontal, LayoutConstants.space2XL)
    }

    // MARK: - Letters

    func messageBubble(_ msg: DirectMessageItem, vm: GuildHallViewModel) -> some View {
        let isMine = msg.senderId == appState.currentCharacter?.id
        let quick = msg.isQuick ? QuickMessage(rawValue: msg.quickId ?? "") : nil
        let sending = msg.id.hasPrefix("temp-")

        return HStack(alignment: .bottom, spacing: 0) {
            if isMine { Spacer(minLength: 56) }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    if let quick {
                        GameGlyph(quick.icon)
                            .font(DarkFantasyTheme.cardTitle)
                            .foregroundStyle(isMine ? DarkFantasyTheme.scrollParchmentInk : DarkFantasyTheme.gold)
                    }
                    Text(msg.content)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(isMine ? DarkFantasyTheme.scrollParchmentInk : DarkFantasyTheme.ladderName)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, isMine ? 16 : 14)
                .padding(.vertical, 12)
                .background {
                    if isMine {
                        // Your words on parchment.
                        Image(decorative: "scroll-parchment")
                            .resizable(capInsets: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14), resizingMode: .stretch)
                            .interpolation(.high)
                            .dualShadow(glowColor: .clear, depth: .panel)
                    } else {
                        // Theirs on iron.
                        ForgedPanel(small: true)
                            .dualShadow(glowColor: .clear, depth: .panel)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    // Sealed in red wax once the raven has it.
                    if isMine && !sending {
                        Image(decorative: "fk-stud")
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 22, height: 22)
                            .offset(x: 10, y: 10)
                    }
                }
                .contextMenu {
                    if !isMine {
                        Button(role: .destructive) {
                            reportedMessage = msg
                        } label: {
                            Label { Text("Report message") } icon: { GameIcon.menuIcon("mark-flag") }
                        }
                    }
                }

                Text(timeLine(msg, isMine: isMine, sending: sending))
                    .font(DarkFantasyTheme.scrollTime)
                    .foregroundStyle(DarkFantasyTheme.scrollTimeInk)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
                    .padding(isMine ? .trailing : .leading, isMine ? 14 : 6)
                    .padding(.top, isMine ? 6 : 0)
            }

            if !isMine { Spacer(minLength: 56) }
        }
        .accessibilityElement(children: .combine)
    }

    /// "12:40", "12:40 · Read", or "Sending…" while the raven waits.
    func timeLine(_ msg: DirectMessageItem, isMine: Bool, sending: Bool) -> String {
        if sending { return "Sending…" }
        let when = formatMessageTime(msg.createdAt)
        return isMine && msg.isRead ? "\(when) · Read" : when
    }

    // MARK: - Date

    func dateDivider(_ text: String) -> some View {
        HStack(spacing: 0) {
            ForgedDivider(showsBoss: false)
            ForgedTag(text: text.uppercased(), ink: DarkFantasyTheme.ladderSub)
                .padding(.horizontal, -2)
            ForgedDivider(showsBoss: false)
        }
        .opacity(0.8)
        .padding(.horizontal, 28)
        .padding(.vertical, LayoutConstants.spaceXS)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    // MARK: - A duel they sent you

    func incomingDuel(_ vm: GuildHallViewModel) -> IncomingChallenge? {
        guard let id = vm.activeThreadCharacterId else { return nil }
        return vm.incomingChallenges.first { $0.challenger.id == id && !$0.isExpired }
    }

    func duelCard(_ duel: IncomingChallenge, vm: GuildHallViewModel) -> some View {
        let busy = vm.processingChallengeId == duel.id

        return VStack(spacing: LayoutConstants.spaceMS) {
            HStack(spacing: 10) {
                Image(decorative: "icon-fights")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                Text("\(duel.challenger.characterName) calls you to a duel")
                    .font(DarkFantasyTheme.scrollDuelTitle)
                    .foregroundStyle(DarkFantasyTheme.scrollDuelInk)
                    .multilineTextAlignment(.leading)
            }

            if duel.goldWager > 0 {
                HStack(spacing: 6) {
                    Text("Wager")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                    CurrencyDisplay(gold: duel.goldWager, size: .compact, currencyType: .gold, animated: false)
                }
            }

            HStack(spacing: 10) {
                Button {
                    Task {
                        if let error = await vm.acceptChallenge(duel) {
                            appState.showToast(
                                "Duel failed",
                                subtitle: error,
                                type: .error,
                                actionLabel: "Retry"
                            ) {
                                Task { [weak vm] in
                                    if let error = await vm?.acceptChallenge(duel) {
                                        appState.showToast("Duel failed", subtitle: error, type: .error)
                                    }
                                }
                            }
                        }
                    }
                } label: {
                    Text("Accept")
                }
                .buttonStyle(.compactPrimary)
                .buttonLoading(busy)
                .disabled(busy)

                Button {
                    _ = vm.declineChallenge(duel)
                } label: {
                    Text("Decline")
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.ladderPlace))
                .disabled(busy)
            }
        }
        .padding(.vertical, 18)
        .padding(.horizontal, LayoutConstants.screenPadding + 4)
        .frame(maxWidth: .infinity)
        .forgedPanel(glow: DarkFantasyTheme.scrollDuelGlow.opacity(0.35))
        .padding(.horizontal, LayoutConstants.spaceMS)
    }

    // MARK: - Composer

    func threadComposer(_ vm: GuildHallViewModel) -> some View {
        let isEmpty = vm.composedMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(spacing: LayoutConstants.spaceSM) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(QuickMessage.allCases, id: \.rawValue) { quick in
                        Button(quick.displayText) {
                            Task { await vm.sendQuickMessage(quick.rawValue) }
                        }
                        .buttonStyle(.compactOutline(color: DarkFantasyTheme.scrollQuickInk))
                        .disabled(vm.isSendingMessage)
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
            }

            HStack(spacing: 10) {
                TextField("", text: Binding(
                    get: { vm.composedMessage },
                    set: { vm.composedMessage = $0 }
                ), prompt: Text("Write a scroll…")
                    .foregroundStyle(DarkFantasyTheme.ladderSub))
                .focused($isComposeFieldFocused)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.ladderName)
                .padding(.horizontal, 20)
                .frame(height: 54)
                .background(ForgedPlate(family: .smoke))

                Button {
                    Task { await vm.sendMessage() }
                } label: {
                    Image(decorative: "ui-arrow-up")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.forgedIcon(.gold, size: 54))
                .disabled(isEmpty)
                .opacity(isEmpty ? 0.55 : 1)
                .accessibilityLabel("Send message")
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .padding(.top, LayoutConstants.spaceLG)
        .padding(.bottom, LayoutConstants.spaceMD)
        .background {
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 0),
                    .init(color: DarkFantasyTheme.bgPrimary.opacity(0.92), location: 0.3),
                    .init(color: DarkFantasyTheme.bgPrimary, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }

    func formatMessageTime(_ isoString: String) -> String {
        guard let date = ISODates.parse(isoString) else { return "" }
        let elapsed = Date().timeIntervalSince(date)
        if elapsed < 60 { return "Just now" }
        if elapsed < 3600 { return "\(Int(elapsed / 60))m ago" }
        if elapsed < 86400 { return "\(Int(elapsed / 3600))h ago" }
        return "\(Int(elapsed / 86400))d ago"
    }

}
