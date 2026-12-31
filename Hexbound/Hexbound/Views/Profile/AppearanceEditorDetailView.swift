import SwiftUI

/// Appearance (2026-12-23, canvas "Appearance, герой в центре"): the hero is the
/// screen. LOOKS, FRAMES and HALLS dress the same stage — he stands across the
/// whole width in his room; under him his name, one strip with everything to try on
/// and one button: buy, equip, or how to earn it. Whatever costs gold or gems goes
/// through a question (`AppearancePurchaseCard`): the price and the balance after.
struct AppearanceEditorDetailView: View {
    private enum Tab: Int {
        case looks, frames, halls, nests
    }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: AppearanceEditorViewModel?
    @State private var framesVM: PortraitFramesViewModel?
    @State private var hallsVM: HeroHallsViewModel?
    @State private var nestsVM: DiceNestsViewModel?
    @State private var tabIndex = 0
    /// Which side the next look slides in from.
    @State private var direction: CGFloat = 1

    /// A thing to open with, chosen and asked about: for the pictures (`DuelPreviewView`).
    enum Question {
        case look(String)
        case frame(PortraitFrameEntry)
        case hall(HeroHallEntry)
        /// The HALLS strip, the first one tried on; nothing asked.
        case shelf([HeroHallEntry])
        /// The NESTS strip, one tried on; `asks` = and asked about.
        case nests([DiceNestEntry], pick: String, asks: Bool)
    }

    private let asksFor: Question?

    init(asksFor: Question? = nil) {
        self.asksFor = asksFor
    }

    /// While the question is up, only what is on its card can be pressed.
    private var isAsking: Bool {
        switch tab {
        case .looks: vm?.showPurchaseConfirm ?? false
        case .frames: framesVM?.isAsking ?? false
        case .halls: hallsVM?.isAsking ?? false
        case .nests: nestsVM?.isAsking ?? false
        }
    }

    private var tab: Tab { Tab(rawValue: tabIndex) ?? .looks }

    var body: some View {
        ZStack {
            AppearanceRoom(
                characterClass: heroClass,
                hall: tab == .nests ? nestsVM?.stageRoom : hallsVM?.stageHall,
                light: tab == .halls || tab == .nests ? nil : vm?.selectedSkin.map { DarkFantasyTheme.rarityColor(for: $0.itemRarity) }
            )

            if let vm, let framesVM, let hallsVM, let nestsVM {
                if vm.isLoadingSkins && vm.allSkins.isEmpty {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                } else {
                    VStack(spacing: 0) {
                        TabSwitcher(tabs: [tr("LOOKS", "ОБЛИКИ"), tr("FRAMES", "РАМКИ"), tr("HALLS", "ЗАЛЫ"), tr("NESTS", "ГНЁЗДА")], selectedIndex: $tabIndex)
                            .padding(.horizontal, LayoutConstants.screenPadding)
                            .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)

                        stage(vm: vm, framesVM: framesVM)

                        VStack(spacing: LayoutConstants.spaceMD) {
                            if tab == .nests {
                                Text(nestsVM.lore)
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2, reservesSpace: true)
                                    .minimumScaleFactor(0.8)
                                    .padding(.horizontal, LayoutConstants.screenPadding)
                            }
                            AppearanceStrip(
                                items: items,
                                selectedID: selectedID,
                                characterClass: heroClass,
                                onPick: pick
                            )
                            // A tab is a new strip: it opens on its own chosen slot.
                            .id(tab)
                            bottomBar(vm: vm)
                        }
                        // room for the crests and the chosen slot's light
                        .padding(.top, LayoutConstants.spaceMD)
                        .background(DarkFantasyTheme.bgPrimary.ignoresSafeArea(edges: .bottom))
                    }
                    .task(id: tabIndex) {
                        switch tab {
                        case .looks: break
                        case .frames: await framesVM.load()
                        case .halls: await hallsVM.load()
                        case .nests: await nestsVM.load()
                        }
                    }
                    .accessibilityHidden(isAsking)
                }
            }

