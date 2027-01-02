import SwiftUI

// MARK: - What the server says about this guest

/// `guestBind` of `/api/game/init`; nil for an account that is not a guest's.
/// Rules and numbers: `backend/src/lib/game/guest-bind.ts`.
struct GuestBindOffer: Decodable, Equatable {
    /// The wall stands and this guest has reached it.
    var closed: Bool
    /// The level the game stops at without an account; nil while there is no wall.
    var wallLevel: Int?
    /// The game offers the gift by itself from this level.
    var inviteLevel: Int
    var giftGold: Int
    var giftGems: Int
    /// A guest from before the wall: the gift's last moment.
    var giftEndsAt: String?

    var hasGift: Bool { giftGold > 0 || giftGems > 0 }

    /// "1,500 gold and 50 gems"
    var giftWords: String {
        [giftGold > 0 ? tr("\(giftGold.formatted()) gold", "\(giftGold.formatted()) золота") : nil, giftGems > 0 ? tr("\(giftGems.formatted()) gems", "\(giftGems.formatted()) камней") : nil]
            .compactMap { $0 }
            .joined(separator: " and ")
    }

    /// The gift's last day in the player's own time.
    var giftLastDay: String? {
        guard let giftEndsAt else { return nil }
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let end = format.date(from: giftEndsAt) else { return nil }
        // The moment itself is already too late.
        return end.addingTimeInterval(-60).formatted(.dateTime.month(.wide).day())
    }
}

/// What a bind paid.
struct BindGift: Decodable, Equatable {
    let gold: Int
    let gems: Int
}

// MARK: - The offer and the wall

extension AppState {
    /// A guest the game stops for: only an account opens the road again.
    var isGuestWalled: Bool {
        guard isGuest, let offer = guestBind else { return false }
        if offer.closed { return true }
        guard let wall = offer.wallLevel, let level = currentCharacter?.level else { return false }
        return level >= wall
    }

    /// The gift still on the table for this guest.
    var guestGift: GuestBindOffer? {
        guard isGuest, !isGuestWalled, let offer = guestBind, offer.hasGift else { return nil }
        return offer
    }

    /// The city calls this each time the player stands in it: the wall every time,
    /// the gift from its level on, once and then no oftener than once a day.
    func offerBindingInCity() {
        guard isGuest, currentScreen == .game, mainPath.isEmpty, let hero = currentCharacter else { return }
        if isGuestWalled {
            enqueueModal(.bindHero)
            return
        }
        guard let offer = guestGift, hero.level >= offer.inviteLevel, !GuideManager.shared.isRunning else { return }
        let dayKey = "guest_bind.asked_at.\(hero.id)"
        let levelKey = "guest_bind.asked_level.\(hero.id)"
        let memory = UserDefaults.standard
        if let last = memory.object(forKey: dayKey) as? Date {
            // Something new to say: another level, or the days are running out.
            guard Date().timeIntervalSince(last) > 24 * 60 * 60,
                  hero.level > memory.integer(forKey: levelKey) || offer.giftEndsAt != nil else { return }
        }
        memory.set(Date(), forKey: dayKey)
        memory.set(hero.level, forKey: levelKey)
        enqueueModal(.bindHero)
    }

    /// The server refused a start: whatever screen asked, the wall is in the city.
    func meetGuestWall() {
        guard isGuest else { return }
        guestBind?.closed = true
        guard currentScreen == .game else { return }
        mainPath = NavigationPath()
        enqueueModal(.bindHero)
    }
}

// MARK: - The card

/// Root layer: waits, like the daily tribute, for the gate's arrival to land.
struct BindHeroLayer: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        if appState.activeModal?.kind == .bindHero && appState.gateArrival == nil {
            BindHeroModal()
                .accessibilityAddTraits(.isModal)
                .transition(.opacity)
        }
    }
}

/// "Bind your hero to an account" (Art, 2026-12-27; canvas "Hexbound: новый вход").
/// Before the wall it is a gift: the hand of He Who Remembers holds out a chest,
/// and the cross says not now. Behind the wall there is no gift and no cross, only
/// the Chronicler's book and the way to Settings (support, deleting the account).
struct BindHeroModal: View {
    @Environment(AppState.self) private var appState
    @State private var vm = UpgradeGuestViewModel()
    #if DEBUG
    var pose: UpgradeGuestViewModel.Pose?
    #endif

