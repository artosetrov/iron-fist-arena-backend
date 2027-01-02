import SwiftUI

extension GuildHallDetailView {
    // MARK: - Allies Tab

    @ViewBuilder
    func alliesTab(_ vm: GuildHallViewModel) -> some View {
        // Incoming requests section
        if !vm.incomingRequests.isEmpty {
            requestsSection(vm)
                .padding(.horizontal, LayoutConstants.screenPadding)
        }

        // Outgoing requests (collapsed)
        if !vm.outgoingRequests.isEmpty {
            outgoingSection(vm)
                .padding(.horizontal, LayoutConstants.screenPadding)
        }

        // Loading / Error / Empty / Content
        switch vm.loadState {
        case .loading:
            alliesSkeletons
                .padding(.horizontal, LayoutConstants.screenPadding)

        case .error(let msg):
            errorPanel(vm, message: msg)
                .padding(.horizontal, LayoutConstants.screenPadding)

        case .loaded where vm.friends.isEmpty:
            emptyAllies(vm)

        case .loaded, .idle:
            // Allies as hero cards — online first (the view model sorts).
            VStack(spacing: LayoutConstants.spaceSM) {
                GuildSectionLabel(title: tr("Your Allies", "Твои союзники"), trailing: "\(vm.friendCount) / \(vm.maxFriends)")
                LazyVGrid(columns: Self.allyColumns, spacing: LayoutConstants.spaceMD) {
                    ForEach(vm.friends) { friend in
                        allyCard(friend, vm: vm)
                    }
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)

            // Rivals from the Arena, one tap from a banner.
            if !vm.allySuggestions.isEmpty {
                VStack(spacing: LayoutConstants.spaceSM) {
                    GuildSectionLabel(title: tr("Warriors You've Fought", "С кем ты дрался"), trailing: tr("from the arena", "с арены"), trailingColor: DarkFantasyTheme.textTertiaryAA)
                    ForEach(vm.allySuggestions) { warrior in
                        metWarriorRow(
                            warrior,
                            actionLabel: tr("Raise banner", "Поднять знамя"),
                            isSent: vm.allyRequestSentIds.contains(warrior.id),
                            action: { vm.sendAllyRequest(to: warrior) }
                        )
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
            }
        }
    }

    static var allyColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM, alignment: .top), count: 3)
    }

    // MARK: - Ally Card

    /// The card opens the same actions the old row's ••• menu had.
    @ViewBuilder
    func allyCard(_ friend: FriendEntry, vm: GuildHallViewModel) -> some View {
        if vm.processingFriendId == friend.id {
            AllyHeroCard(friend: friend)
                .opacity(0.5)
                .overlay { HexPulseLoader(.compact).tint(DarkFantasyTheme.gold) }
        } else {
            Menu {
                Button {
                    appState.mainPath.append(
                        AppRoute.characterProfile(characterId: friend.id, characterName: friend.characterName)
                    )
                } label: {
                    Label { Text(tr("View Profile", "Смотреть профиль")) } icon: { GameIcon.menuIcon("icon-stranger") }
                }

                Button {
                    _ = vm.sendChallenge(targetId: friend.id, rival: DuelRivalHint(
                        name: friend.characterName, level: friend.level,
                        characterClass: friend.classEnum, avatar: friend.avatar))
                    appState.showToast(
                        tr("Challenge Sent", "Вызов отправлен"),
                        subtitle: tr("\(friend.characterName) has 24h to respond", "У \(friend.characterName) есть 24 ч на ответ"),
                        type: .info
                    )
                } label: {
                    Label { Text(tr("Challenge", "Вызвать")) } icon: { GameIcon.menuIcon("icon-fights") }
                }

                Button {
                    appState.mainPath.append(
                        AppRoute.guildHallMessage(
                            characterId: friend.id,
                            characterName: friend.characterName,
                            avatar: friend.avatar,
                            characterClass: friend.characterClass
                        )
                    )
                } label: {
                    Label { Text(tr("Send Scroll", "Отправить свиток")) } icon: { GameIcon.menuIcon("icon-letter") }
                }

                Divider() // System menu separator — keep native

                Button(role: .destructive) {
                    _ = vm.removeFriend(friend)
                } label: {
                    Label { Text(tr("Remove Ally", "Убрать союзника")) } icon: { GameIcon.menuIcon("mark-cross") }
                }

                Button(role: .destructive) {
                    _ = vm.blockUser(friend.id)
                } label: {
                    Label { Text(tr("Block", "Заблокировать")) } icon: { GameIcon.menuIcon("icon-gauntlet-stop") }
                }
            } label: {
                AllyHeroCard(friend: friend)
            }
            .menuStyle(.button)
            .buttonStyle(GuildPressStyle())
            .menuIndicator(.hidden)
            .accessibilityHint("Opens actions: profile, challenge, scroll, remove")
        }
    }