            if isAsking, let item = selectedItem {
                AppearancePurchaseCard(
                    item: item,
                    hero: vm?.selectedSkin,
                    characterClass: heroClass,
                    hall: hallsVM?.stageHall,
                    gold: appState.currentCharacter?.gold ?? 0,
                    gems: appState.currentCharacter?.gems ?? 0,
                    onBuy: confirmPurchase,
                    onCancel: cancelPurchase
                )
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
        }
        .animation(.easeOut(duration: MotionConstants.overlayFade), value: isAsking)
        .navigationBarBackButtonHidden(true)
        // Without it the bar keeps an empty line for a large title: 52 pt off the stage.
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
                    // Hidden in place: hiding the whole bar would make the page jump.
                    .opacity(isAsking ? 0 : 1)
                    .disabled(isAsking)
                    .accessibilityHidden(isAsking)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(tr("Appearance", "Облик"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .opacity(isAsking ? 0 : 1)
                    .accessibilityHidden(isAsking)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    HapticManager.light()
                    SFXManager.shared.play(.uiTap)
                    appState.mainPath = NavigationPath()
                    appState.currentScreen = .characterSelect
                } label: {
                    // Switch hero: the hero's race sign on the round plate.
                    Image(decorative: appState.currentCharacter?.origin.iconAsset ?? "icon-guild")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                }
                .buttonStyle(.forgedIcon(.round))
                .accessibilityLabel("Switch hero")
                .opacity(isAsking ? 0 : 1)
                .disabled(isAsking)
                .accessibilityHidden(isAsking)
            }
            .noGlassPlatter()
        }
        .onAppear {
            if vm == nil {
                let newVM = AppearanceEditorViewModel(appState: appState, cache: cache)
                vm = newVM
                Task { await newVM.fetchSkins() }
            }
            if hallsVM == nil {
                hallsVM = HeroHallsViewModel(appState: appState)
            }
            if nestsVM == nil {
                nestsVM = DiceNestsViewModel(appState: appState, cache: cache)
            }
            if framesVM == nil {
                framesVM = PortraitFramesViewModel(appState: appState)
                if let asksFor { ask(asksFor) }
            }
        }
    }

    // MARK: - The question before a purchase

    private func confirmPurchase() {
        switch tab {
        case .looks: vm?.confirmPurchase()
        case .frames: framesVM?.confirmPurchase()
        case .halls: hallsVM?.confirmPurchase()
        case .nests: nestsVM?.confirmPurchase()
        }
    }

    private func cancelPurchase() {
        switch tab {
        case .looks: vm?.showPurchaseConfirm = false
        case .frames: framesVM?.isAsking = false
        case .halls: hallsVM?.isAsking = false
        case .nests: nestsVM?.isAsking = false
        }
    }

    private func ask(_ question: Question) {
        switch question {
        case .look(let key):
            vm?.selectedSkinKey = key
            vm?.showPurchaseConfirm = true
        case .frame(let entry):
            tabIndex = Tab.frames.rawValue
            framesVM?.frames = [entry]
            framesVM?.pick(entry.key)
            framesVM?.isAsking = true
        case .hall(let entry):
            tabIndex = Tab.halls.rawValue
            hallsVM?.showsUnsoldHalls = true
            hallsVM?.halls = [entry]
            hallsVM?.pick(entry.key)
            hallsVM?.isAsking = true
        case .shelf(let entries):
            tabIndex = Tab.halls.rawValue
            hallsVM?.showsUnsoldHalls = true
            hallsVM?.halls = entries
            hallsVM?.pick(entries.first?.key)
        case .nests(let entries, let pick, let asks):
            tabIndex = Tab.nests.rawValue
            nestsVM?.nests = entries
            nestsVM?.pick(id: pick)
            nestsVM?.isAsking = asks
        }
    }

    // MARK: - What is on the stage

    private var heroClass: CharacterClass {
        appState.currentCharacter?.characterClass ?? .warrior
    }

    private var items: [AppearanceItem] {
        switch tab {
        case .looks: vm?.items ?? []
        case .frames: framesVM?.items ?? []
        case .halls: hallsVM?.items ?? []
        case .nests: nestsVM?.items ?? []
        }
    }

    private var selectedID: String? {
        switch tab {
        case .looks: vm?.selectedSkinKey
        case .frames: framesVM?.selectedID
        case .halls: hallsVM?.selectedID
        case .nests: nestsVM?.selectedID
        }
    }

    private var selectedItem: AppearanceItem? {
        let id = selectedID
        return items.first { $0.id == id }
    }

    private func pick(_ item: AppearanceItem) {
        let ids = items.map(\.id)
        if let from = selectedID.flatMap({ ids.firstIndex(of: $0) }), let to = ids.firstIndex(of: item.id) {
            direction = to < from ? -1 : 1
        }
        switch item.art {
        case .look(let skin): vm?.select(skin)
        case .frame: framesVM?.pick(id: item.id)
        case .hall: hallsVM?.pick(id: item.id)
        case .nest: nestsVM?.pick(id: item.id)
        }
    }

    /// A swipe over the hero: the next thing in the strip, round the end.
    private func step(_ by: Int) {
        let list = items
        guard list.count > 1, let at = list.firstIndex(where: { $0.id == selectedID }) else { return }
        pick(list[(at + by + list.count) % list.count])
        direction = by < 0 ? -1 : 1
        if tab == .looks {
            SFXManager.shared.play(.uiTap)
            HapticManager.selection()
        }
    }

    // MARK: - Stage

    private func stage(vm: AppearanceEditorViewModel, framesVM: PortraitFramesViewModel) -> some View {
        ZStack(alignment: .bottom) {
            Group {
                if tab == .nests, let nestsVM {
                    DiceNestStage(
                        nest: nestsVM.stageNest,
                        boss: nestsVM.stageBoss,
                        isTaken: nestsVM.isStageTaken,
                        characterClass: heroClass,
                        plateHeight: LayoutConstants.appearancePlate + LayoutConstants.spaceSM
                    )
                    .frame(maxHeight: .infinity, alignment: .top)
                } else {
                    AppearanceHero(
                        skin: vm.selectedSkin,
                        characterClass: heroClass,
                        hall: hallsVM?.stageHall,
                        frame: tab == .frames ? framesVM.stageArt : nil,
                        plateHeight: LayoutConstants.appearancePlate,
                        direction: direction
                    )
                }
            }
            // where a purchase's coins fly to
            .flightAnchor(PortraitFramesViewModel.stageAnchor)
            .flightAnchor(HeroHallsViewModel.stageAnchor)
            .flightAnchor(DiceNestsViewModel.stageAnchor)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: LayoutConstants.spaceMD)
                    .onEnded { drag in
                        let dx = drag.translation.width
                        guard abs(dx) > LayoutConstants.appearanceSwipe,
                              abs(dx) > abs(drag.translation.height) else { return }
                        step(dx < 0 ? 1 : -1)
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(tab == .nests ? "Your dice nest" : "Your hero"), \(selectedItem?.name ?? "")")
            .accessibilityAdjustableAction { move in
                switch move {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }

            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 0),
                    .init(color: DarkFantasyTheme.bgPrimary.opacity(0.8), location: 0.6),
                    .init(color: DarkFantasyTheme.bgPrimary, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: LayoutConstants.appearancePlate * 1.8)
            .allowsHitTesting(false)

            namePlate(vm: vm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The tag and the name over the hero's chest; body type and dice beside them
    /// on LOOKS.
    private func namePlate(vm: AppearanceEditorViewModel) -> some View {
        HStack(alignment: .bottom, spacing: LayoutConstants.spaceSM) {
            controlButton(
                asset: vm.selectedGender == .male ? "ui-gender-male" : "ui-gender-female",
                label: vm.selectedGender == .male ? tr("Switch to female looks", "Показать женские облики") : tr("Switch to male looks", "Показать мужские облики")
            ) {
                vm.toggleGender()
            }
            .opacity(tab == .looks ? 1 : 0)
            .disabled(tab != .looks)
            .accessibilityHidden(tab != .looks)

            VStack(spacing: LayoutConstants.spaceXS) {
                if let item = selectedItem {
                    let ink = DarkFantasyTheme.itemCardTint(for: item.rarity)
                    ForgedTag(text: item.tag, ink: ink, dot: ink)
                    Text(item.name.tr)
                        .font(DarkFantasyTheme.wardrobeLookName)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 8)
                }
            }
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)

            controlButton(
                asset: "ui-dice",
                label: tr("Random owned look", "Случайный свой облик"),
                rotation: vm.diceRotation
            ) {
                vm.diceRotation += 360
                vm.randomize()
            }
            .opacity(tab == .looks ? 1 : 0)
            .disabled(tab != .looks)
            .accessibilityHidden(tab != .looks)
            .overlay {
                if tab == .halls {
                    HallNestPreview(key: hallsVM?.stageHall ?? DuelHall.room(of: heroClass))
                }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .frame(height: LayoutConstants.appearancePlate, alignment: .bottom)
    }

    private func controlButton(
        asset: String,
        label: String,
        rotation: Double = 0,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(decorative: asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                .rotationEffect(.degrees(rotation))
                .animation(MotionConstants.smooth, value: rotation)
        }
        .buttonStyle(.forgedIcon(.iron, size: 44))
        .accessibilityLabel(label)
    }

    // MARK: - Bottom Bar (wallet + the one button)

    private func bottomBar(vm: AppearanceEditorViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if let character = appState.currentCharacter {
                HeroPurse(gold: character.gold, gems: character.gems ?? 0, isWallet: true, opensShop: true)
            }

            if tab == .looks, !vm.errorMessage.isEmpty {
                Text(vm.errorMessage)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textDanger)
                    .multilineTextAlignment(.center)
            }

            actionButton(vm: vm)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
    }

    /// Gems buy on the amethyst plate, everything else on gold.
    @ViewBuilder
    private func actionButton(vm: AppearanceEditorViewModel) -> some View {
        let offer = selectedItem?.offer ?? .worn
        let saving = (tab == .looks && vm.isSaving) || (tab == .halls && hallsVM?.isBuying == true)
        let live = isLive(offer) && !saving
        if case .gems = offer {
            Button(action: act) { actionLabel(offer) }
                .buttonStyle(.premium)
                .buttonLoading(saving)
                .disabled(!live)
        } else {
            Button(action: act) { actionLabel(offer) }
                .buttonStyle(.primary(enabled: live))
                .buttonLoading(saving)
                .disabled(!live)
        }
    }

    private func isLive(_ offer: AppearanceOffer) -> Bool {
        switch offer {
        case .worn, .locked: false
        case .owned, .gold, .gems, .money, .hunt: true
        }
    }

    private func act() {
        switch tab {
        case .looks: vm?.primaryTapped()
        case .frames: framesVM?.actOnPreview()
        case .halls: hallsVM?.actOnPreview()
        case .nests: nestsVM?.actOnPreview()
        }
    }

    @ViewBuilder
    private func actionLabel(_ offer: AppearanceOffer) -> some View {
        switch offer {
        case .gems(let price):
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("Buy for", "Купить за"))
                CurrencyDisplay(
                    gold: 0, gems: price, size: .mini, currencyType: .gems,
                    animated: false, textColorOverride: DarkFantasyTheme.ladderName
                )
            }
        case .gold(let price):
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("Buy for", "Купить за"))
                CurrencyDisplay(
                    gold: price, size: .mini, currencyType: .gold,
                    animated: false, textColorOverride: DarkFantasyTheme.textOnGold
                )
            }
        case .owned:
            Text(tr("Equip", "Надеть"))
        case .worn:
            Text(tr("Equipped", "Надето"))
        case .money(let price):
            Text(price.map { tr("Buy for \($0)", "Купить за \($0)") } ?? tr("Buy", "Купить"))
        case .hunt(let boss):
            Text(tr("Hunt \(boss)", "Охота: \(boss)"))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        case .locked(let how):
            // A sentence, not a word: a step smaller, or it runs onto the rivets.
            Text(how)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, LayoutConstants.spaceMD)
        }
    }
}

