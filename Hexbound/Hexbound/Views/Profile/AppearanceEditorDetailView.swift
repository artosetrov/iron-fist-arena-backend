import SwiftUI

/// Appearance editor — "wardrobe" layout: the selected look on top, every
/// skin of the hero's race + gender in one gallery (free, gold and gem skins
/// alike) with filter chips, and one contextual CTA: Equip / Buy / Equipped.
/// Paid skins go through a confirmation sheet that shows the price and the
/// balance after.
struct AppearanceEditorDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: AppearanceEditorViewModel?
    @State private var framesVM: PortraitFramesViewModel?
    @State private var hallsVM: HeroHallsViewModel?
    /// 0 = LOOKS (skins), 1 = FRAMES (portrait frames), 2 = HALLS (hero halls).
    @State private var tab = 0

    /// The look's window in the purchase sheet.
    private static let sheetWindow: CGFloat = 120

    private let galleryColumns = Array(
        repeating: GridItem(.flexible(), spacing: LayoutConstants.inventoryGap),
        count: 3
    )

    var body: some View {
        ZStack {
            // The wardrobe with its tall mirror (2026-12-19).
            ScreenBackdrop(image: "bg-wardrobe")

            if let vm {
                Group {
                    if vm.isLoadingSkins && vm.allSkins.isEmpty {
                        HexPulseLoader(.compact)
                            .tint(DarkFantasyTheme.gold)
                    } else {
                        VStack(spacing: 0) {
                            TabSwitcher(tabs: ["LOOKS", "FRAMES", "HALLS"], selectedIndex: $tab)
                                .padding(.horizontal, LayoutConstants.screenPadding)
                                .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)

                            if tab == 2, let hallsVM {
                                HeroHallGalleryView(vm: hallsVM)
                            } else if tab == 1, let framesVM {
                                PortraitFrameGalleryView(vm: framesVM)
                            } else {
                                VStack(spacing: LayoutConstants.sectionGap) {
                                    heroRow(vm: vm)
                                    filterRow(vm: vm)
                                }
                                .padding(.horizontal, LayoutConstants.screenPadding)
                                .padding(.top, LayoutConstants.spaceSM)
                                .padding(.bottom, LayoutConstants.spaceMS)

                                // The slots scroll on under the CTA's fade.
                                ScrollView {
                                    galleryGrid(vm: vm)
                                        .padding(.horizontal, LayoutConstants.screenPadding)
                                        // room for the first row's crests and the chosen slot's glow
                                        .padding(.top, LayoutConstants.spaceMS)
                                        .padding(.bottom, LayoutConstants.spaceMD)
                                }
                                .safeAreaInset(edge: .bottom, spacing: 0) {
                                    bottomBar(vm: vm)
                                }
                            }
                        }
                    }
                }
                .transaction { $0.animation = nil }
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
                Text("APPEARANCE")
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
        .onChange(of: vm?.didSave ?? false) { _, saved in
            if saved { if !appState.mainPath.isEmpty { appState.mainPath.removeLast() } }
        }
    }

    // MARK: - The look (one block, 2026-12-19)
    //
    // Canvas board Вн1 (Art, 13:35: "make the composition one block"): a forged
    // panel lit in the look's rarity; the look in the arch frame breaks out of
    // its top edge with the hero's level on the seal, body type and dice under
    // it; beside it the rarity tag with its gem, the name, the rail, the race
    // bonuses as tags and what owning it takes.

    @ViewBuilder
    private func heroRow(vm: AppearanceEditorViewModel) -> some View {
        let skin = vm.selectedSkin
        let rarityColor = skin.map { DarkFantasyTheme.rarityColor(for: $0.itemRarity) } ?? DarkFantasyTheme.gold
        let window: CGFloat = 96
        let tile = CGSize(width: window, height: (window * LayoutConstants.heroFrameWindowAspect).rounded())
        let seal = (window * LayoutConstants.heroFrameSeal).rounded()

        HStack(alignment: .top, spacing: 14) {
            // The look in its arch, out over the panel's top edge.
            VStack(spacing: LayoutConstants.spaceSM) {
                ZStack {
                    DarkFantasyTheme.bgTertiary
                    if let skin {
                        editorSkinImage(skin)
                            .id(skin.skinKey)
                            .transition(.opacity)
                    }
                }
                .frame(width: tile.width, height: tile.height)
                .clipped()
                .portraitFrame(.standard, tile: tile)
                .overlay(alignment: .topTrailing) {
                    if let level = appState.currentCharacter?.level {
                        Text("\(level)")
                            .font(DarkFantasyTheme.heroSealLevel)
                            .foregroundStyle(DarkFantasyTheme.heroSealInk)
                            .frame(width: seal, height: seal)
                            .background {
                                Image(decorative: "hero-level-seal")
                                    .resizable()
                                    .interpolation(.high)
                                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
                            }
                            .offset(x: seal * 0.45, y: -window * 0.2)
                            .accessibilityLabel("Level \(level)")
                    }
                }
                .padding(.top, window * 0.2)
                .padding(.bottom, window * 0.16)
                .dualShadow(glowColor: rarityColor.opacity(0.35), glowRadius: 14, depth: .elevated)
                .animation(.easeInOut(duration: MotionConstants.fast), value: vm.selectedSkinKey)
                .accessibilityHidden(true)

                HStack(spacing: LayoutConstants.spaceMS) {
                    controlButton(
                        asset: vm.selectedGender == .male ? "ui-gender-male" : "ui-gender-female",
                        label: vm.selectedGender == .male ? "Switch to female looks" : "Switch to male looks"
                    ) {
                        vm.toggleGender()
                    }
                    controlButton(
                        asset: "ui-dice",
                        label: "Random owned look",
                        rotation: vm.diceRotation
                    ) {
                        vm.diceRotation += 360
                        vm.randomize()
                    }
                }
            }

            // What it is, and what it takes.
            VStack(alignment: .leading, spacing: 10) {
                if let skin {
                    ForgedTag(
                        text: skin.rarity.uppercased(),
                        ink: rarityColor,
                        dot: rarityColor
                    )
                    Text(skin.displayName.uppercased())
                        .font(DarkFantasyTheme.wardrobeLookName)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                ForgedDivider(railHeight: 7)
                    .padding(.trailing, LayoutConstants.spaceSM)

                if let origin = vm.selectedOrigin {
                    TalentFlowLayout(spacing: 4) {
                        ForEach(Self.bonusTags(origin.bonuses)) { tag in
                            ForgedTag(text: tag.text, icon: tag.icon, ink: tag.ink, height: 24)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(origin.displayName): \(origin.bonuses)")
                }

                if let status = vm.selectedStatus {
                    Text(Self.statusLine(status))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .padding(.top, 40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
        .background {
            // The panel starts below the arch's crest: the look breaks out of it.
            ZStack(alignment: .topLeading) {
                ForgedPanel()
                    .shadow(color: rarityColor.opacity(0.25), radius: 24)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 24, y: 8)
                RadialGradient(
                    colors: [rarityColor.opacity(0.38), rarityColor.opacity(0)],
                    center: UnitPoint(x: 0.24, y: 0.42),
                    startRadius: 0,
                    endRadius: 150
                )
                .padding(10)
                .allowsHitTesting(false)
            }
            .padding(.top, 24)
        }
    }

    /// A race bonus as a tag: "+2 CHA" with the stat's sign.
    private struct LookBonusTag: Identifiable {
        let text: String
        let icon: String?
        let ink: Color
        var id: String { text }
    }

    /// "+2 Charisma  +1 Wisdom" → tags "+2 CHA", "+1 WIS" with the stats' signs.
    private static func bonusTags(_ bonuses: String) -> [LookBonusTag] {
        bonuses
            .components(separatedBy: "  ")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { (part: String) -> LookBonusTag in
                let pieces = part.split(separator: " ", maxSplits: 1).map(String.init)
                let amount = pieces.first ?? part
                let name = pieces.count > 1 ? pieces[1] : ""
                let stat = StatType.allCases.first { $0.fullName == name }
                let negative = amount.hasPrefix("-")
                let shown: String = negative ? "−" + String(amount.dropFirst()) : amount
                return LookBonusTag(
                    text: "\(shown) \(stat?.rawValue ?? name.uppercased())",
                    icon: stat?.iconAsset,
                    ink: negative ? DarkFantasyTheme.statLossInk : DarkFantasyTheme.statWinInk
                )
            }
    }

    private static func statusLine(_ status: SkinStatus) -> String {
        switch status {
        case .gems(let price): "Not owned · \(price) gems"
        case .gold(let price): "Not owned · \(price.formatted()) gold"
        case .owned: "Owned"
        case .equipped: "Wearing it"
        }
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

    // MARK: - Filter Chips

    @ViewBuilder
    private func filterRow(vm: AppearanceEditorViewModel) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(SkinFilter.allCases) { item in
                let isActive = vm.filter == item
                Button {
                    vm.filter = item
                } label: {
                    Text("\(item.title.uppercased()) \(vm.count(for: item))")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .buttonStyle(.colorToggle(isActive: isActive))
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
    }

    // MARK: - Gallery

    @ViewBuilder
    private func galleryGrid(vm: AppearanceEditorViewModel) -> some View {
        let skins = vm.gallerySkins

        if skins.isEmpty {
            VStack(spacing: LayoutConstants.spaceMS) {
                Text(vm.filter == .owned ? "No owned looks for this hero yet" : "No looks in this filter")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                Button("SHOW ALL") {
                    vm.filter = .all
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                .frame(maxWidth: 200)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, LayoutConstants.spaceLG)
        } else {
            LazyVGrid(columns: galleryColumns, spacing: LayoutConstants.inventoryRowGap) {
                ForEach(skins) { skin in
                    skinTile(
                        skin,
                        status: vm.status(of: skin),
                        isSelected: vm.selectedSkinKey == skin.skinKey
                    ) {
                        vm.select(skin)
                    }
                }
            }
        }
    }

    /// A look on a painted item slot (2026-12-19): the frame of its rarity over
    /// the lit bed, the gold shield while you wear it, the price on the shelf.
    private func skinTile(
        _ skin: AppearanceSkin,
        status: SkinStatus,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        lookSlot(skin, status: status, side: geo.size.width)
                    }
                }
                .dualShadow(
                    glowColor: isSelected ? DarkFantasyTheme.goldBright.opacity(0.85) : .clear,
                    glowRadius: 10,
                    depth: .panel
                )
        }
        .buttonStyle(ItemSlotPressStyle())
        .accessibilityLabel("\(skin.name), \(skin.rarity), \(statusText(status))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func lookSlot(_ skin: AppearanceSkin, status: SkinStatus, side: CGFloat) -> some View {
        let rarity = skin.itemRarity
        let opening = side * ItemSlotMetrics.opening
        let shelf = side * ItemSlotLayout.shelfLine
        let shelfY = opening / 2 + side * 0.01 - shelf / 2
        let worn = side * ItemSlotLayout.wornWidth

        return ZStack {
            ItemSlotBed(
                side: side,
                glow: DarkFantasyTheme.rarityColor(for: rarity),
                glowOpacity: ItemSlotLayout.glow(rarity)
            )
            editorSkinImage(skin)
                .frame(width: opening, height: opening)
                .clipped()

            if let price = Self.price(of: status) {
                Image(decorative: "slot-shelf")
                    .resizable(capInsets: EdgeInsets(top: 6, leading: 8, bottom: 4, trailing: 8), resizingMode: .stretch)
                    .frame(width: opening + side * 0.04, height: shelf)
                    .offset(y: shelfY)
                price
                    .frame(width: opening, height: shelf)
                    .offset(y: shelfY)
            }

            ItemSlotFrameImage(rarity: rarity, side: side)

            if status == .equipped {
                ItemSlotWornTag(width: worn)
                    .frame(width: side, height: side, alignment: .topLeading)
                    .offset(x: -side * ItemSlotLayout.wornOutX, y: -side * ItemSlotLayout.wornOutY)
            }
        }
        .frame(width: side, height: side)
    }

    /// The price on the shelf, or nothing for a look you have.
    private static func price(of status: SkinStatus) -> AnyView? {
        switch status {
        case .gems(let price):
            return AnyView(CurrencyDisplay(gold: 0, gems: price, size: .mini, currencyType: .gems, animated: false))
        case .gold(let price):
            return AnyView(CurrencyDisplay(gold: price, size: .mini, currencyType: .gold, animated: false))
        case .owned, .equipped:
            return nil
        }
    }

    private func statusText(_ status: SkinStatus) -> String {
        switch status {
        case .gems(let price): "\(price) gems"
        case .gold(let price): "\(price) gold"
        case .owned: "owned"
        case .equipped: "equipped"
        }
    }

    // MARK: - Bottom Bar (balance + contextual CTA)

    @ViewBuilder
    private func bottomBar(vm: AppearanceEditorViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if let character = appState.currentCharacter {
                HStack {
                    Text("Balance")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                    Spacer()
                    CurrencyDisplay(gold: character.gold, gems: character.gems ?? 0, size: .compact)
                        .wallet()
                }
                .padding(.horizontal, LayoutConstants.spaceXS)
            }

            if !vm.errorMessage.isEmpty {
                Text(vm.errorMessage)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textDanger)
                    .multilineTextAlignment(.center)
            }

            // Gems buy on the amethyst plate, everything else on gold.
            if case .gems = vm.selectedStatus {
                Button {
                    vm.primaryTapped()
                } label: {
                    primaryLabel(vm: vm)
                }
                .buttonStyle(.premium)
                .buttonLoading(vm.isSaving)
                .disabled(!vm.primaryEnabled)
            } else {
                Button {
                    vm.primaryTapped()
                } label: {
                    primaryLabel(vm: vm)
                }
                .buttonStyle(.primary(enabled: vm.primaryEnabled))
                .buttonLoading(vm.isSaving)
                .disabled(!vm.primaryEnabled)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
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

    @ViewBuilder
    private func primaryLabel(vm: AppearanceEditorViewModel) -> some View {
        switch vm.selectedStatus ?? .equipped {
        case .gems(let price):
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("BUY FOR")
                CurrencyDisplay(
                    gold: 0, gems: price, size: .mini, currencyType: .gems,
                    animated: false, textColorOverride: DarkFantasyTheme.textOnGold
                )
            }
        case .gold(let price):
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("BUY FOR")
                CurrencyDisplay(
                    gold: price, size: .mini, currencyType: .gold,
                    animated: false, textColorOverride: DarkFantasyTheme.textOnGold
                )
            }
        case .owned:
            Text("EQUIP")
        case .equipped:
            Text("EQUIPPED")
        }
    }

    // MARK: - Purchase Sheet

    @ViewBuilder
    private func purchaseSheet(vm: AppearanceEditorViewModel) -> some View {
        if let skin = vm.selectedSkin, let status = vm.selectedStatus {
            let rarityColor = DarkFantasyTheme.rarityColor(for: skin.itemRarity)

            VStack(spacing: LayoutConstants.spaceMD) {
                Text("CONFIRM PURCHASE")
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
                    Button("CANCEL") {
                        vm.showPurchaseSheet = false
                    }
                    .buttonStyle(.ghost)

                    if case .gems = status {
                        Button("BUY & EQUIP") {
                            vm.confirmPurchase()
                        }
                        .buttonStyle(.premium)
                    } else {
                        Button("BUY & EQUIP") {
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
