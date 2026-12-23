import SwiftUI

// MARK: - Dungeon Shaft View

/// Every dungeon as one way down (2026-12-23, Art: "this screen is awful and
/// templated, make something cool and atmospheric"; canvas "Hexbound —
/// подземелья: спуск"). One painted cross-section of the underworld: the
/// Training Camp under the night sky, each dungeon cut into the rock below the
/// last. Scrolling down is going down; the hero rides beside it in a mine lift.
///
/// Replaced both the card list (`DungeonSelectDetailView`) and the overland
/// map (`DungeonMapView`). The button opens the dungeon's trail map, or its
/// boss room when there is no trail art.
struct DungeonShaftView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var vm: DungeonSelectViewModel?
    /// The level on stage. The scroll writes it, the rail and the dock ride to it.
    @State private var focusId: String?
    @State private var pendulum = ShaftPendulum()
    @State private var rattles: [String: Int] = [:]
    /// The level whose seal is breaking right now.
    @State private var unseal: Unseal?
    @State private var unsealTask: Task<Void, Never>?
    @State private var isEntering = false
    /// Into the dragon's medallion: it fills the screen, then the lair opens.
    @State private var isEnteringLair = false
    @State private var dungeonHint: NPCHint?

    private struct Unseal: Equatable {
        let id: String
        var isBroken = false
    }

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let layout = ShaftLayout(
                size: CGSize(width: outer.size.width, height: outer.size.height + insets.top + insets.bottom),
                topInset: insets.top, bottomInset: insets.bottom
            )
            ZStack(alignment: .top) {
                DarkFantasyTheme.shaftRock
                if let vm {
                    if vm.showsErrorState {
                        ErrorStateView.loadFailed(message: vm.errorMessage) {
                            Task { await vm.loadProgress() }
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        shaft(vm: vm, layout: layout)
                    }
                }
                header(layout: layout)
            }
            .frame(width: layout.size.width, height: layout.size.height)
            .clipped()
            .ignoresSafeArea()
        }
        .background(DarkFantasyTheme.shaftRock.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .tutorialOverlay(steps: [.dungeonEntry])
        .contextualHint(dungeonHint, onCTA: {
            if dungeonHint?.id == "dungeon_low_hp" {
                appState.mainPath.append(AppRoute.hero)
            }
        }, bottomInset: ShaftLayout.dockHeight)
        .task { await open() }
        .onAppear {
            AmbientManager.shared.setZone(.dungeon)
        }
        .onDisappear {
            stopUnseal()
            // Back in the city; a dungeon pushed on top keeps the dungeon sound.
            if appState.mainPath.isEmpty { AmbientManager.shared.setZone(.hub) }
        }
    }

    // MARK: - Opening

    /// Runs on every appearance: the first one, and coming back from a dungeon.
    private func open() async {
        let model = vm ?? DungeonSelectViewModel(appState: appState, cache: cache)
        model.primeFromCache()
        let isFirst = vm == nil
        if isFirst {
            focusId = model.nextDungeonId
            vm = model
        }
        startUnseal(model)
        let landedOn = focusId
        await model.loadProgress()
        guard !Task.isCancelled else { return }
        // Fresher progress may open deeper: ride there, unless the player
        // has already gone somewhere on their own.
        if isFirst, focusId == landedOn, unseal == nil, let next = model.nextDungeonId, next != landedOn {
            withAnimation(.easeInOut(duration: MotionConstants.epic)) { focusId = next }
        }
        startUnseal(model)
        updateDungeonHint()
    }

    private func updateDungeonHint() {
        guard let char = appState.currentCharacter, unseal == nil else { return }
        let quests = appState.cachedTypedQuests ?? cache.cachedDailyQuests()?.quests ?? []
        dungeonHint = ContextualHintProvider.dungeonHint(
            character: char,
            staminaCostPerEntry: Difficulty.easy.staminaCost,
            quests: quests
        )
    }

    // MARK: - The seal breaks

    /// A dungeon was cleared: ride down from it to the next gate and break the
    /// seal there. About 4.5 s; a tap anywhere ends it.
    private func startUnseal(_ vm: DungeonSelectViewModel) {
        guard unseal == nil,
              let id = appState.pendingDungeonUnlocks.last,
              let index = vm.dungeons.firstIndex(where: { $0.id == id }),
              // Not open yet by what we know: wait for the server's answer.
              vm.isUnlocked(vm.dungeons[index])
        else { return }
        appState.pendingDungeonUnlocks.removeAll()
        guard index > 0, !reduceMotion else {
            focusId = id
            return
        }

        focusId = vm.dungeons[index - 1].id
        unseal = Unseal(id: id)
        unsealTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(700))
                SFXManager.shared.play(.chainRattle)
                withAnimation(.easeInOut(duration: 1.7)) { focusId = id }
                try await Task.sleep(for: .milliseconds(1900))
                for _ in 0..<2 {
                    rattles[id, default: 0] += 1
                    SFXManager.shared.play(.chainRattle)
                    HapticManager.light()
                    try await Task.sleep(for: .milliseconds(420))
                }
                unseal?.isBroken = true
                SFXManager.shared.play(.chainBreak)
                SFXManager.shared.play(.dungeonUnlock)
                HapticManager.heavy()
                try await Task.sleep(for: .milliseconds(1150))
                unseal = nil
                updateDungeonHint()
            } catch {
                // Skipped or left: `stopUnseal` has put the level in its final state.
            }
        }
    }

    private func stopUnseal() {
        guard let current = unseal else { return }
        unsealTask?.cancel()
        unsealTask = nil
        focusId = current.id
        unseal = nil
        updateDungeonHint()
    }

    // MARK: - The shaft

    @ViewBuilder
    private func shaft(vm: DungeonSelectViewModel, layout: ShaftLayout) -> some View {
        let focus = vm.dungeons.first { $0.id == focusId } ?? vm.dungeons.first
        let scene = focus.map(DungeonShaftScene.scene(for:))

        ZStack(alignment: .top) {
            levels(vm: vm, layout: layout, focusId: focus?.id)
            ShaftCage(pendulum: pendulum, chainLength: layout.chainLength)
                .frame(width: layout.size.width, alignment: .leading)
                .offset(x: layout.pulley.x - ShaftCage.width / 2, y: layout.pulley.y)
        }
        // Into the gate: the camera leans in while the screen goes dark. A
        // camera move, not a press effect.
        .scaleEffect(isEntering && !reduceMotion ? 1.7 : 1,
                     anchor: UnitPoint(x: 0.5, y: layout.gateY / layout.size.height))
        .overlay { DarkFantasyTheme.bgAbyss.opacity(isEntering ? 1 : 0).allowsHitTesting(false) }

        if let scene, !reduceMotion {
            ShaftMotes(color: scene.light, air: scene.air)
                .frame(height: layout.size.height - layout.dockTotal)
        }

        scrims(layout: layout)

        VStack {
            Spacer(minLength: 0)
            ShaftDepthRail(
                dungeons: vm.dungeons,
                focusId: focus?.id,
                isOpen: { sceneState($0, vm: vm) == .open },
                onPick: { ride(to: $0.id) }
            )
            .layoutPriority(1)
            Spacer(minLength: 0)
        }
        .padding(.top, layout.headerBottom)
        .padding(.bottom, layout.dockTotal)
        .frame(width: layout.size.width, height: layout.size.height, alignment: .trailing)

        if let focus {
            VStack {
                Spacer(minLength: 0)
                dock(focus, vm: vm)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.bottom, max(layout.bottomInset, LayoutConstants.spaceMD))
            }
            .frame(height: layout.size.height)
        }

        lairMedallion(layout: layout)

        if unseal != nil {
            // The ceremony owns the screen; a tap skips to its end.
            DarkFantasyTheme.bgAbyss.opacity(0.001)
                .contentShape(Rectangle())
                .onTapGesture { stopUnseal() }
                .accessibilityLabel("Skip")
                .accessibilityAddTraits(.isButton)
        }
    }

    /// The way to the dragon's lair, over the dock on the left. Not a level:
    /// it is there from the first visit, whatever is open.
    private func lairMedallion(layout: ShaftLayout) -> some View {
        let side = layout.medallionSide
        let isDiving = isEnteringLair && !reduceMotion
        // From its corner to where the dragon's face waits in the lair.
        let rise = layout.size.height * 0.54 - layout.dockTotal - LayoutConstants.spaceMS - side * 0.7
        let slide = layout.size.width / 2 - LayoutConstants.spaceSM - side / 2
        return ZStack(alignment: .bottomLeading) {
            DragonLairMedallion(side: side, isOpening: isEnteringLair) { enterLair() }
                // The camera goes into it; not a press effect.
                .scaleEffect(isDiving ? 7 : 1, anchor: UnitPoint(x: 0.5, y: 0.4))
                .offset(x: isDiving ? slide : 0, y: isDiving ? -rise : 0)
                .padding(.leading, LayoutConstants.spaceSM)
                .padding(.bottom, layout.dockTotal + LayoutConstants.spaceMS)
                .allowsHitTesting(!isEntering && !isEnteringLair)
            DarkFantasyTheme.lairShade.opacity(isEnteringLair ? 1 : 0).allowsHitTesting(false)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .bottomLeading)
    }

    private func levels(vm: DungeonSelectViewModel, layout: ShaftLayout, focusId: String?) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            // Lazy: a dozen full-width paintings, two or three on screen.
            LazyVStack(spacing: 0) {
                ForEach(Array(vm.dungeons.enumerated()), id: \.element.id) { index, dungeon in
                    let state = sceneState(dungeon, vm: vm)
                    let scene = DungeonShaftScene.scene(for: dungeon)
                    ShaftSceneView(
                        scene: scene,
                        state: state,
                        boss: bossAtGate(dungeon, state: state, scene: scene, vm: vm),
                        isNear: dungeon.id == focusId,
                        isSurface: index == 0,
                        overlap: layout.overlap,
                        size: layout.scene,
                        rattle: rattles[dungeon.id] ?? 0,
                        onSeal: { rattle(dungeon) }
                    )
                    // A row is one step down; the painting is taller and the
                    // next one climbs over its foot.
                    .frame(width: layout.size.width, height: layout.pitch, alignment: .top)
                    .background(alignment: .top) {
                        if index == 0 { sky(layout: layout) }
                    }
                    .zIndex(Double(index))
                }
            }
            .scrollTargetLayout()
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { pendulum.scrolled(to: $0) }
        }
        .contentMargins(.top, layout.sceneTop, for: .scrollContent)
        .contentMargins(.bottom, max(0, layout.size.height - layout.sceneTop - layout.pitch), for: .scrollContent)
        // One level per swipe: a flick used to skip past a gate.
        .scrollTargetBehavior(.viewAligned(limitBehavior: .always))
        .scrollPosition(id: $focusId, anchor: .top)
        .scrollDisabled(unseal != nil || isEntering)
        .offset(y: layout.sceneShift)
    }

    /// The night runs on above the camp, under the header and past the bounce.
    private func sky(layout: ShaftLayout) -> some View {
        LinearGradient(colors: [DarkFantasyTheme.shaftNight, DarkFantasyTheme.shaftNightLow],
                       startPoint: .center, endPoint: .bottom)
            .frame(width: layout.size.width, height: 600)
            .offset(y: -599)
            .accessibilityHidden(true)
    }

    private func sceneState(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> ShaftSceneState {
        if let unseal, unseal.id == dungeon.id { return unseal.isBroken ? .breaking : .sealed }
        return vm.isUnlocked(dungeon) ? .open : .sealed
    }

    /// Who stands at the gate: the next fight; nobody once it is cleared; the
    /// last boss, as a shadow, behind a seal.
    private func bossAtGate(_ dungeon: DungeonInfo, state: ShaftSceneState,
                            scene: DungeonShaftScene, vm: DungeonSelectViewModel) -> BossInfo? {
        switch state {
        case .open:
            let defeated = vm.defeatedCount(for: dungeon)
            return dungeon.bosses.indices.contains(defeated) ? dungeon.bosses[defeated] : nil
        case .sealed, .breaking:
            return scene.showsLord ? dungeon.bosses.last : nil
        }
    }

    private func scrims(layout: ShaftLayout) -> some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [DarkFantasyTheme.shaftDock.opacity(0.88), DarkFantasyTheme.shaftDock.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: layout.headerBottom + 24)
            Spacer(minLength: 0)
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.shaftDock.opacity(0), location: 0),
                .init(color: DarkFantasyTheme.shaftDock.opacity(0.8), location: 0.26),
                .init(color: DarkFantasyTheme.shaftDock, location: 0.52),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: layout.dockTotal + 70)
        }
        .frame(height: layout.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Header

    private func header(layout: ShaftLayout) -> some View {
        ZStack {
            Text("Dungeons")
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .subtleShadow()
                .accessibilityAddTraits(.isHeader)
            HStack {
                // On the round plate here, unlike other screens: it is the
                // pulley the lift hangs from.
                Button {
                    SFXManager.shared.play(.uiTap)
                    if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
                } label: {
                    Image("ui-back-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 21)
                }
                .buttonStyle(.forgedIcon(.round, size: ShaftLayout.pulleySide))
                .accessibilityLabel("Go back")

                Spacer()

                if let vm {
                    Button {
                        SFXManager.shared.play(.uiTap)
                        vm.goToShop()
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Image("icon-stamina")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 30, height: 30)
                            Text("\(vm.stamina)/\(vm.maxStamina)")
                                .font(DarkFantasyTheme.shaftLevel)
                                .foregroundStyle(DarkFantasyTheme.shaftLine)
                                .monospacedDigit()
                        }
                        .subtleShadow()
                        .frame(minHeight: LayoutConstants.touchMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stamina, \(vm.stamina) of \(vm.maxStamina)")
                    .accessibilityHint("Opens the shop")
                }
            }
        }
        .frame(height: ShaftLayout.pulleySide)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, layout.headerTop)
    }

    // MARK: - Dock

    private func dock(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> some View {
        let isSealed = sceneState(dungeon, vm: vm) == .sealed
        // Its seal is about to break: "Go to …" would lead right here.
        let isGivingWay = isSealed && unseal?.id == dungeon.id
        let defeated = vm.defeatedCount(for: dungeon)
        let isCleared = !isSealed && defeated >= dungeon.totalBosses

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                Text(dungeon.name)
                    .font(DarkFantasyTheme.shaftName)
                    .foregroundStyle(isSealed ? DarkFantasyTheme.shaftInkSealed : DarkFantasyTheme.shaftInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .subtleShadow()
                Spacer(minLength: 0)
                Text(levelLine(dungeon))
                    .font(DarkFantasyTheme.shaftLevel)
                    .foregroundStyle(DarkFantasyTheme.shaftInkSealed)
                    .fixedSize()
            }
            .accessibilityElement(children: .combine)

            Text(statusLine(dungeon, isSealed: isSealed, isCleared: isCleared, defeated: defeated, vm: vm))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(isSealed ? DarkFantasyTheme.shaftInkSealed : DarkFantasyTheme.shaftLine)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.bottom, LayoutConstants.spaceMS)

            ShaftBossRow(bosses: dungeon.bosses, defeated: defeated, isSealed: isSealed)
                .padding(.bottom, LayoutConstants.spaceMS)

            if isSealed {
                // Never a dead button: it rides to the level that opens this one.
                let open = vm.nextDungeonId.flatMap { id in vm.dungeons.first { $0.id == id } }
                Button("Go to \(open?.name ?? "the surface")") {
                    if let open { ride(to: open.id) }
                }
                .buttonStyle(.ghost)
                .opacity(isGivingWay ? 0 : 1)
                .accessibilityHidden(isGivingWay)
            } else if isCleared {
                Button("Revisit") { enter(dungeon, vm: vm) }
                    .buttonStyle(.secondary)
            } else {
                Button { enter(dungeon, vm: vm) } label: {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Text("Descend")
                        HStack(spacing: LayoutConstants.space2XS) {
                            Image("icon-stamina")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 26, height: 26)
                            Text("\(dungeon.energyCost)")
                        }
                    }
                }
                .buttonStyle(.fight)
                .tutorialAnchor(.dungeonEntry)
                .accessibilityLabel("Descend into \(dungeon.name), \(dungeon.energyCost) stamina")
            }
        }
        .animation(.easeOut(duration: MotionConstants.fast), value: dungeon.id)
        // Not `.disabled`: the plate would flash grey on the way in.
        .allowsHitTesting(!isEntering && !isEnteringLair)
    }

    private func levelLine(_ dungeon: DungeonInfo) -> String {
        dungeon.maxLevel > dungeon.minLevel
            ? "Lv. \(dungeon.minLevel)–\(dungeon.maxLevel)"
            : "Lv. \(dungeon.minLevel)"
    }

    private func statusLine(_ dungeon: DungeonInfo, isSealed: Bool, isCleared: Bool,
                            defeated: Int, vm: DungeonSelectViewModel) -> String {
        if isSealed {
            if unseal?.id == dungeon.id { return "The seal is giving way" }
            guard let index = vm.dungeons.firstIndex(where: { $0.id == dungeon.id }), index > 0 else {
                return "Opens at level \(dungeon.minLevel)"
            }
            guard let lord = vm.dungeons[index - 1].bosses.last?.name else {
                return "Clear \(vm.dungeons[index - 1].name) to break this seal"
            }
            return "\(lord) holds this seal"
        }
        if isCleared {
            return dungeon.id == vm.dungeons.last?.id ? "Cleared. Only the dragon is left" : "Cleared. The way down is open"
        }
        guard dungeon.bosses.indices.contains(defeated) else { return "The way is open" }
        return "\(dungeon.bosses[defeated].name) guards the way"
    }

    // MARK: - Actions

    private func ride(to id: String) {
        guard id != focusId, unseal == nil else { return }
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
        if reduceMotion {
            focusId = id
        } else {
            withAnimation(.easeInOut(duration: MotionConstants.epic * 0.75)) { focusId = id }
        }
    }

    private func rattle(_ dungeon: DungeonInfo) {
        rattles[dungeon.id, default: 0] += 1
        SFXManager.shared.play(.chainRattle)
        HapticManager.light()
    }

    private func enterLair() {
        guard !isEntering, !isEnteringLair, unseal == nil else { return }
        HapticManager.medium()
        SFXManager.shared.play(.dragonBreath)
        withAnimation(.easeIn(duration: MotionConstants.reward)) { isEnteringLair = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(reduceMotion ? MotionConstants.fast : MotionConstants.reward))
            // Dark to dark: the lair opens black, so no slide.
            var cut = Transaction()
            cut.disablesAnimations = true
            withTransaction(cut) { appState.mainPath.append(AppRoute.dragonLair) }
            try? await Task.sleep(for: .milliseconds(600))
            isEnteringLair = false
        }
    }

    private func enter(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) {
        guard !isEntering else { return }
        HapticManager.medium()
        SFXManager.shared.play(.dungeonDoorOpen)
        withAnimation(.easeIn(duration: MotionConstants.fast)) { isEntering = true }
        Task { @MainActor in
            // Just the lean into the gate, then the push (no waiting overlay).
            try? await Task.sleep(for: .milliseconds(230))
            vm.enterDungeon(dungeon)
            // Reset under the pushed screen; also the double-tap guard.
            try? await Task.sleep(for: .milliseconds(600))
            isEntering = false
        }
    }
}