// MARK: - The question before a thing is bought

/// The game's own dialog in place of the iOS sheet (2026-12-27, after the stat
/// points'), for a look, a frame and a hall alike: the thing in its arch rises over
/// the card's edge, under it what it is, what is left in the purse, and the answers.
private struct AppearancePurchaseCard: View {
    /// The room behind the hero in a frame tried on.
    let characterClass: CharacterClass
    let hall: String?
    let onBuy: () -> Void
    let onCancel: () -> Void

    /// What was asked. Kept: the price is taken and the thing is worn on the tap,
    /// while the card still fades.
    @State private var item: AppearanceItem
    /// Who stands in a frame.
    @State private var hero: AppearanceSkin?
    @State private var gold: Int
    @State private var gems: Int

    /// The arch's window, and how much of it stands above the card.
    private static let window: CGFloat = 120
    private static let rise: CGFloat = 70

    init(
        item: AppearanceItem, hero: AppearanceSkin?, characterClass: CharacterClass, hall: String?,
        gold: Int, gems: Int, onBuy: @escaping () -> Void, onCancel: @escaping () -> Void
    ) {
        _item = State(initialValue: item)
        _hero = State(initialValue: hero)
        _gold = State(initialValue: gold)
        _gems = State(initialValue: gems)
        self.characterClass = characterClass
        self.hall = hall
        self.onBuy = onBuy
        self.onCancel = onCancel
    }

