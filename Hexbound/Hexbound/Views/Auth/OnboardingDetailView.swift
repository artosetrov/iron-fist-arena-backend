import SwiftUI

/// Hero creation — "Forge Stage" (2026-10-16 redesign, concept A; 2026-12-17
/// scenes and hero card).
///
/// One shared stage: the hero's card stays centre-screen and reacts to every
/// choice (race / gender / look → portrait, class → crest, colour and bonuses,
/// name → the name plate). Behind it the origin's place (`ForgeBackdropView`),
/// with the class's layer once a class is chosen. Below it a single panel per
/// step: Origin → Class → Name, where the Chronicler checks the name
/// (`ForgeChroniclerDesk`). Pressing FORGE runs the Deck of Fate
/// (`ForgeCeremonyView`) and reveals the hero with the stats the server actually
/// granted.
struct OnboardingDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm = OnboardingViewModel()
    @FocusState private var nameFocused: Bool
    /// The step panel's height: the card takes what is left.
    @State private var panelHeight: CGFloat = 320
    /// The card on screen (global), for the class layer of the backdrop.
    @State private var cardFrame: CGRect = .zero
    /// A swipe on the card that is changing the race (Origin step, one free look).
    @GestureState private var raceDrag: CGFloat = 0
    @State private var filmOver = IntroFilm.isSeen

    /// The opening film runs over the forge before the first hero, so the
    /// forge is loaded and ready when it ends.
    private var showsFilm: Bool { !filmOver && appState.userCharacters.isEmpty }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForgeBackdropView(
                    origin: vm.selectedOrigin ?? .human,
                    heroClass: vm.step >= 1 || vm.phase != .editing ? vm.selectedClass : nil,
                    cardFrame: vm.phase == .editing ? cardFrame : .zero,
                    showsCrowd: vm.phase == .editing && vm.step == 0,
                    gender: vm.selectedGender,
                    raceDrag: raceDrag
                )

                switch vm.phase {
                case .editing:
                    editingLayout(size: geo.size)
                        .transition(.opacity)
                case .forging, .revealed:
                    ForgeCeremonyView(vm: vm) {
                        SFXManager.shared.play(.uiConfirm)
                        Task { await vm.enterCity(appState: appState, cache: cache) }
                    }
                    .transition(.opacity)
                }
            }
            .accessibilityHidden(showsFilm)
        }
        .overlay {
            if showsFilm {
                IntroFilmView {
                    withAnimation(.easeInOut(duration: 0.6)) { filmOver = true }
                }
                .transition(.opacity)
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            AudioManager.shared.playBGM("main-theme.mp3")
            PerfTrace.shared.arrive(.openForge)
        }
        .onChange(of: vm.phase) { _, phase in
            switch phase {
            case .revealed: PerfTrace.shared.arrive(.forge)
            case .editing: PerfTrace.shared.drop(.forge)
            case .forging: break
            }
        }
        // No `stopBGM()` on the way out: this screen disappears after the city
        // has appeared, so it silenced the city's track for every new hero
        // (Art, 2026-12-24). The next screen's `playBGM` swaps the track.
        .task {
            if vm.allSkins.isEmpty { vm.fetchSkins() }
            vm.fetchCreationOptions()
        }
    }

    // MARK: - Editing layout

    private func editingLayout(size: CGSize) -> some View {
        // The card takes the height the step panel leaves (the panel measures
        // itself); with the keyboard up the card shrinks and folds its stats.
        let topBarHeight = LayoutConstants.touchMin + LayoutConstants.spaceSM
        let lookRow: CGFloat = showsLookPicker ? 40 : 0
        let spare = size.height - topBarHeight - panelHeight - lookRow - LayoutConstants.spaceMD * 3
        let widthCap = (size.width - 2 * LayoutConstants.screenPadding) * (showsLookPicker ? 0.7 : 0.78)
        let cardWidth = max(120, min(292, widthCap, spare / ForgeHeroCard.aspect))
        // With the keyboard up on a short screen the Chronicler and the field win.
        let cardFits = spare / ForgeHeroCard.aspect >= 110

        return VStack(spacing: 0) {
            topBar
                .padding(.top, LayoutConstants.spaceSM)

            Spacer(minLength: LayoutConstants.spaceSM)

            if cardFits {
                heroStage(cardWidth: cardWidth.rounded())
                    .animation(MotionConstants.smooth, value: nameFocused)
                    .transition(.opacity)
            }

            Spacer(minLength: LayoutConstants.spaceSM)

            // A stable container: while one panel replaces another both sit in it,
            // so its height (what the card sizes against) never doubles.
            ZStack(alignment: .bottom) {
                Group {
                    switch vm.step {
                    case 0: ForgeOriginPanel(vm: vm)
                    case 1: ForgeClassPanel(vm: vm)
                    default: ForgeNamePanel(vm: vm, nameFocused: $nameFocused) { forge() }
                    }
                }
                .id(vm.step)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .bottom)),
                    removal: .opacity
                ))
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }

            if !vm.errorMessage.isEmpty {
                Text(vm.errorMessage)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textDanger)
                    .multilineTextAlignment(.center)
                    .padding(.top, LayoutConstants.spaceSM)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
    }

    private func forge() {
        guard vm.canProceed else { return }
        nameFocused = false
        SFXManager.shared.play(.uiConfirm)
        PerfTrace.shared.begin(.forge)
        // The city is unpacked while the ceremony plays.
        CityArt.prewarm()
        Task { await vm.forge() }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            backButton {
                SFXManager.shared.play(.uiBack)
                nameFocused = false
                if vm.step == 0 {
                    if !appState.authPath.isEmpty { appState.authPath.removeLast() }
                } else {
                    vm.prevStep()
                }
            }

            Spacer()

            // Named steps: the player always knows where they are and what's left.
            // Three forged studs on an iron rail (2026-12-19, Art: "более кастомно"):
            // done and current are gold, ahead is iron; the current step's name under it.
            VStack(spacing: LayoutConstants.space2XS) {
                HStack(spacing: 0) {
                    ForEach(0..<OnboardingViewModel.totalSteps, id: \.self) { i in
                        if i > 0 {
                            ForgedDivider(showsBoss: false)
                                .frame(width: 14)
                                .opacity(i <= vm.step ? 1 : 0.5)
                        }
                        stepStud(i)
                    }
                }
                Text(Self.stepNames[vm.step])
                    .font(DarkFantasyTheme.heroRibbonName)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
                    .contentTransition(.opacity)
            }
            .animation(MotionConstants.spring, value: vm.step)
            .accessibilityElement()
            .accessibilityLabel("Step \(vm.step + 1) of \(OnboardingViewModel.totalSteps): \(Self.stepNames[vm.step])")

            Spacer()

            // Labeled: a lone die read as "roll name" on step 3 and meant nothing on step 1.
            Button {
                withAnimation(MotionConstants.smooth) { vm.randomizeHero() }
            } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image("ui-dice")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                    Text("Random")
                }
            }
            .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
            .accessibilityLabel("Random hero")
        }
    }

    private var showsLookPicker: Bool {
        vm.step == 0 && vm.availableSkins.count > 1 && !nameFocused
    }

    /// With a single free look there is nothing to leaf through on the card, so a
    /// swipe changes the race.
    private var swipesRace: Bool {
        vm.step == 0 && !showsLookPicker
    }

    private func endRaceSwipe(_ value: DragGesture.Value) {
        let width = value.translation.width
        guard abs(width) > abs(value.translation.height) else { return }
        let flung = abs(value.predictedEndTranslation.width) > 180 && value.predictedEndTranslation.width * width > 0
        guard abs(width) > 66 || flung else { return }
        SFXManager.shared.play(.uiSlide)
        let next = ForgeRaceMove.neighbour(of: vm.selectedOrigin ?? .human, drag: width)
        withAnimation(MotionConstants.smooth) { vm.selectOrigin(next) }
    }

    private func lookArrow(left: Bool) -> some View {
        Button {
            SFXManager.shared.play(.uiSlide)
            withAnimation(MotionConstants.smooth) { left ? vm.prevLook() : vm.nextLook() }
        } label: {
            Image(left ? "ui-arrow-left" : "ui-arrow-right")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
        }
        .buttonStyle(.forgedIcon(.round, size: 44))
        .accessibilityLabel(left ? "Previous look" : "Next look")
    }

    /// Back: the same painted gold arrow as `HubLogoButton`.
    private func backButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ForgedBackArrow()
        }
        .buttonStyle(.forgedBack)
        .accessibilityLabel("Back")
    }

    /// A step on the rail: gold plate when done or current (a check when done),
    /// iron when ahead.
    private func stepStud(_ i: Int) -> some View {
        let done = i < vm.step
        let current = i == vm.step
        return ZStack {
            ForgedIconPlate(kind: done || current ? .gold : .iron)
            if done {
                Image(decorative: "herald-mark-check")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
            } else {
                Text("\(i + 1)")
                    .font(DarkFantasyTheme.heroRibbonName)
                    .foregroundStyle(current ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.forgedInkIron)
            }
        }
        .frame(width: 30, height: 30)
        .opacity(done || current ? 1 : 0.75)
    }

    // MARK: - Hero stage

    static let stepNames = ["ORIGIN", "CLASS", "NAME"]

    private func heroStage(cardWidth: CGFloat) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Step 1: the look picker sits on the card it changes.
            HStack(spacing: LayoutConstants.spaceSM) {
                if showsLookPicker { lookArrow(left: true) }

                ZStack {
                    forgeCard
                        // A new origin or gender deals a new card; a new look only
                        // cross-fades the portrait inside it.
                        .id("\(vm.selectedOrigin?.rawValue ?? "")-\(vm.selectedGender.rawValue)")
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .offset(x: 36)),
                            removal: .opacity.combined(with: .offset(x: -36))
                        ))
                }
                // The card gives a little under the finger; its frame, which the
                // backdrop reads, stays put.
                .offset(x: raceDrag * 0.28)
                .animation(MotionConstants.spring, value: raceDrag)
                .frame(width: cardWidth, height: (cardWidth * ForgeHeroCard.aspect).rounded())
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { cardFrame = $0 }
                .onDisappear { cardFrame = .zero }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 24)
                        .updating($raceDrag) { value, drag, _ in
                            let move = value.translation
                            guard swipesRace, drag != 0 || abs(move.width) > abs(move.height) else { return }
                            drag = move.width
                        }
                        .onEnded { value in
                            if swipesRace { return endRaceSwipe(value) }
                            guard showsLookPicker, abs(value.translation.width) > 40 else { return }
                            SFXManager.shared.play(.uiSlide)
                            withAnimation(MotionConstants.smooth) {
                                value.translation.width < 0 ? vm.nextLook() : vm.prevLook()
                            }
                        }
                )

                if showsLookPicker { lookArrow(left: false) }
            }

            if showsLookPicker {
                Text("Look \(vm.lookCounter)")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.textOnGold)
                    .padding(.horizontal, LayoutConstants.spaceSM)
                    .padding(.vertical, LayoutConstants.space2XS)
                    .background(Capsule().fill(DarkFantasyTheme.gold))
                    .contentTransition(.numericText())
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var forgeCard: some View {
        let origin = vm.selectedOrigin ?? .human
        return ForgeHeroCard(
            skin: vm.selectedSkin,
            origin: origin,
            gender: vm.selectedGender,
            heroClass: vm.step >= 1 ? vm.selectedClass : nil,
            name: vm.characterName,
            tiles: cardTiles,
            status: cardStatus.text,
            statusColor: cardStatus.color
        )
    }

    /// Origin step: what the origin adds. Class and name steps: what the class adds.
    private var cardTiles: [ForgeCardTile] {
        let bonuses = vm.step == 0 ? vm.originBonuses : vm.classBonuses
        return bonuses.prefix(3).map { bonus in
            ForgeCardTile(
                id: bonus.key,
                value: bonus.value > 0 ? "+\(bonus.value)" : "−\(abs(bonus.value))",
                label: ForgeStat.short(bonus.key),
                color: bonus.value > 0 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger
            )
        }
    }

    private var cardStatus: (text: String, color: Color) {
        switch vm.step {
        case 0:
            return ("Origin bonus", DarkFantasyTheme.gold)
        case 1:
            let difficulty = ForgeClassPanel.difficulty(vm.selectedClass ?? .warrior)
            return (["Easy to play", "Takes practice", "Hard to master"][difficulty - 1], DarkFantasyTheme.gold)
        default:
            return vm.nameAvailability == .available
                ? ("Name sealed", DarkFantasyTheme.success)
                : ("Awaiting a name", DarkFantasyTheme.gold)
        }
    }
}

