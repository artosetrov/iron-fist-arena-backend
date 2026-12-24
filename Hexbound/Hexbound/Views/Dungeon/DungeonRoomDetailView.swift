import SwiftUI

/// The dungeon screen: a path of boss medallions across the top and the
/// boss you are about to fight standing full-height in its pit below
/// (`BossPitBackdrop`, canvas board Б1, 2026-12-20). FIGHT plays the intro
/// (`BossIntroOverlay`) and starts the match; the result comes back here as
/// the victory / defeat overlay, and a new boss awakens
/// (`BossAwakeningOverlay`) when the victory closes.
struct DungeonRoomDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.dismiss) private var dismiss
    @State private var vm: DungeonRoomViewModel?

    /// The boss the pre-fight intro is playing for; nil when no intro is up.
    @State private var introBoss: BossInfo?

    /// Navigation depth this screen sits at, to tell a pop from a push.
    @State private var stackDepth: Int?

    // Modal states
    @State private var showDungeonInfo = false
    @State private var selectedBossForDetail: BossInfo? = nil

    // Spec colors — from theme tokens
    private let accentOrange = DarkFantasyTheme.arenaRankGold

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgDungeonGradient
                .ignoresSafeArea()

            // The selected boss's pit fills the screen; the scrim keeps the
            // header and the buttons readable over it.
            if let vm, let boss = vm.selectedBoss, !vm.isLoading, vm.errorMessage == nil {
                let state = vm.bossState(at: vm.selectedBossIndex)
                BossPitBackdrop(dungeonId: vm.dungeon?.id, bossIndex: boss.id,
                                embers: state == .locked ? nil : vm.dungeon?.themeColor)
                    .opacity(state == .locked ? 0.5 : 1)
                    .ignoresSafeArea()
                    .id("pit-\(vm.dungeon?.id ?? "")-\(BossPit.asset(for: vm.dungeon?.id) == nil ? boss.id : 0)")
                    .transition(.opacity)
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.88), location: 0),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.55), location: 0.24),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.05), location: 0.42),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.2), location: 0.62),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 0.86),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.96), location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            if let vm {
                Group {
                if vm.isLoading {
                    HexPulseLoader(.compact)
                } else if vm.errorMessage != nil {
                    ErrorStateView.loadFailed {
                        Task { await vm.loadState() }
                    }
                } else {
                    GeometryReader { geo in
                        // Small phones (SE): a shorter stage floor and no
                        // next-boss teaser, so nothing slides under the bar.
                        let roomy = geo.size.height >= 640
                        VStack(spacing: 0) {
                            // 1. Compact hero widget
                            compactHeroWidget

                            // 2. The dungeon as a path of medallions
                            bossPathSection(vm: vm)

                            // 3. The selected boss on the stage + actions
                            bossStage(vm: vm, roomy: roomy)
                        }
                    }
                    // Under a result card the stage is out of reach: VoiceOver
                    // (and the accessibility hit test) pressed FIGHT of the next
                    // boss through the victory card (QA 2026-12-21, B59).
                    .accessibilityHidden(vm.showVictory || vm.showDefeat || vm.pendingBossUnlock != nil)
                    .allowsHitTesting(!(vm.showVictory || vm.showDefeat))

                    // Victory overlay
                    if vm.showVictory {
                        DungeonVictoryView(vm: vm)
                            .transition(.opacity)
                    }

                    // Defeat overlay
                    if vm.showDefeat {
                        DungeonDefeatView(vm: vm)
                            .transition(.opacity)
                    }

                    // The next boss awakens when the victory closes (canvas
                    // board Б5): its seal breaks, it rises out of the dark.
                    // FIGHT NOW goes straight into its intro.
                    if let boss = vm.pendingBossUnlock {
                        BossAwakeningOverlay(
                            boss: boss,
                            dungeonId: vm.dungeon?.id,
                            dungeonName: vm.dungeon?.name ?? "Dungeon",
                            energyCost: vm.hasActiveRun ? nil : (vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost),
                            onFight: {
                                vm.dismissBossUnlock()
                                startFight(vm: vm, boss: boss)
                            },
                            onLater: { vm.dismissBossUnlock() }
                        )
                        .transition(.opacity)
                        .zIndex(ZLayer.modal)
                    }
                }
                }
                .transaction { $0.animation = nil }
            }

            // Pre-fight intro. Stays up until the battle screen is pushed
            // over it (or the fight could not start), so the dungeon never
            // flashes between the two.
            if let boss = introBoss {
                BossIntroOverlay(boss: boss, stageLabel: introStageLabel(for: boss),
                                 dungeonId: vm?.dungeon?.id,
                                 accent: vm?.dungeon?.themeColor ?? DarkFantasyTheme.bossBorderPurple) {
                    Task {
                        let depth = appState.mainPath.count
                        await vm?.fight()
                        // Pushed: keep the intro up until the battle screen
                        // has slid over it, so the dungeon never flashes.
                        if appState.mainPath.count > depth {
                            try? await Task.sleep(for: .milliseconds(600))
                        }
                        introBoss = nil
                    }
                }
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }

            // Loading overlay when fight is starting (the intro covers it
            // while it is up)
            if let vm, vm.isFighting, introBoss == nil {
                ZStack {
                    DarkFantasyTheme.bgAbyss.opacity(0.55)
                        .ignoresSafeArea()
                    VStack(spacing: LayoutConstants.spaceMD) {
                        HexPulseLoader(.compact)
                            .tint(DarkFantasyTheme.gold)
                            .scaleEffect(1.4)
                        Text("Preparing for battle...")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                    .padding(LayoutConstants.spaceLG)
                    .background(
                        RadialGlowBackground(
                            baseColor: DarkFantasyTheme.bgSecondary,
                            glowColor: DarkFantasyTheme.gold.opacity(0.15),
                            glowIntensity: 0.5,
                            cornerRadius: LayoutConstants.modalRadius
                        )
                    )
                    .innerBorder(cornerRadius: LayoutConstants.modalRadius - 3, inset: 3, color: DarkFantasyTheme.gold.opacity(0.1))
                    .cornerBrackets(color: DarkFantasyTheme.gold.opacity(0.5), length: 18, thickness: 2.0)
                    .compositingGroup()
                    .shadow(color: DarkFantasyTheme.gold.opacity(0.18), radius: 10)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 32, y: 8)
                }
                .transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        // The cinematics own the whole screen: no bar over the intro or the awakening.
        .toolbar(introBoss == nil && vm?.pendingBossUnlock == nil ? .visible : .hidden, for: .navigationBar)
        .animation(MotionConstants.snappy, value: vm?.isFighting)
        .animation(.easeInOut(duration: 0.2), value: introBoss?.id)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                DungeonBarTitle(name: vm?.dungeon?.name, color: accentOrange)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showDungeonInfo = true } label: {
                    Image("icon-map")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.forgedIcon(.round, size: 40))
                .accessibilityLabel("Dungeon info")
            }
            .noGlassPlatter()
        }
        .onAppear {
            if stackDepth == nil { stackDepth = appState.mainPath.count }
            vm?.applyPendingResult()
            AmbientManager.shared.setZone(.dungeon)
        }
        .onDisappear {
            // Popped back onto the dungeon trail map: it keeps the dungeon
            // ambience. Anything else (hub, battle push) as before.
            let count = appState.mainPath.count
            let backOnTrail = count < (stackDepth ?? 0) && count == appState.dungeonTrailDepth
            // Covered by a pushed screen (the fight): that screen sets its own sound.
            let covered = count > (stackDepth ?? 0)
            if !backOnTrail && !covered {
                AmbientManager.shared.setZone(.hub)
            }
        }
        // Safety net: if onAppear doesn't fire reliably when combat view is popped,
        // detect the pop via path count change and apply pending result
        .onChange(of: appState.mainPath.count) { oldCount, newCount in
            if newCount < oldCount {
                // A view was popped — check if we have pending fight result
                vm?.applyPendingResult()
            }
        }
        .task {
            if vm == nil {
                vm = DungeonRoomViewModel(appState: appState, cache: cache)
            }
            await vm?.loadState()
        }
        .sheet(isPresented: $showDungeonInfo) {
            if let dungeon = vm?.dungeon {
                DungeonInfoSheet(dungeon: dungeon, defeatedCount: vm?.defeatedCount ?? 0)
            }
        }
        .navigationDestination(item: $selectedBossForDetail) { boss in
            if let vm {
                let bossIdx = (vm.dungeon?.bosses ?? []).firstIndex(where: { $0.id == boss.id }) ?? 0
                BossDetailSheet(
                    boss: boss,
                    state: vm.bossState(at: bossIdx),
                    bossIndex: bossIdx,
                    stamina: vm.stamina,
                    energyCost: vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost,
                    isFighting: vm.isFighting,
                    onFight: {
                        // Latency pass (2026-10-15): the intro starts on the
                        // tap (it plays over the pop of this screen) and the
                        // run start goes out in parallel (`startFight`).
                        selectedBossForDetail = nil
                        startFight(vm: vm, boss: boss)
                    },
                    onLootTap: { _ in },
                    totalStages: vm.dungeon?.totalBosses ?? 10,
                    runActive: vm.hasActiveRun
                )
            }
        }
    }

    // MARK: - Hero Widget (same as Hub)

    @ViewBuilder
    private var compactHeroWidget: some View {
        if let char = appState.currentCharacter {
            // The Hub's medallion (Art, 2026-12-16) — since #55 every context
            // draws it, and `.dungeon` adds the HUD fade the hub gets from its
            // own HUD. Stamina stays; gold and gems don't matter here.
            UnifiedHeroWidget(
                character: char,
                context: .dungeon,
                showCurrencies: false,
                onTap: { appState.mainPath.append(AppRoute.hero) }
            )
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceSM)
        }
    }

    // MARK: - Boss Path

    @ViewBuilder
    private func bossPathSection(vm: DungeonRoomViewModel) -> some View {
        let bosses = vm.dungeon?.bosses ?? []
        let total = vm.dungeon?.totalBosses ?? bosses.count

        VStack(spacing: LayoutConstants.space2XS) {
            BossPathRow(
                bosses: bosses,
                state: { vm.bossState(at: $0) },
                selectedIndex: vm.selectedBossIndex
            ) { index in
                guard index != vm.selectedBossIndex else { return }
                HapticManager.selection()
                SFXManager.shared.play(.uiTap)
                vm.selectBoss(at: index)
            }

            ForgedTag(text: vm.isDungeonComplete
                      ? "ALL \(total) CLEARED"
                      : "STAGE \(min(vm.defeatedCount + 1, total)) OF \(total)",
                      ink: vm.isDungeonComplete ? DarkFantasyTheme.textStatusGood : DarkFantasyTheme.gold)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Boss Stage

    @ViewBuilder
    private func bossStage(vm: DungeonRoomViewModel, roomy: Bool) -> some View {
        if let boss = vm.selectedBoss {
            let index = vm.selectedBossIndex
            let state = vm.bossState(at: index)

            VStack(spacing: 0) {
                // The boss, full height, in a pool of light
                ZStack(alignment: .topLeading) {
                    BossStageArt(boss: boss, style: BossArtStyle(state), light: vm.dungeon?.themeColor ?? DarkFantasyTheme.gold)
                        .bossIdle(amplitude: state == .locked ? 0 : 3)
                        .id(boss.id)
                        .transition(.opacity)

                    stageBadge(boss: boss, state: state)
                        .padding(.leading, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.spaceSM)
                }
                .frame(maxWidth: .infinity, minHeight: roomy ? 150 : 100, maxHeight: .infinity)
                .clipped()
                .contentShape(Rectangle())
                .onTapGesture {
                    guard state != .locked else { return }
                    selectedBossForDetail = boss
                }
                .accessibilityAddTraits(state != .locked ? .isButton : [])
                .accessibilityHint(state != .locked ? Text("Opens the dossier") : Text(""))
                .animation(.easeInOut(duration: 0.25), value: boss.id)

                // Name + hook line
                VStack(spacing: LayoutConstants.space2XS) {
                    Text(state == .locked ? "???" : boss.name)
                        .font(DarkFantasyTheme.cinematicTitle)
                        .tracking(0.5)
                        .foregroundStyle(stageNameColor(state))
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                    Text(stageSubline(vm: vm, boss: boss, index: index, state: state))
                        .font(state == .current ? DarkFantasyTheme.body.italic() : DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, LayoutConstants.screenPadding)

                if state == .current {
                    statChips(boss: boss)
                        .padding(.top, LayoutConstants.spaceMS)
                }

                actionRow(vm: vm, boss: boss, state: state)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.top, LayoutConstants.spaceMS)

                if roomy {
                    nextTeaser(vm: vm)
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.spaceMS)
                }
            }
            .padding(.bottom, LayoutConstants.spaceMD)
        }
    }

    private func stageNameColor(_ state: BossState) -> Color {
        switch state {
        case .current: return DarkFantasyTheme.goldBright
        case .defeated: return DarkFantasyTheme.textSecondary
        case .locked: return DarkFantasyTheme.textTertiary
        }
    }

    private func stageSubline(vm: DungeonRoomViewModel, boss: BossInfo, index: Int, state: BossState) -> String {
        switch state {
        case .current:
            return boss.hookLine.isEmpty
                ? "Lv \(boss.level) · \(boss.hp) HP"
                : "\u{201C}\(boss.hookLine)\u{201D}"
        case .defeated:
            return "Defeated · Lv \(boss.level)"
        case .locked:
            if let previous = vm.dungeon?.bosses[safe: index - 1] {
                return vm.bossState(at: index - 1) == .locked
                    ? "Stage \(index + 1) · Locked"
                    : "Beat \(previous.name) to reveal"
            }
            return "Stage \(index + 1) · Locked"
        }
    }

    @ViewBuilder
    private func stageBadge(boss: BossInfo, state: BossState) -> some View {
        switch state {
        case .current:
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("\(boss.level)")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.textOnGold)
                    .frame(width: 46, height: 46)
                    .background(Image("hero-level-seal").resizable().scaledToFit())
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                    .accessibilityLabel(Text("Level \(boss.level)"))
                Text(boss.isRealBoss ? "BOSS" : "SPARRING")
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(2)
                    .foregroundStyle(ForgedPlateFamily.crimson.ink)
                    .shadow(color: ForgedPlateFamily.crimson.inkShadow, radius: 0, y: 1)
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .frame(height: 30)
                    .background(ForgedPlate(family: .crimson))
                    .fixedSize()
            }
        case .defeated:
            ForgedTag(text: "Defeated", icon: "slot-seal-claimed", ink: DarkFantasyTheme.textStatusGood, height: 30)
        case .locked:
            ForgedTag(text: "Locked", icon: "icon-padlock", ink: DarkFantasyTheme.textSecondary, height: 30)
        }
    }

    // MARK: Stat chips

    private func statChips(boss: BossInfo) -> some View {
        // The gold, then the boss's own item; a boss without one shows the gear.
        let drops = Array(boss.loot.prefix(1)) + [boss.trophies.first ?? boss.randomGear].compactMap { $0 }

        return HStack(spacing: LayoutConstants.spaceSM) {
            ForgedTag(text: "\(boss.hp) HP", ink: DarkFantasyTheme.diceSheetHitText, height: 30)
                .accessibilityLabel(Text("\(boss.hp) HP"))
            ForEach(drops) { loot in
                ForgedTag(text: loot.chanceText ?? loot.detail,
                          icon: loot.resolvedImageKey,
                          ink: loot.rarity == .common ? DarkFantasyTheme.goldBright : DarkFantasyTheme.rarityColor(for: loot.rarity),
                          height: 30)
                    .accessibilityLabel(Text("Drops \(loot.name), \(loot.detail)"))
            }
        }
    }

    // MARK: Actions

    @ViewBuilder
    private func actionRow(vm: DungeonRoomViewModel, boss: BossInfo, state: BossState) -> some View {
        let cost = vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost
        switch state {
        case .current:
            HStack(spacing: LayoutConstants.spaceSM) {
                Button {
                    startFight(vm: vm, boss: boss)
                } label: {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Text(boss.isRealBoss ? "FIGHT BOSS" : "FIGHT")
                        // Energy is paid when a run opens; inside a run the
                        // next fight is free, so the cost only shows when due.
                        if !vm.hasActiveRun {
                            HStack(spacing: LayoutConstants.space2XS) {
                                Image("icon-stamina")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                                Text("\(cost)")
                            }
                            .opacity(vm.stamina >= cost ? 1 : 0.6)
                        }
                    }
                }
                .buttonStyle(.primary)
                .disabled(vm.isFighting || introBoss != nil)
                .accessibilityLabel(Text(vm.hasActiveRun
                                         ? "Fight \(boss.name)"
                                         : "Fight \(boss.name), costs \(cost) energy"))

                Button {
                    selectedBossForDetail = boss
                } label: {
                    Image("hud-quests")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                }
                .buttonStyle(.secondary)
                .frame(width: LayoutConstants.buttonHeightLG)
                .accessibilityLabel(Text("\(boss.name) dossier"))
            }
        case .defeated:
            Button {
                selectedBossForDetail = boss
            } label: {
                Text("Open Dossier")
            }
            .buttonStyle(.secondary)
        case .locked:
            EmptyView()
        }
    }

    // MARK: Next boss teaser

    @ViewBuilder
    private func nextTeaser(vm: DungeonRoomViewModel) -> some View {
        let bosses = vm.dungeon?.bosses ?? []
        let nextIndex = vm.currentBossIndex + 1
        if !vm.isDungeonComplete,
           vm.selectedBossIndex == vm.currentBossIndex,
           nextIndex < bosses.count,
           let current = vm.currentBoss {
            HStack(spacing: LayoutConstants.spaceMS) {
                // The next boss sleeps under its seal until this one falls.
                ZStack {
                    BossArtImage(boss: bosses[nextIndex], kind: .full, style: .silhouette)
                        .frame(width: 44, height: 44)
                    Image("rush2-map-seal")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 26, height: 26)
                        .offset(x: 12, y: 12)
                }
                .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 0) {
                    Text("NEXT · STAGE \(nextIndex + 1)")
                        .font(DarkFantasyTheme.diceRibbon)
                        .tracking(1.5)
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Beat \(current.name) to break its seal")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceSM + 2)
            .background(ForgedPanel(small: true))
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Fight flow

    /// FIGHT from the stage, the dossier or the victory screen: energy check,
    /// select the boss, start the run in the background, play the intro.
    /// The intro's end calls `vm.fight()`.
    private func startFight(vm: DungeonRoomViewModel, boss: BossInfo) {
        guard introBoss == nil, !vm.isFighting else { return }
        // The server refuses a fight under 30% HP. Soft client check (HP may
        // lag a regen tick) so the player gets a potion, not a dead intro.
        if let char = appState.currentCharacter,
           char.currentHp < Int((Double(char.maxHp) * 0.3).rounded(.up)) {
            HapticManager.error()
            appState.showToast(
                "Not enough health",
                subtitle: "Heal to 30% HP to fight",
                type: .error,
                actionLabel: "Use potion"
            ) {
                Task { await useHealthPotion() }
            }
            return
        }
        let cost = vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost
        guard vm.hasActiveRun || vm.stamina >= cost else {
            HapticManager.error()
            CharacterService.showOutOfStamina(
                appState: appState,
                refillGemCost: cache.gameConfig?.staminaRefillGems
            )
            return
        }
        if let index = vm.dungeon?.bosses.firstIndex(where: { $0.id == boss.id }) {
            vm.selectBoss(at: index)
        }
        guard vm.canFightSelectedBoss else { return }
        vm.prewarmRunIfNeeded()
        introBoss = boss
    }

    private func introStageLabel(for boss: BossInfo) -> String {
        let name = vm?.dungeon?.name.uppercased() ?? "DUNGEON"
        return "\(name) · STAGE \(boss.id)"
    }

    // MARK: - Potion Usage

    private func useHealthPotion() async {
        // Straight from the tutorial into a dungeon the bag isn't loaded yet;
        // "Use potion" silently did nothing (QA 2026-12-16). Load it first.
        if appState.cachedInventory == nil {
            _ = await InventoryService(appState: appState).loadInventory()
        }
        guard var items = appState.cachedInventory else {
            appState.showToast("Couldn't open your bag", subtitle: "Check connection and try again", type: .error)
            return
        }
        guard let potion = items.first(where: { $0.consumableType?.contains("health_potion") == true }) else {
            appState.showToast("No health potions available", type: .error)
            return
        }

        // Optimistic UI — update cache + HP immediately
        let previousItems = items
        let previousHp = appState.currentCharacter?.currentHp ?? 0
        let maxHp = appState.currentCharacter?.maxHp ?? 1

        if let qty = potion.quantity, qty > 1 {
            items = items.map { existing in
                guard existing.id == potion.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            items.removeAll { $0.id == potion.id }
        }
        appState.cachedInventory = items

        let estimatedHeal = max(Int(Double(maxHp) * 0.3), 50)
        let newHp = min(previousHp + estimatedHeal, maxHp)
        appState.currentCharacter?.currentHp = newHp

        HapticManager.success()
        // No success toast — haptic provides feedback

        // Fire API in background
        let potionId = potion.id
        let consumableType = potion.consumableType
        let service = InventoryService(appState: appState)
        Task {
            let success = await service.useItem(inventoryId: potionId, consumableType: consumableType)
            if !success {
                await MainActor.run {
                    appState.cachedInventory = previousItems
                    appState.currentCharacter?.currentHp = previousHp
                    appState.showToast("Failed to use potion", type: .error)
                }
            }
        }
    }

    private func useStaminaPotion() async {
        // Straight from the tutorial into a dungeon the bag isn't loaded yet;
        // "Use potion" silently did nothing (QA 2026-12-16). Load it first.
        if appState.cachedInventory == nil {
            _ = await InventoryService(appState: appState).loadInventory()
        }
        guard var items = appState.cachedInventory else {
            appState.showToast("Couldn't open your bag", subtitle: "Check connection and try again", type: .error)
            return
        }
        guard let potion = items.first(where: { $0.consumableType?.contains("stamina_potion") == true }) else {
            appState.showToast("No stamina potions available", type: .error)
            return
        }

        // Optimistic UI — update cache + stamina immediately
        let previousItems = items
        let previousStamina = appState.currentCharacter?.currentStamina ?? 0

        if let qty = potion.quantity, qty > 1 {
            items = items.map { existing in
                guard existing.id == potion.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            items.removeAll { $0.id == potion.id }
        }
        appState.cachedInventory = items

        let maxStamina = appState.currentCharacter?.maxStamina ?? 100
        let estimatedRestore = max(Int(Double(maxStamina) * 0.3), 20)
        let newStamina = min(previousStamina + estimatedRestore, maxStamina)
        appState.currentCharacter?.currentStamina = newStamina

        HapticManager.success()
        // No success toast — haptic provides feedback

        // Fire API in background
        let potionId = potion.id
        let consumableType = potion.consumableType
        let service = InventoryService(appState: appState)
        Task {
            let success = await service.useItem(inventoryId: potionId, consumableType: consumableType)
            if !success {
                await MainActor.run {
                    appState.cachedInventory = previousItems
                    appState.currentCharacter?.currentStamina = previousStamina
                    appState.showToast("Failed to use potion", type: .error)
                }
            }
        }
    }
}

/// The dungeon's name in the navigation bar. The bar measures the title once, on
/// the placeholder, and keeps that width: a long name was cut ("TRAININ", B41) or
/// slid under the back arrow ("Desecrated Catacombs", QA 2026-12-24). So the room
/// is taken at once, for the longest name there is.
struct DungeonBarTitle: View {
    let name: String?
    let color: Color

    var body: some View {
        ZStack {
            title("Desecrated Catacombs").hidden()
            title(name ?? "")
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name ?? "Dungeon")
        .accessibilityAddTraits(.isHeader)
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.section)
            .foregroundStyle(color)
            .tracking(0.5)
            .lineLimit(1)
    }
}