    private var rarityColor: Color { DarkFantasyTheme.rarityColor(for: item.rarity) }

    private var note: String {
        if case .hall = item.art {
            return tr("Your room, your side of the duel and your dice nests. Stats don't change.", "Твоя комната, твоя сторона дуэли и гнёзда для костей. Характеристики не меняются.")
        }
        if case .nest = item.art {
            return tr("Round both your dice in every duel, in any hall. Your rival sees it. Stats don't change.", "Окружает обе твои кости в каждой дуэли, в любом зале. Соперник это видит. Характеристики не меняются.")
        }
        return tr("Only for show. Stats don't change.", "Только для красоты. Характеристики не меняются.")
    }

    /// A look has a rarity of its own; a frame's and a hall's is only read off the
    /// price, so they are named for what they are.
    private var kind: String {
        switch item.art {
        case .look: item.tag
        case .frame: tr("PORTRAIT FRAME", "РАМКА ПОРТРЕТА")
        case .hall: tr("HALL", "ЗАЛ")
        case .nest: tr("DICE NEST", "ГНЕЗДО ДЛЯ КОСТЕЙ")
        }
    }

    var body: some View {
        GameModal(accent: rarityColor, dismissOnBackdropTap: false, onDismiss: onCancel) {
            VStack(spacing: LayoutConstants.spaceMD) {
                picture

                ForgedTag(text: kind, ink: rarityColor, dot: rarityColor)

                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(item.name.tr)
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                    Text(note)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                ForgedDivider(railHeight: 7)
                    .frame(height: 14)
                    .padding(.horizontal, LayoutConstants.spaceLG)

                balanceLeft

                VStack(spacing: LayoutConstants.spaceSM) {
                    buyButton
                    Button(tr("Cancel", "Отмена"), action: onCancel)
                        .buttonStyle(.ghost)
                }
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    @ViewBuilder
    private var picture: some View {
        if case .nest(let key) = item.art {
            let side = Self.window * 1.3
            ZStack {
                // The card's edge runs behind it.
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: side * 0.8, height: side * 0.8)
                DiceNestImage(key: key, side: side)
                DiceDieView(kind: .attack, face: 0, runeAsset: nil, size: Self.window * 0.72, look: .standard(characterClass))
            }
            .compositingGroup()
            .shadow(color: rarityColor.opacity(0.4), radius: 14)
            .padding(.top, -LayoutConstants.spaceLG - Self.rise)
            .accessibilityHidden(true)
        } else {
            arch
        }
    }

    /// A look and a hall in the standard arch, a frame round the hero himself.
    private var arch: some View {
        let art: PortraitFrameArt = if case .frame(let frame) = item.art { frame } else { .standard }
        let tile = CGSize(
            width: Self.window,
            height: (Self.window * LayoutConstants.heroFrameWindowAspect).rounded()
        )
        return ZStack(alignment: .bottom) {
            DarkFantasyTheme.bgTertiary
            switch item.art {
            case .look(let skin):
                figure(skin)
            case .frame:
                HeroClassScene(characterClass: characterClass, size: tile, hall: hall)
                if let hero { figure(hero) }
            case .hall(let key):
                HeroClassScene(characterClass: characterClass, size: tile, hall: key)
            case .nest:
                EmptyView()
            }
        }
        .frame(width: tile.width, height: tile.height)
        .clipped()
        .portraitFrame(art, tile: tile)
        .dualShadow(glowColor: rarityColor.opacity(0.35), glowRadius: 14, depth: .elevated)
        .padding(.top, -LayoutConstants.spaceLG - Self.rise)
        .padding(.bottom, Self.window * art.spillBelow)
        .accessibilityHidden(true)
    }

    private func figure(_ skin: AppearanceSkin) -> some View {
        CachedAssetImage(key: skin.resolvedImageKey, url: skin.imageUrl, systemIcon: "person.fill")
    }

    @ViewBuilder
    private var balanceLeft: some View {
        switch item.offer {
        case .gems(let price):
            balanceRow(tr("Gems left", "Камней останется"), value: gems - price, color: DarkFantasyTheme.cyan)
        case .gold(let price):
            balanceRow(tr("Gold left", "Золота останется"), value: gold - price, color: DarkFantasyTheme.goldBright)
        case .money, .worn, .owned, .locked, .hunt:
            EmptyView()
        }
    }

    private func balanceRow(_ label: String, value: Int, color: Color) -> some View {
        HStack {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            Text(value.formatted())
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(color)
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .accessibilityElement(children: .combine)
    }

    /// Gems buy on the amethyst plate, gold on gold.
    @ViewBuilder
    private var buyButton: some View {
        switch item.offer {
        case .gems(let price):
            Button(action: onBuy) { buyLabel("icon-gems", price) }
                .buttonStyle(.premium)
                .accessibilityLabel("Buy and equip for \(price) gems")
        case .gold(let price):
            Button(action: onBuy) { buyLabel("icon-gold", price) }
                .buttonStyle(.primary)
                .accessibilityLabel("Buy and equip for \(price) gold")
        case .money(let price):
            Button(action: onBuy) { Text(price.map { tr("Buy for \($0)", "Купить за \($0)") } ?? tr("Buy & Equip", "Купить и надеть")) }
                .buttonStyle(.primary)
        case .worn, .owned, .locked, .hunt:
            EmptyView()
        }
    }

    private func buyLabel(_ icon: String, _ price: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Buy & Equip", "Купить и надеть"))
            Image(decorative: icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(price.formatted())
                .font(DarkFantasyTheme.numeral)
        }
    }
}