// MARK: - Layout

/// Where things stand on this phone. Drawn for 402 × 874 and scaled by width;
/// a short phone slides the paintings up under the header so the boss still
/// stands above the dock.
private struct ShaftLayout {
    let size: CGSize
    let topInset: CGFloat
    let bottomInset: CGFloat

    static let pulleySide: CGFloat = 48
    /// Name, line, sockets, button.
    static let dockHeight: CGFloat = 186

    var dockTotal: CGFloat { Self.dockHeight + max(bottomInset, LayoutConstants.spaceMD) }

    /// A little wider than the phone: the cavern fills it edge to edge.
    var scene: CGSize {
        let width = size.width * 1.124
        return CGSize(width: width, height: width * DungeonShaftScene.aspect)
    }
    var overlap: CGFloat { scene.height * 0.08 }
    var pitch: CGFloat { scene.height - overlap }

    private var idealTop: CGFloat {
        min(max(topInset - 4, 0), size.height - dockTotal - scene.height * 0.885)
    }
    /// The first painting's top edge; the part above the screen is a shift,
    /// content margins can't be negative.
    var sceneTop: CGFloat { max(0, idealTop) }
    var sceneShift: CGFloat { min(0, idealTop) }

    /// The gate of the level on stage.
    var gateY: CGFloat { idealTop + scene.height * 0.62 }

    var headerTop: CGFloat { max(topInset, LayoutConstants.spaceMD) }
    var headerBottom: CGFloat { headerTop + Self.pulleySide }
    /// Centre of the back button: the lift hangs from it.
    var pulley: CGPoint {
        CGPoint(x: LayoutConstants.screenPadding + Self.pulleySide / 2, y: headerTop + Self.pulleySide / 2)
    }
    /// The cage hangs beside the gate, about a third of the way down.
    var chainLength: CGFloat { max(90, size.height * 0.36 - pulley.y) }

    /// The dragon's medallion hangs between the cage and the dock.
    var medallionSide: CGFloat {
        let cageFoot = pulley.y + chainLength + ShaftCage.height
        let room = size.height - dockTotal - cageFoot
        return max(64, min(96, room - 44))
    }
}