    // MARK: - Incoming Requests

    func requestsSection(_ vm: GuildHallViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            OrnamentalSectionHeader(title: tr("Friend Requests", "Запросы в союзники"), accentColor: DarkFantasyTheme.gold)

            ForEach(vm.incomingRequests) { request in
                requestRow(request, vm: vm)
            }
        }
    }

    func requestRow(_ request: FriendRequest, vm: GuildHallViewModel) -> some View {
        let isProcessing = vm.processingRequestId == request.friendshipId

        return HStack(spacing: LayoutConstants.spaceSM) {
            // Avatar placeholder
            characterAvatar(name: request.characterName, className: request.characterClass, avatar: request.avatar, seed: request.id)

            // Info
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(request.characterName)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(tr("Lv.\(request.level)", "Ур.\(request.level)"))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)

                    Text("·")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)

                    Text(request.classEnum.displayName)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
            }

            Spacer()

            // Action buttons
            if isProcessing {
                HexPulseLoader(.compact)
                    .tint(DarkFantasyTheme.gold)
            } else {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Button {
                        _ = vm.acceptRequest(request)
                    } label: {
                        GameGlyph("checkmark")
                            .font(DarkFantasyTheme.body.bold())
                            .foregroundStyle(DarkFantasyTheme.textOnGold)
                            .frame(width: 36, height: 36)
                            .background(DarkFantasyTheme.success)
                            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Accept \(request.characterName)")

                    Button {
                        _ = vm.declineRequest(request)
                    } label: {
                        GameGlyph("xmark")
                            .font(DarkFantasyTheme.body.bold())
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(DarkFantasyTheme.bgTertiary)
                            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Decline \(request.characterName)")
                }
            }
        }
        .padding(LayoutConstants.spaceMS)
        .forgedWell()
    }

    // MARK: - Outgoing Requests

    func outgoingSection(_ vm: GuildHallViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            OrnamentalSectionHeader(title: tr("Sent Requests", "Отправленные запросы"), accentColor: DarkFantasyTheme.textTertiary)

            ForEach(vm.outgoingRequests) { request in
                HStack(spacing: LayoutConstants.spaceSM) {
                    characterAvatar(name: request.characterName, className: request.characterClass, avatar: request.avatar, seed: request.id)

                    VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                        Text(request.characterName)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Text(tr("No answer yet", "Ответа пока нет"))
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    }

                    Spacer()

                    // It used to hang here for good, with nothing but an hourglass.
                    Button {
                        vm.takeBackRequest(request)
                    } label: {
                        GameGlyph("xmark")
                            .font(DarkFantasyTheme.body.bold())
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(DarkFantasyTheme.bgTertiary)
                            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                            .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Take back the request to \(request.characterName)")
                }
                .padding(LayoutConstants.spaceMS)
                .forgedWell()
            }
        }
    }

    // MARK: - Empty & Error States

    /// Empty Allies: warriors you've fought, one tap to ask them — or, before
    /// your first Arena fight, the full scene pointing at the Leaderboard.
    @ViewBuilder
    func emptyAllies(_ vm: GuildHallViewModel) -> some View {
        let suggestions = vm.allySuggestions
        if !vm.metWarriorsLoaded {
            alliesSkeletons
                .padding(.horizontal, LayoutConstants.screenPadding)
        } else if suggestions.isEmpty {
            EmptyStateScene(
                art: "empty-allies",
                title: tr("No allies yet", "Союзников пока нет"),
                message: tr("Allies show up here with their online status — write to them or call them to a duel right from this list.", "Здесь появятся союзники и будет видно, кто в игре: пиши им или зови на дуэль прямо из списка."),
                actionLabel: tr("Find Warriors", "Найти бойцов"),
                action: { appState.mainPath.append(AppRoute.leaderboard) }
            )
        } else {
            VStack(spacing: LayoutConstants.spaceMD) {
                EmptyStateHeader(
                    art: "empty-allies",
                    title: tr("No allies yet", "Союзников пока нет"),
                    message: tr("Raise a banner with warriors you've fought — you'll see when they're online.", "Подними знамя с теми, с кем дрался: увидишь, когда они в игре.")
                )

                GuildSectionLabel(title: tr("Warriors You've Fought", "С кем ты дрался"), trailing: tr("from the arena", "с арены"), trailingColor: DarkFantasyTheme.textTertiaryAA)

                ForEach(suggestions) { warrior in
                    metWarriorRow(
                        warrior,
                        actionLabel: tr("Raise banner", "Поднять знамя"),
                        isSent: vm.allyRequestSentIds.contains(warrior.id),
                        action: { vm.sendAllyRequest(to: warrior) }
                    )
                }

                Button {
                    appState.mainPath.append(AppRoute.leaderboard)
                } label: {
                    Text(tr("Find More on the Leaderboard", "Найти ещё на доске имён"))
                }
                .buttonStyle(.secondary)
                .padding(.top, LayoutConstants.spaceSM)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceSM)
        }
    }

    /// A warrior from your recent fights. The row opens their profile; the
    /// button does the one thing this tab is about (add / challenge).
    func metWarriorRow(
        _ warrior: MetWarrior,
        actionLabel: String,
        isSent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Button {
                appState.mainPath.append(
                    AppRoute.characterProfile(characterId: warrior.id, characterName: warrior.name)
                )
            } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    HeroFramedPortrait(
                        level: warrior.level,
                        avatar: warrior.avatar,
                        characterClass: warrior.characterClass,
                        showsLevel: false,
                        seed: warrior.id
                    )
                    .frame(width: 42)

                    VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                        Text(warrior.name)
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        // "Lv.11 · you won 2m a…": the button leaves half the row.
                        Text(tr("Lv.\(warrior.level) · \(warrior.lastFight)", "Ур.\(warrior.level) · \(warrior.lastFight)"))
                            .font(DarkFantasyTheme.caption)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(warrior.name), level \(warrior.level), \(warrior.lastFight)")
            .accessibilityHint("Opens their profile")

            Button(action: action) {
                Text(isSent ? tr("Sent", "Отправлено") : actionLabel)
                    .textCase(.uppercase)
                    .tracking(1.5)
                    .frame(minWidth: 64, minHeight: LayoutConstants.touchMin - LayoutConstants.spaceSM * 2)
            }
            .buttonStyle(.compactOutline(color: isSent ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.goldBright))
            .disabled(isSent)
            .accessibilityLabel(isSent ? "\(actionLabel) sent to \(warrior.name)" : "\(actionLabel) \(warrior.name)")
        }
        .padding(LayoutConstants.spaceMS)
        .forgedWell()
    }

    func errorPanel(_ vm: GuildHallViewModel, message: String = tr("Failed to load allies", "Союзники не загрузились")) -> some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            EmptyStateArt(asset: "empty-allies", size: 96)
                .opacity(0.7)

            Text(message)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .multilineTextAlignment(.center)

            Button {
                Task { await vm.loadFriends() }
            } label: {
                Text(tr("Retry", "Ещё раз"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
            .padding(.horizontal, LayoutConstants.spaceLG)
        }
        .padding(.vertical, LayoutConstants.spaceLG)
        .forgedWell(tint: DarkFantasyTheme.danger)
    }

    // MARK: - Skeletons

    /// Three card-shaped placeholders, the size of the hero cards to come.
    var alliesSkeletons: some View {
        LazyVGrid(columns: Self.allyColumns, spacing: LayoutConstants.spaceMD) {
            ForEach(0..<3, id: \.self) { _ in
                VStack(spacing: LayoutConstants.spaceXS) {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .fill(DarkFantasyTheme.bgSecondary)
                        .aspectRatio(HeroFramedPortrait.aspect, contentMode: .fit)
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(DarkFantasyTheme.bgTertiary)
                        .frame(width: 72, height: 14)
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(DarkFantasyTheme.bgTertiary)
                        .frame(width: 48, height: 12)
                }
                .shimmer()
            }
        }
    }

}
