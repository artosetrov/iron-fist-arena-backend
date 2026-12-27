import SwiftUI

/// Appearance (2026-12-23, canvas "Appearance, герой в центре"): the hero is the
/// screen. LOOKS, FRAMES and HALLS dress the same stage — he stands across the
/// whole width in his room; under him his name, one strip with everything to try on
/// and one button: buy, equip, or how to earn it. Paid looks go through a
/// question (`LookPurchaseCard`) that shows the price and the balance after.
struct AppearanceEditorDetailView: View {
    private enum Tab: Int {
        case looks, frames, halls
    }

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: AppearanceEditorViewModel?
    @State private var framesVM: PortraitFramesViewModel?
    @State private var hallsVM: HeroHallsViewModel?
    @State private var tabIndex = 0
    /// Which side the next look slides in from.
    @State private var direction: CGFloat = 1

    /// Opens with this look chosen and the question asked: for the pictures (`DuelPreviewView`).
    private let asksFor: String?

    init(asksFor: String? = nil) {
        self.asksFor = asksFor
    }

    /// While the question is up, only what is on its card can be pressed.
    private var isAsking: Bool { vm?.showPurchaseConfirm ?? false }

    private var tab: Tab { Tab(rawValue: tabIndex) ?? .looks }

    var body: some View {
        ZStack {
            AppearanceRoom(
                characterClass: heroClass,
                hall: hallsVM?.stageHall,
                light: tab == .halls ? nil : vm?.selectedSkin.map { DarkFantasyTheme.rarityColor(for: $0.itemRarity) }
            )

            if let vm, let framesVM, let hallsVM {
                if vm.isLoadingSkins && vm.allSkins.isEmpty {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                } else {
                    VStack(spacing: 0) {
                        TabSwitcher(tabs: ["LOOKS", "FRAMES", "HALLS"], selectedIndex: $tabIndex)
                            .padding(.horizontal, LayoutConstants.screenPadding)
                            .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)

                        stage(vm: vm, framesVM: framesVM)

                        VStack(spacing: LayoutConstants.spaceMD) {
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
                        }
                    }
                    .accessibilityHidden(isAsking)
                }
            }

            if let vm, vm.showPurchaseConfirm, let skin = vm.selectedSkin, let status = vm.selectedStatus {
                LookPurchaseCard(
                    skin: skin,
                    status: status,
                    gold: appState.currentCharacter?.gold ?? 0,
                    gems: appState.currentCharacter?.gems ?? 0,
                    onBuy: { vm.confirmPurchase() },
                    onCancel: { vm.showPurchaseConfirm = false }
                )
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
        }
        .animation(.easeOut(duration: MotionConstants.overlayFade), value: isAsking)
        .navigationBarBackButtonHidden(true)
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
                Text("Appearance")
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
                if let asksFor {
                    newVM.selectedSkinKey = asksFor
                    newVM.showPurchaseConfirm = true
                }
            }
            if hallsVM == nil {
                hallsVM = HeroHallsViewModel(appState: appState)
            }
            if framesVM == nil {
                framesVM = PortraitFramesViewModel(appState: appState)
            }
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
        }
    }

    private var selectedID: String? {
        switch tab {
        case .looks: vm?.selectedSkinKey
        case .frames: framesVM?.selectedID
        case .halls: hallsVM?.selectedID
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
            AppearanceHero(
                skin: vm.selectedSkin,
                characterClass: heroClass,
                hall: hallsVM?.stageHall,
                frame: tab == .frames ? framesVM.stageArt : nil,
                plateHeight: LayoutConstants.appearancePlate,
                direction: direction
            )
            // where a purchase's coins fly to
            .flightAnchor(PortraitFramesViewModel.stageAnchor)
            .flightAnchor(HeroHallsViewModel.stageAnchor)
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
            .accessibilityLabel("Your hero, \(selectedItem?.name ?? "")")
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
                label: vm.selectedGender == .male ? "Switch to female looks" : "Switch to male looks"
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
                    Text(item.name)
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
                label: "Random owned look",
                rotation: vm.diceRotation
            ) {
                vm.diceRotation += 360
                vm.randomize()
            }
            .opacity(tab == .looks ? 1 : 0)
            .disabled(tab != .looks)
            .accessibilityHidden(tab != .looks)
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
                CurrencyDisplay(gold: character.gold, gems: character.gems ?? 0, size: .widget)
                    .wallet()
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
        let saving = tab == .looks && vm.isSaving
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
        case .owned, .gold, .gems: true
        }
    }

    private func act() {
        switch tab {
        case .looks: vm?.primaryTapped()
        case .frames: framesVM?.actOnPreview()
        case .halls: hallsVM?.actOnPreview()
        }
    }

    @ViewBuilder
    private func actionLabel(_ offer: AppearanceOffer) -> some View {
        switch offer {
        case .gems(let price):
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("Buy for")
                CurrencyDisplay(
                    gold: 0, gems: price, size: .mini, currencyType: .gems,
                    animated: false, textColorOverride: DarkFantasyTheme.ladderName
                )
            }
        case .gold(let price):
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("Buy for")
                CurrencyDisplay(
                    gold: price, size: .mini, currencyType: .gold,
                    animated: false, textColorOverride: DarkFantasyTheme.textOnGold
                )
            }
        case .owned:
            Text("Equip")
        case .worn:
            Text("Equipped")
        case .locked(let how):
            Text(how)
        }
    }
}

