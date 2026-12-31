import SwiftUI

// MARK: - A dungeon as a living world

/// The whole run through a dungeon on one screen: the painted land with ten
/// places on it, the way from one to the next, and every boss's own room.
///
/// The picture and the order of events are the world's script (`LivingStage`).
/// Here are the words, the buttons and everything that counts, on the same
/// `DungeonRoomViewModel` as the old screens: energy, health, progress, rewards.
///
/// **The fight is on the dice table, as in the arena** (Art, 2026-12-24). The
/// world gives what is around it: the boss bursts in, then FIGHT; back from the
/// table he burns to ash in his room, the reward is taken over it, the next way
/// is born and the hero walks on.
struct LivingDungeonView: View {
    let dungeonId: String
    /// The world cannot run here: the old screens take over.
    let onBroken: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var vm: DungeonRoomViewModel?
    @State private var stage: LivingStage
    /// Navigation depth of this screen, to tell a pop from a push.
    @State private var depth: Int?
    @State private var isCovered = false
    /// FIGHT was pressed and the table is being laid.
    @State private var isLaying = false
    /// The server is slow: say so.
    @State private var showsWait = false
    /// The table lies over this screen: the next appearance brings a result.
    @State private var isAtTable = false
    @State private var showsDefeat = false
    @State private var showsPage = false
    @State private var showsWake = false
    /// A page just picked up, being read.
    @State private var page: DungeonFindResponse.Page?
    @State private var dossier: BossInfo?
    /// The Book, open at a boss's page.
    @State private var bookLink: LoreLink?
    /// A boss's drop, its card open over the room.
    @State private var openDrop: OpenDrop?
    /// The dungeon is waking: the count goes back to nothing, and the scene shows it.
    @State private var isRising = false

    init(dungeonId: String, onBroken: @escaping () -> Void) {
        self.dungeonId = dungeonId
        self.onBroken = onBroken
        _stage = State(initialValue: LivingStage(dungeonId: dungeonId))
    }

    /// Music and effects as the player has set them; zero when muted.
    private var sliders: [Float] {
        let settings = SettingsManager.shared
        return settings.isMuted ? [0, 0] : [settings.bgmVolume, settings.sfxVolume]
    }

    // Cut into steps of a few modifiers: as one expression the wiring is too much
    // for the type checker (CI and Xcode 26, 2026-12-24).
    var body: some View {
        listening
            .onChange(of: vm?.slainPlaces) { _, _ in catchUp() }
            .onChange(of: vm?.picksBoss) { _, _ in catchUp() }
            .onChange(of: vm?.finds) { _, finds in if let finds { stage.hide(finds) } }
            .onChange(of: stage.pick) { _, pick in if let pick { pickUp(pick.place) } }
            .onChange(of: vm?.showDefeat) { _, isShown in if isShown == false { tryAgain() } }
            .onChange(of: sliders) { _, _ in applyVolumes() }
    }

    /// What the world tells.
    private var listening: some View {
        present
            .onChange(of: stage.screen) { _, screen in entered(screen) }
            .onChange(of: stage.strikes) { _, _ in layTable() }
            .onChange(of: stage.endings) { _, _ in vm?.celebrateClear() }
            .onChange(of: stage.isBroken) { _, isBroken in if isBroken { brokeDown() } }
    }

    /// Being on screen, under another one, or gone.
    private var present: some View {
        pages
            .task { await open() }
            .onAppear { appeared() }
            .onDisappear { disappeared() }
            // `onAppear` is not certain when a pushed screen is popped without a slide.
            .onChange(of: appState.mainPath.count) { old, new in
                if new < old, new == depth { appeared() }
            }
            .onChange(of: scenePhase) { _, phase in stage.isAwake = phase == .active && !isCovered }
    }