// MARK: - Shared pieces

/// "Strength +3" chip. Negative values read red.
struct ForgeBonusChip: View {
    let bonus: StatBonus

    var body: some View {
        let positive = bonus.value > 0
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(bonus.label)
                .foregroundStyle(positive ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textDanger)
            Text(positive ? "+\(bonus.value)" : "−\(abs(bonus.value))")
                .fontWeight(.bold)
                .foregroundStyle(positive ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
        }
        .font(DarkFantasyTheme.uiLabel)
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceXS + 2)
        .background(
            Capsule().fill((positive ? DarkFantasyTheme.gold : DarkFantasyTheme.danger).opacity(0.12))
        )
        .overlay(
            Capsule().stroke((positive ? DarkFantasyTheme.gold : DarkFantasyTheme.danger).opacity(0.45), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Selectable tile used for races and classes.
struct ForgeChoiceTile: View {
    let asset: String
    let title: String
    let isSelected: Bool
    let accent: Color
    let height: CGFloat
    let action: () -> Void

    /// The art's square against the plate's height, and the plate's bottom rim
    /// it stands on: about 9 pt climb over the top, inside the row's own gap.
    private static let artScale: CGFloat = 1.06
    private static let artFoot: CGFloat = 5

    var body: some View {
        Button(action: action) {
            // The kit's small forged panel; the chosen one wears the slot's gold
            // corners and the accent's light (2026-12-19, Art: "более кастомно").
            // Icon in the forged tile, the name under it on the open table:
            // inside, five tiles left ~50 pt and "Human" ran into the rim
            // (Art, 2026-12-21: "не влезают названия"). The face or the weapon
            // fills the plate and climbs over its top rim (Art, 2026-12-28:
            // "мелкие и не читабельные"); the chosen one steps forward in full
            // light, the rest stand a little back in the shade, still readable.
            VStack(spacing: LayoutConstants.spaceXS) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .forgedPanel(small: true)
                    .overlay {
                        if isSelected {
                            GeometryReader { geo in
                                ItemSlotCorners(side: geo.size.width, height: geo.size.height)
                            }
                            .allowsHitTesting(false)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        Image(decorative: asset)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: height * Self.artScale, height: height * Self.artScale)
                            .saturation(isSelected ? 1 : 0.8)
                            .colorMultiply(isSelected ? .white : DarkFantasyTheme.forgeTileShade)
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 2, y: 2)
                            .scaleEffect(isSelected ? 1 : 0.88, anchor: .bottom)
                            .padding(.bottom, Self.artFoot)
                            .allowsHitTesting(false)
                    }
                    .contentShape(Rectangle())
                Text(title)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .foregroundStyle(isSelected ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
            }
        }
        .buttonStyle(ItemSlotPressStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Placeholder Extension

extension View {
    func placeholder<Content: View>(
        when shouldShow: Bool,
        alignment: Alignment = .leading,
        @ViewBuilder placeholder: () -> Content
    ) -> some View {
        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}