    private var isWalled: Bool { appState.isGuestWalled }
    private var offer: GuestBindOffer? { appState.guestGift }
    private var heroName: String { appState.currentCharacter?.characterName ?? tr("Your hero", "Твой герой") }

    /// The card without its picture, about: the picture takes what is left above it.
    private static let cardHeight: CGFloat = 450

    var body: some View {
        GeometryReader { screen in
            let rise = min(max((screen.size.height - Self.cardHeight) / 2, 84), 164)
            GameModal(
                dismissOnBackdropTap: false,
                dismissOnSwipeDown: !isWalled && !vm.isLoading,
                maxWidth: 360,
                onDismiss: notNow
            ) {
                face(rise: rise)
            }
        }
        .onAppear {
            vm.saysBoundItself = true
            #if DEBUG
            if let pose { vm.pose(pose) }
            #endif
            vm.onSuccess = { state in
                if state.activeModal?.kind == .bindHero { state.dismissActiveModal() }
            }
        }
    }

    @ViewBuilder
    private func face(rise: CGFloat) -> some View {
        if vm.isBound {
            NoticeCard(
                art: .figure("npc-chronicler-yes"), rise: rise, title: tr("\(heroName) is in the book", "\(heroName) теперь в книге"),
                words: tr("The road is open again. Sign in the same way on any device, and he will be there.", "Дорога снова открыта. Войди так же на любом устройстве, и герой будет там.")
            ) {
                Button(tr("Go on", "Дальше")) { vm.goOn(appState) }.buttonStyle(.primary)
            }
        } else if let conflict = vm.conflict {
            BindConflictCard(vm: vm, conflict: conflict, heroName: heroName, rise: rise)
        } else if vm.errorMessage != nil, !vm.isLoading {
            NoticeCard(
                art: .medal("icon-padlock"), title: tr("\(heroName) isn't \(isWalled ? "in the book" : "bound") yet", "\(heroName) пока \(isWalled ? "не в книге" : "без привязки")"),
                words: tr("The link didn't go through. He is still on this phone, nothing is lost.", "Привязка не прошла. Герой по-прежнему в этом телефоне, ничего не пропало.")
            ) {
                Button(tr("Try again", "Ещё раз")) { vm.tryAgain(appState) }.buttonStyle(.primary)
                Button(tr("Bind another way", "Привязать иначе")) { vm.errorMessage = nil }.buttonStyle(.ghost)
                if isWalled { SupportLine(question: tr("Still stuck?", "Всё ещё никак?")) }
            }
            .opensSiteInside()
        } else {
            card(rise: rise)
        }
    }

    private func card(rise: CGFloat) -> some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            BindHeroPicture(isWalled: isWalled, rise: rise)

            Text(title)
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(words)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let offer { BindGiftPurses(offer: offer) }

            SocialSignInButtons(
                purpose: .continue,
                onApple: {
                    SFXManager.shared.play(.uiTap)
                    vm.triggerAppleSignIn(appState: appState)
                },
                onGoogle: {
                    SFXManager.shared.play(.uiTap)
                    Task { await vm.handleGoogleSignIn(appState: appState) }
                }
            )

            Button(tr("Use my email", "Через почту")) { leave(to: .upgradeGuest) }
                .buttonStyle(.secondary)