    /// The other screens this one opens.
    private var pages: some View {
        picture
            .background(DarkFantasyTheme.livingDark.ignoresSafeArea())
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showsPage) {
                if let dungeon = vm?.dungeon {
                    DungeonInfoSheet(dungeon: dungeon, defeatedCount: vm?.defeatedCount ?? 0,
                                 slainPlaces: vm?.picksBoss == true ? vm?.slainPlaces : nil)
                }
            }
            .navigationDestination(item: $dossier) { boss in
                if let vm { dossierPage(boss, vm: vm) }
            }
            .dropCard($openDrop)
            .fullScreenCover(item: $bookLink, onDismiss: closedBook) { link in
                LoreLibraryView(opening: link.id).environment(appState)
            }
    }

    private var picture: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            ZStack {
                DarkFantasyTheme.livingDark
                LivingStageView(stage: stage)
                    .accessibilityHidden(true)
                panels(insets: insets)
                reward
                wakeSheet(insets: insets)
                if let page {
                    LivingPage(page: page) { withAnimation(.easeOut(duration: MotionConstants.normal)) { self.page = nil } }
                        .transition(.opacity)
                        .zIndex(ZLayer.modal)
                }
            }
            .frame(width: outer.size.width, height: outer.size.height + insets.top + insets.bottom)
            .clipped()
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private func panels(insets: EdgeInsets) -> some View {
        if let vm, let dungeon = vm.dungeon, let story = stage.story {
            LivingPanels(
                stage: stage, vm: vm, dungeon: dungeon, story: story, top: insets.top, bottom: insets.bottom,
                showsWait: showsWait,
                onLeave: leave,
                onFight: { fight(vm) },
                onPage: { showsPage = true },
                onDossier: { dossier = $0 },
                onItem: { loot, boss in
                    HapticManager.light()
                    withAnimation(MotionConstants.snappy) { openDrop = OpenDrop(loot: loot, boss: boss) }
                },
                onBook: { openBook($0, of: dungeon) },
                onOnward: { walkOn(vm) },
                onWake: askToWake
            )
        }
    }

    // MARK: - Opening and leaving

    private func open() async {
        guard vm == nil else { return }
        let model = DungeonRoomViewModel(appState: appState, cache: cache)
        model.opensTableInTheDark = true
        vm = model
        applyVolumes()
        // The list and the progress come from the cache at once, the server's answer later.
        async let fresh: Void = model.loadState()
        while model.dungeon == nil, model.errorMessage == nil, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(30))
        }
        guard let dungeon = model.dungeon, !Task.isCancelled else {
            stage.close()
            onBroken()
            return
        }
        let isFirst = !LivingWorlds.hasSeenFilm(dungeonId)
        await stage.open(.init(
            dungeonId: dungeonId, slain: min(model.defeatedCount, dungeon.totalBosses),
            free: model.picksBoss ? model.slainPlaces.sorted() : nil, isStill: reduceMotion,
            showsFilm: isFirst, line: WorldMap.lore[dungeonId] ?? dungeon.description,
            figurine: appState.currentCharacter?.figurineAsset ?? Character.plainFigurine,
            finds: model.finds
        ))
        await fresh
        wakeByItself()
    }

    private func appeared() {
        if depth == nil { depth = appState.mainPath.count }
        // Built again under the table: it is not on screen and must not hush the fight.
        // When the table goes, the change of the path brings us here once more.
        guard appState.mainPath.count <= (depth ?? 0) else { return }
        isCovered = false
        appState.isLivingDungeonOpen = true
        ArtMemory.dungeonDidOpen()
        AudioManager.shared.duckBGM(for: .world)
        AmbientManager.shared.setZone(nil)
        stage.isAwake = scenePhase != .background
        if isAtTable { returnFromTable() }
    }

    private func disappeared() {
        // Covered by the table or another page of the path, by the dossier, the Book or
        // an item's tale (they are not on the path), or popped off the stack.
        isCovered = appState.mainPath.count > (depth ?? 0) || dossier != nil || bookLink != nil || openDrop != nil
        stage.isAwake = false
        stopSound()
        guard !isCovered else { return }
        appState.isLivingDungeonOpen = false
        ArtMemory.dungeonDidClose()
        stage.close()
        AmbientManager.shared.setZone(appState.mainPath.isEmpty ? .hub : .dungeon)
    }

    private func stopSound() { AudioManager.shared.restoreBGM(for: .world) }

    #if DEBUG
    private func giveToPreview() {
        LivingPreviewView.wakeSheet = { askToWake() }
        LivingPreviewView.wakeNow = { if let vm { wake(.gems, vm) } }
    }
    #endif

    private func applyVolumes() { stage.setVolumes(music: sliders[0], effects: sliders[1]) }

    private func brokeDown() {
        stopSound()
        onBroken()
    }

    private func leave() {
        SFXManager.shared.play(.uiTap)
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
    }

    private func entered(_ screen: LivingStage.Screen) {
        switch screen {
        case .map:
            LivingWorlds.setFilmSeen(dungeonId)
            LivingPacks.shared.fetchAhead(WorldMap.sorted(cache.dungeonList), progress: cache.dungeonProgress)
            // The answer may have come while the art was still being unpacked.
            if let vm { stage.hide(vm.finds) }
            catchUp()
            wakeByItself()
            #if DEBUG
            giveToPreview()
            #endif
        case .meet: HapticManager.heavy()
        case .loot, .won:
            HapticManager.victory()
            #if DEBUG
            if let vm, LivingPreviewView.dungeonId != nil { LivingPreviewView.onward = { walkOn(vm) } }
            #endif
        default: break
        }
    }

    /// The server's answer came later than the picture, and another phone has gone
    /// further. A win of this screen walks on by itself.
    private func catchUp() {
        guard let vm, !vm.showVictory, !isRising, case .map = stage.screen else { return }
        // The script does nothing when it knows them already.
        stage.jump(to: min(vm.defeatedCount, vm.dungeon?.totalBosses ?? 10), free: vm.picksBoss ? vm.slainPlaces.sorted() : nil)
    }

    // MARK: - Walking it again

    /// Slept through midnight: they stand up in front of the player, for nothing.
    /// On a free lap the slain do, whoever is left.
    private func wakeByItself() {
        guard let vm, case .map = stage.screen, vm.lap?.wakesFreely() == true else { return }
        wake(.free, vm)
    }

    private func askToWake() {
        guard let vm else { return }
        SFXManager.shared.play(.uiTap)
        if vm.lap?.wakesFreely() == true { return wake(.free, vm) }
        withAnimation(.easeOut(duration: MotionConstants.normal)) { showsWake = true }
    }

    private func wake(_ pay: DungeonWakePay, _ vm: DungeonRoomViewModel) {
        guard !vm.isWaking else { return }
        // The scene counts them up again; until it starts nothing may jump there.
        isRising = true
        Task { @MainActor in
            if await vm.wake(pay) {
                if pay != .free { SFXManager.shared.play(.uiPurchase) }
                showsWake = false
                HapticManager.heavy()
                stage.wake()
            }
            isRising = false
        }
    }

    @ViewBuilder
    private func wakeSheet(insets: EdgeInsets) -> some View {
        if showsWake, let vm {
            LivingWakeSheet(vm: vm, onWake: { wake($0, vm) }) {
                withAnimation(.easeOut(duration: MotionConstants.normal)) { showsWake = false }
            }
            .padding(.top, insets.top)
            .padding(.bottom, insets.bottom)
            .background(DarkFantasyTheme.livingDark.opacity(DarkFantasyTheme.opacityDense))
            .transition(.opacity)
            .zIndex(ZLayer.modal)
        }
    }

    // MARK: - Hidden things

    private func pickUp(_ place: Int) {
        guard let vm else { return }
        HapticManager.light()
        Task { @MainActor in
            guard let found = await vm.pickUp(at: place) else { return }
            if let words = found.page {
                withAnimation(.easeOut(duration: MotionConstants.normal)) { page = words }
            } else if found.found.gems > 0 {
                appState.showToast(tr("+\(found.found.gems) gems", "+\(found.found.gems) камней"), subtitle: tr("A crystal. It did not grow here.", "Кристалл. Он вырос не здесь."), type: .reward)
            } else if found.found.gold > 0 {
                appState.showToast(tr("+\(found.found.gold) gold", "+\(found.found.gold) золота"), subtitle: found.kind == "coins" ? tr("Somebody left in a hurry.", "Кто-то уходил в спешке.") : tr("Its owner will not come back for it.", "Хозяин за ним не вернётся."), type: .reward)
            }
        }
    }

    // MARK: - The fight

    /// FIGHT from his room or his dossier: health and energy, then he comes at
    /// the camera while the run opens on the server.
    private func fight(_ vm: DungeonRoomViewModel) {
        guard !isLaying, !vm.isFighting, case .meet(let place) = stage.screen else { return }
        guard vm.isFit() else { return }
        vm.selectBoss(at: place - 1)
        guard vm.canFightSelectedBoss else { return }
        isLaying = true
        HapticManager.heavy()
        vm.prewarmRunIfNeeded()
        stage.strike()
    }

    /// It is dark and only his eyes are left: open the table over it.
    private func layTable() {
        guard let vm else { return }
        Task { @MainActor in
            let patience = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                if !Task.isCancelled { withAnimation(.easeOut(duration: MotionConstants.normal)) { showsWait = true } }
            }
            let count = appState.mainPath.count
            await vm.fight()
            patience.cancel()
            showsWait = false
            isLaying = false
            if appState.mainPath.count > count {
                isAtTable = true
            } else if !vm.showVictory, !vm.showDefeat {
                // It could not be laid; the model has said why.
                stage.stay()
            } else {
                returnFromTable()
            }
        }
    }

    private func returnFromTable() {
        guard let vm else { return }
        isAtTable = false
        vm.applyPendingResult()
        if vm.showVictory {
            stage.fell(LivingLoot.things(in: vm.victoryRoom))
        } else if vm.showDefeat {
            stage.lost()
            Task { @MainActor in
                // He is seen first, then the bad news.
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 700))
                if vm.showDefeat { withAnimation(.easeOut(duration: MotionConstants.normal)) { showsDefeat = true } }
            }
        } else {
            stage.stay()
        }
    }

    /// The defeat card is closed: he stands there still.
    private func tryAgain() {
        guard showsDefeat else { return }
        showsDefeat = false
        stage.stay()
    }

    // MARK: - After it

    @ViewBuilder
    private var reward: some View {
        if let vm {
            if vm.showVictory, case .won = stage.screen {
                DungeonVictoryView(vm: vm, onward: .init(
                    title: (vm.isDungeonComplete ? stage.story?.last : stage.story?.deeper) ?? tr("Continue", "Дальше"),
                    action: { walkOn(vm) }
                ))
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
            if showsDefeat, vm.showDefeat {
                DungeonDefeatView(vm: vm)
                    .transition(.opacity)
                    .zIndex(ZLayer.modal)
            }
        }
    }

    private func walkOn(_ vm: DungeonRoomViewModel) {
        vm.closeVictoryInWorld()
        stage.deeper()
    }

    // MARK: - The Book

    /// The world sleeps under the Book: a full-screen cover does not always tell us
    /// that this screen went out of sight.
    private func openBook(_ boss: BossInfo, of dungeon: DungeonInfo) {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        bookLink = boss.askBook(in: dungeon)
        isCovered = true
        stage.isAwake = false
        stopSound()
    }

    private func closedBook() {
        // A seal in the Book has led the hero elsewhere: this screen is gone.
        guard appState.mainPath.count == depth else { return }
        appeared()
    }

    // MARK: - Dossier

    private func dossierPage(_ boss: BossInfo, vm: DungeonRoomViewModel) -> some View {
        let index = (vm.dungeon?.bosses ?? []).firstIndex { $0.id == boss.id } ?? 0
        return BossDetailSheet(
            boss: boss,
            state: vm.bossState(at: index),
            bossIndex: index,
            stamina: vm.stamina,
            energyCost: vm.fightCost > 0 ? vm.fightCost : (vm.dungeon?.energyCost ?? DungeonInfo.defaultRunCost),
            isFighting: vm.isFighting,
            onFight: {
                dossier = nil
                Task { @MainActor in
                    // The page slides away first: he should be seen coming.
                    try? await Task.sleep(for: .milliseconds(420))
                    fight(vm)
                }
            },
            onLootTap: { _ in },
            totalStages: vm.dungeon?.totalBosses ?? 10,
            runActive: vm.fightCost == 0
        )
    }
}