// MARK: - The question before a look is bought

/// The game's own dialog in place of the iOS sheet (2026-12-27, after the stat
/// points'): the look in the standard arch rises over the card's edge, under it
/// what it is, what is left in the purse, and the answers.
private struct LookPurchaseCard: View {
    let onBuy: () -> Void
    let onCancel: () -> Void

    /// What was asked. Kept: the gems are taken and the look is worn on the tap,
    /// while the card still fades.
    @State private var skin: AppearanceSkin
    @State private var status: SkinStatus
    @State private var gold: Int
    @State private var gems: Int

    /// The look's window, and how much of it stands above the card.
    private static let window: CGFloat = 120
    private static let rise: CGFloat = 70

    init(
        skin: AppearanceSkin, status: SkinStatus, gold: Int, gems: Int,
        onBuy: @escaping () -> Void, onCancel: @escaping () -> Void
    ) {
        _skin = State(initialValue: skin)
        _status = State(initialValue: status)
        _gold = State(initialValue: gold)
        _gems = State(initialValue: gems)
        self.onBuy = onBuy
        self.onCancel = onCancel
    }

    private var rarityColor: Color { DarkFantasyTheme.rarityColor(for: skin.itemRarity) }

    var body: some View {
        GameModal(accent: rarityColor, dismissOnBackdropTap: false, onDismiss: onCancel) {
            VStack(spacing: LayoutConstants.spaceMD) {
                portrait

                ForgedTag(text: skin.rarity.uppercased(), ink: rarityColor, dot: rarityColor)

                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(skin.name)
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                    Text("Only a look. Stats don't change.")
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
                    Button("Cancel", action: onCancel)
                        .buttonStyle(.ghost)
                }
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    private var portrait: some View {
        let art = PortraitFrameArt.standard
        let tile = CGSize(
            width: Self.window,
            height: (Self.window * LayoutConstants.heroFrameWindowAspect).rounded()
        )
        return ZStack {
            DarkFantasyTheme.bgTertiary
            CachedAssetImage(key: skin.resolvedImageKey, url: skin.imageUrl, systemIcon: "person.fill")
        }
        .frame(width: tile.width, height: tile.height)
        .clipped()
        .portraitFrame(art, tile: tile)
        .dualShadow(glowColor: rarityColor.opacity(0.35), glowRadius: 14, depth: .elevated)
        .padding(.top, -LayoutConstants.spaceLG - Self.rise)
        .padding(.bottom, Self.window * art.spillBelow)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var balanceLeft: some View {
        switch status {
        case .gems(let price):
            balanceRow("Gems left", value: gems - price, color: DarkFantasyTheme.cyan)
        case .gold(let price):
            balanceRow("Gold left", value: gold - price, color: DarkFantasyTheme.goldBright)
        case .equipped, .owned:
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
        switch status {
        case .gems(let price):
            Button(action: onBuy) { buyLabel("icon-gems", price) }
                .buttonStyle(.premium)
                .accessibilityLabel("Buy and equip for \(price) gems")
        case .gold(let price):
            Button(action: onBuy) { buyLabel("icon-gold", price) }
                .buttonStyle(.primary)
                .accessibilityLabel("Buy and equip for \(price) gold")
        case .equipped, .owned:
            EmptyView()
        }
    }

    private func buyLabel(_ icon: String, _ price: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text("Buy & Equip")
            Image(decorative: icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(price.formatted())
                .font(DarkFantasyTheme.numeral)
        }
    }
}
