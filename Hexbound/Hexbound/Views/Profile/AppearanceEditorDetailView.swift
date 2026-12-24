import SwiftUI

/// Appearance (2026-12-23, canvas "Appearance, герой в центре"): the hero is the
/// screen. LOOKS, FRAMES and HALLS dress the same stage — he stands across the
/// whole width in his room; under him his name, one strip with everything to try on
/// and one button: buy, equip, or how to earn it. Paid looks go through a
/// confirmation sheet that shows the price and the balance after.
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

    /// The look's window in the purchase sheet.
    private static let sheetWindow: CGFloat = 120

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
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Appearance")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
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
            }
            .noGlassPlatter()
        }
        .sheet(
            isPresented: Binding(
                get: { vm?.showPurchaseSheet ?? false },
                set: { vm?.showPurchaseSheet = $0 }
            ),
            onDismiss: { vm?.purchaseSheetDismissed() }
        ) {
            if let vm {
                purchaseSheet(vm: vm)
                    .presentationDetents([.height(580), .large])
                    .presentationDragIndicator(.visible)
                    .presentationBackground(DarkFantasyTheme.bgSecondary)
            }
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

    // MARK: - Purchase Sheet

    @ViewBuilder
    private func purchaseSheet(vm: AppearanceEditorViewModel) -> some View {
        if let skin = vm.selectedSkin, let status = vm.selectedStatus {
            let rarityColor = DarkFantasyTheme.rarityColor(for: skin.itemRarity)

            VStack(spacing: LayoutConstants.spaceMD) {
                Text("Confirm Purchase")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .padding(.top, LayoutConstants.spaceLG)

                let tile = CGSize(
                    width: Self.sheetWindow,
                    height: (Self.sheetWindow * LayoutConstants.heroFrameWindowAspect).rounded()
                )
                ZStack {
                    DarkFantasyTheme.bgTertiary
                    editorSkinImage(skin)
                }
                .frame(width: tile.width, height: tile.height)
                .clipped()
                .portraitFrame(.standard, tile: tile)
                .padding(.vertical, Self.sheetWindow * 0.18)
                .dualShadow(glowColor: rarityColor.opacity(0.35), glowRadius: 14, depth: .elevated)
                .accessibilityHidden(true)

                VStack(spacing: LayoutConstants.spaceXS) {
                    ForgedTag(text: skin.rarity.uppercased(), ink: rarityColor, dot: rarityColor)
                    Text(skin.displayName)
                        .font(DarkFantasyTheme.title)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Text("Cosmetic only — stats don't change")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }

                VStack(spacing: LayoutConstants.spaceSM) {
                    confirmRow("Price") { priceDisplay(status, balance: nil) }
                    confirmRow("Balance after") { priceDisplay(status, balance: balance(for: status)) }
                }
                .padding(LayoutConstants.spaceMD)
                .forgedPanel(small: true)
                .padding(.horizontal, LayoutConstants.spaceMD)

                HStack(spacing: LayoutConstants.spaceSM) {
                    Button("Cancel") {
                        vm.showPurchaseSheet = false
                    }
                    .buttonStyle(.ghost)

                    if case .gems = status {
                        Button("Buy & Equip") {
                            vm.confirmPurchase()
                        }
                        .buttonStyle(.premium)
                    } else {
                        Button("Buy & Equip") {
                            vm.confirmPurchase()
                        }
                        .buttonStyle(.primary)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceMD)

                Spacer(minLength: 0)
            }
        }
    }

    private func balance(for status: SkinStatus) -> Int {
        let character = appState.currentCharacter
        switch status {
        case .gems(let price): return (character?.gems ?? 0) - price
        case .gold(let price): return (character?.gold ?? 0) - price
        case .equipped, .owned: return 0
        }
    }

    /// `balance == nil` shows the price; otherwise the remaining balance in the same currency.
    @ViewBuilder
    private func priceDisplay(_ status: SkinStatus, balance: Int?) -> some View {
        switch status {
        case .gems(let price):
            CurrencyDisplay(gold: 0, gems: balance ?? price, size: .mini, currencyType: .gems, animated: false)
        case .gold(let price):
            CurrencyDisplay(gold: balance ?? price, size: .mini, currencyType: .gold, animated: false)
        case .equipped, .owned:
            EmptyView()
        }
    }

    private func confirmRow<Content: View>(_ label: String, @ViewBuilder value: () -> Content) -> some View {
        HStack {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            value()
        }
    }

    // MARK: - Skin Image Helper

    private func editorSkinImage(_ skin: AppearanceSkin) -> some View {
        CachedAssetImage(
            key: skin.resolvedImageKey,
            url: skin.imageUrl,
            systemIcon: "person.fill"
        )
    }
}