            if isWalled {
                Button(tr("Settings", "Настройки")) { leave(to: .settings) }
                    .buttonStyle(.ghost)
            } else if let note {
                Text(note)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    .multilineTextAlignment(.center)
            }
        }
        .disabled(vm.isLoading)
        .opacity(vm.isLoading ? 0.6 : 1)
        .overlay(alignment: .topTrailing) {
            if !isWalled {
                Button(tr("Not now", "Не сейчас"), action: notNow)
                    .buttonStyle(.closeButton)
                    .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
                    .offset(x: LayoutConstants.spaceMD, y: -LayoutConstants.spaceMD)
                    .disabled(vm.isLoading)
            }
        }
    }

    private var title: String {
        if isWalled { return tr("Sign the book", "Вписаться в книгу") }
        return offer == nil ? tr("Bind your hero", "Привяжи героя") : tr("A gift for your name", "Подарок за имя")
    }

    private var words: String {
        if isWalled {
            return tr("\(heroName) has a name now, and the road goes on only for those in the book. Everything he has stays his.", "У героя \(heroName) теперь есть имя, а дальше дорога только для тех, кто в книге. Всё нажитое останется при нём.")
        }
        let why = tr("\(heroName) lives only in this phone. Bind him, and he follows you to any device.", "\(heroName) живёт только в этом телефоне. Привяжи героя, и он будет с тобой на любом устройстве.")
        return offer == nil ? why : why + tr(" He Who Remembers pays.", " Платит Помнящий.")
    }

    private var note: String? {
        guard let offer else { return nil }
        if let day = offer.giftLastDay { return tr("Once per player. Until \(day).", "Один раз на игрока. До \(day).") }
        if let wall = offer.wallLevel { return tr("Once per player. Until level \(wall).", "Один раз на игрока. До уровня \(wall).") }
        return tr("Once per player.", "Один раз на игрока.")
    }

    private func notNow() {
        guard !isWalled, !vm.isLoading else { return }
        appState.dismissActiveModal()
    }

    /// The wall is put up again when the player comes back to the city.
    private func leave(to route: AppRoute) {
        appState.dismissActiveModal()
        appState.mainPath.append(route)
    }
}

/// "This Google account has a hero": two rosters can't become one.
struct BindConflictCard: View {
    @Environment(AppState.self) private var appState
    let vm: UpgradeGuestViewModel
    let conflict: UpgradeGuestViewModel.Conflict
    let heroName: String
    var rise: CGFloat = 150

    var body: some View {
        NoticeCard(
            art: .figure("npc-chronicler-check"), rise: rise, title: tr("This \(conflict.way.name) account has a hero", "В этом аккаунте \(conflict.way.name) уже есть герой"),
            words: tr("\(conflict.hero), level \(conflict.level). Two rosters can't become one, so choose who you play. \(heroName) stays on this phone.", "\(conflict.hero), уровень \(conflict.level). Два списка героев в один не слить, так что выбирай, кем играть. \(heroName) останется в этом телефоне.")
        ) {
            Button(tr("Play as \(conflict.hero)", "Играть за \(conflict.hero)")) { Task { await vm.playTheOther(appState) } }
                .buttonStyle(.primary)
                .buttonLoading(vm.isLoading)
            Button(tr("Bind \(heroName) another way", "Привязать \(heroName) иначе")) { vm.conflict = nil }
                .buttonStyle(.ghost)
        }
        .disabled(vm.isLoading)
    }
}

/// The chest in the dead hand, or the Chronicler with his book. Stands behind the
/// upper edge of a `.modalOverlay()` card, first in it, and takes no room.
struct BindHeroPicture: View {
    let isWalled: Bool
    let rise: CGFloat

    var body: some View {
        Group {
            if isWalled {
                Image(decorative: "npc-chronicler-check")
                    .resizable()
                    .scaledToFit()
                    .frame(height: rise)
            } else {
                // The wrist stays below the edge: the hand comes out from behind the card.
                Image(decorative: "bind-gift")
                    .resizable()
                    .scaledToFit()
                    .frame(height: rise * 1.36)
                    .frame(height: rise, alignment: .top)
                    .clipped()
            }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 3)
        .padding(.top, -LayoutConstants.spaceLG - rise)
        // The card's own spacing would leave a hole under a thing that takes no room.
        .padding(.bottom, -LayoutConstants.spaceMS)
    }
}

/// What the bind pays.
struct BindGiftPurses: View {
    let offer: GuestBindOffer

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if offer.giftGold > 0 { purse("icon-gold", offer.giftGold, "gold", DarkFantasyTheme.goldBright) }
            if offer.giftGems > 0 { purse("icon-gems", offer.giftGems, "gems", DarkFantasyTheme.cyan) }
        }
    }

    private func purse(_ icon: String, _ amount: Int, _ unit: String, _ color: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(amount.formatted())
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(color)
            Text(unit)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .forgedWell(tint: color)
        .accessibilityElement(children: .combine)
    }
}
