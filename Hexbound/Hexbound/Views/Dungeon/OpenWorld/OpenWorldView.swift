import SwiftUI

// MARK: - The open world

/// Everything outside the city wall (2026-12-23, Art: "the scroll from dungeon
/// to dungeon is boring; I want a real map, several screens, left, right, up
/// and down: mountains, a volcano, a glacier, rivers, and the dragon hiding in
/// the far corner"; canvas "Hexbound — открытый мир"). The second half of the
/// hub: every dungeon stands on its own land, and between them there is room
/// for events and mini-games.
///
/// Replaced the dungeon shaft. The painting is drawn by `WorldRenderer`, the
/// panning is a system scroll view (`WorldStageController`), what stands where
/// is `WorldMap`.
struct OpenWorldView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var vm: DungeonSelectViewModel?
    @State private var stage = WorldStage()
    /// The map of the whole world, over the land and under the header and the circles.
    @State private var atlas = AtlasStage()
    /// Whose card is up.
    @State private var selection: Selection?
    /// The last card shown, so it doesn't go blank on its way down.
    @State private var shownCard: Selection?
    /// A boss tapped in the row; nil = the next one.
    @State private var shownBoss: Int?
    /// Counts the cards shown: the figure jumps out every time.
    @State private var cardTurn = 0
    /// The screen's measures, for the camera.
    @State private var measured: WorldLayout?
    /// The land whose mist is lifting right now.
    @State private var opening: String?
    @State private var ceremony: Task<Void, Never>?
    @State private var arrival: Task<Void, Never>?
    @State private var hasArrived = false
    /// Into a gate or the dragon's mouth: the colour the screen goes dark in.
    @State private var darkness: Color?
    @State private var dungeonHint: NPCHint?
    /// The dungeon whose loot list is open.
    @State private var lootOf: DungeonInfo?
    /// A boss's drop, its card open over the map.
    @State private var openDrop: OpenDrop?
    /// The Book, opened at the entry of the spot on the card.
    @State private var bookLink: LoreLink?
    /// A spot's own business, open over the map: see `WorldDeed`.
    @State private var deed: WorldDeed?
    /// The spot whose go the server is opening: its button waits.
    @State private var deedOpening: String?
    /// The notch picked at a place, when it is not the highest open one.
    @State private var notches: [String: Int] = [:]
    /// What the server paid at the deed that has just closed, on its way to the hero's header.
    @State private var haul: WorldDeedPay?
    /// Whoever was poked on the land last, and what is said about him (`WorldFolk`).
    @State private var meeting: WorldMeeting?
    @State private var isJournalOpen = false
    @State private var met = WorldFolkMet.all
    /// Nothing lies over the map: only then does a card bring its music.
    @State private var isOnScreen = false

    private enum Selection: Equatable {
        case dungeon(String), landmark(String), spot(WorldSpot), dragon

        static func == (a: Selection, b: Selection) -> Bool { a.key == b.key }

        /// How its figure stands on the card.
        var shape: WorldFigureShape {
            switch self {
            case .dungeon, .landmark: return .boss
            case .spot: return .object
            case .dragon: return .dragon
            }
        }

        var key: String {
            switch self {
            case .dungeon(let id): return id
            case .landmark(let id): return id
            case .spot(let spot): return "spot-" + spot.id
            case .dragon: return WorldMap.dragonId
            }
        }
    }

    /// The flight over the whole world plays once per launch.
    @MainActor private static var hasSeenWorld = false

    /// Where a deed's spoils fly from when the spot's card is down: the middle of
    /// the land. With the card up it is the figure on it (`WorldCardMetrics.figureAnchor`).
    private static let deedGround = "world-deed-ground"

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let layout = WorldLayout(
                size: CGSize(width: outer.size.width, height: outer.size.height + insets.top + insets.bottom),
                topInset: insets.top, bottomInset: insets.bottom
            )
            ZStack(alignment: .top) {
                DarkFantasyTheme.worldDark
                if let vm {
                    if vm.showsErrorState {
                        ErrorStateView.loadFailed(message: vm.errorMessage) {
                            Task { await vm.loadProgress() }
                        }
                        .frame(maxHeight: .infinity)
                        // No map, but still a way home.
                        HudCircle(icon: "icon-city", label: tr("To the city", "В город"), action: leave)
                            .padding(.top, layout.navTop)
                            .padding(.trailing, LayoutConstants.screenPadding)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    } else {
                        world(vm: vm, layout: layout)
                    }
                }
                Color.clear
                    .frame(width: 1, height: 1)
                    .flightAnchor(Self.deedGround)
                    .position(x: layout.size.width / 2, y: layout.size.height * 0.56)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                header(layout: layout)
                (darkness ?? DarkFantasyTheme.bgAbyss)
                    .opacity(darkness == nil ? 0 : 1)
                    .allowsHitTesting(darkness != nil)
                    .accessibilityHidden(true)
            }
            .frame(width: layout.size.width, height: layout.size.height)
            .clipped()
            .ignoresSafeArea()
            .onAppear { measure(layout) }
            .onChange(of: layout) { measure(layout) }
        }
        .background(DarkFantasyTheme.worldDark.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .tutorialOverlay(steps: [.dungeonEntry])
        .contextualHint(dungeonHint, onCTA: {
            if dungeonHint?.id == "dungeon_low_hp" {
                appState.openHero(from: .map)
            }
        }, bottomInset: measured?.cardHeight(.boss) ?? 0)
        .dropCard($openDrop)
        .sheet(item: $lootOf) { dungeon in
            DungeonInfoSheet(dungeon: dungeon, defeatedCount: vm?.defeatedCount(for: dungeon) ?? 0)
        }
        .fullScreenCover(item: $deed, onDismiss: bringHome) { open in
            WorldDeedView(deed: open) { paid in haul = paid }.environment(appState)
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id, isOnWorldMap: true).environment(appState)
        }
        .task { await open() }
        .onChange(of: appState.worldGoal) { rideToGoal() }
        .onChange(of: cardDungeon) { _, id in
            if isOnScreen { AudioManager.shared.playDungeonTheme(id) }
        }
        .onAppear {
            isOnScreen = true
            AmbientManager.shared.setZone(.dungeon)
            AudioManager.shared.playDungeonTheme(cardDungeon)
        }
        .onDisappear {
            isOnScreen = false
            AudioManager.shared.playDungeonTheme(nil)
            finishCeremony()
            arrival?.cancel()
            // Back in the city; a dungeon pushed on top keeps the dungeon sound.
            if appState.mainPath.isEmpty { AmbientManager.shared.setZone(.hub) }
        }
    }

    /// The dungeon whose card is up: its own music plays while it is (Art, 2026-12-30).
    private var cardDungeon: String? {
        switch selection {
        case .dungeon(let id), .landmark(let id): id
        case .spot, .dragon, nil: nil
        }
    }

    private func measure(_ layout: WorldLayout) {
        measured = layout
        stage.clearArea = layout.clearArea
        atlas.layout.top = layout.heroBottom
    }

    // MARK: - Opening

    /// Runs on every appearance: the first one, and coming back from a dungeon.
    private func open() async {
        let model = vm ?? DungeonSelectViewModel(appState: appState, cache: cache)
        model.primeFromCache()
        let isFirst = vm == nil
        #if DEBUG
        if WorldPreviewView.mode != nil {
            WorldPreviewView.stage = stage
            WorldPreviewView.atlas = atlas
            WorldPreviewView.poke = meet
            WorldPreviewView.openJournal = { isJournalOpen = true }
            WorldPreviewView.closeJournal = {
                isJournalOpen = false
                endMeeting()
            }
        }
        #endif
        stage.isStill = reduceMotion
        stage.onTouch = { touched() }
        stage.onStrike = { isOmen in
            SFXManager.shared.play(.thunderRumble)
            // He was seen, with his left hand on: the witness has something to ask in the city.
            if isOmen {
                HapticManager.heavy()
                CityTalk.hear(Omen.rumour)
            }
        }
        refreshMist(model)
        if isFirst {
            vm = model
            if let next = model.nextDungeonId, let place = places(model)[next] { stage.stand(at: place) }
        }

        if !startCeremony(model) {
            if appState.worldGoal != nil {
                rideToGoal()
            } else if isFirst {
                arrive(model)
            } else if let selection {
                look(at: selection, seconds: 0)
            }
        }

        let next = model.nextDungeonId
        async let beasts: Void = model.loadBeasts()
        async let deeds: Void = model.loadDeeds()
        async let finds: Void = model.loadFinds()
        async let story: Void = StoryStore.shared.load(for: appState.currentCharacter)
        await model.loadProgress()
        await beasts
        await deeds
        await finds
        await story
        stage.folk.lay(model.finds)
        guard !Task.isCancelled else { return }
        LivingPacks.shared.fetchAhead(model.dungeons, progress: model.dungeonProgress)
        refreshMist(model)
        if !startCeremony(model), opening == nil, model.nextDungeonId != next, let id = model.nextDungeonId {
            // Fresher progress has opened more: that is where the hero stands.
            if let place = places(model)[id] { stage.stand(at: place) }
            if hasArrived, selection == next.map(Selection.dungeon) { select(.dungeon(id)) }
        }
        // The Book sent the hero to a dungeon before the list of them was here.
        rideToGoal()
        updateDungeonHint()
    }

    /// A seal in the Book leads here: the camera rides to the place and its card comes up.
    private func rideToGoal() {
        guard let goal = appState.worldGoal, let vm else { return }
        let target: Selection
        switch goal {
        case .spot(let name):
            guard let spot = WorldMap.spots.first(where: { $0.name == name }) else { return appState.worldGoal = nil }
            target = .spot(spot)
        case .dragon:
            target = .dragon
        case .dungeon(let id):
            if vm.dungeons.contains(where: { $0.id == id }) {
                target = .dungeon(id)
            } else if vm.dungeons.isEmpty {
                // Not known yet: `open` asks again when the list has come.
                stage.showsPins = true
                return
            } else if WorldMap.landmarks.contains(id) {
                target = .landmark(id)
            } else {
                // On the painting, but the server keeps it shut: the camera shows the place.
                appState.worldGoal = nil
                finishCeremony()
                arrival?.cancel()
                stage.showsPins = true
                hasArrived = true
                closeCard()
                if let place = WorldMap.place(for: id) { look(at: place, seconds: WorldStage.seconds.ride, over: nil) }
                return
            }
        case .building, .page:
            return appState.worldGoal = nil
        }
        appState.worldGoal = nil
        finishCeremony()
        arrival?.cancel()
        Self.hasSeenWorld = true
        stage.showsPins = true
        look(at: target, seconds: WorldStage.seconds.ride)
        select(target, flies: false)
        hasArrived = true
    }

    /// The first look: the whole world once, then down to the hero.
    private func arrive(_ vm: DungeonSelectViewModel) {
        let isTour = !Self.hasSeenWorld && !reduceMotion
        Self.hasSeenWorld = true
        if isTour {
            stage.showAll(duration: 0)
        } else {
            stage.showsPins = true
            stage.fly(.init(center: CGPoint(x: WorldMap.gate.x, y: 0), zoom: 1, duration: 0, cardHeight: 0))
        }
        arrival = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(isTour ? 1500 : 60))
                stage.showsPins = true
                guard let id = vm.nextDungeonId else { return }
                let seconds = isTour ? WorldStage.seconds.arrival : WorldStage.seconds.ride
                look(at: .dungeon(id), seconds: seconds)
                try await Task.sleep(for: .seconds(reduceMotion ? 0 : seconds))
                select(.dungeon(id), flies: false)
            } catch {
                stage.showsPins = true
            }
            hasArrived = true
            updateDungeonHint()
            // The overlay looks for its button once, long before the card is up.
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled, selection != nil, TutorialManager.shared.shouldShow(.dungeonEntry) {
                TutorialManager.shared.tryShow(.dungeonEntry)
            }
        }
    }

    /// A finger on the map: it leads from here on.
    private func touched() {
        if !hasArrived {
            arrival?.cancel()
            stage.showsPins = true
        }
        closeCard()
        endMeeting()
    }

    private func updateDungeonHint() {
        guard hasArrived, opening == nil, let char = appState.currentCharacter else { return }
        let quests = appState.cachedTypedQuests ?? cache.cachedDailyQuests()?.quests ?? []
        dungeonHint = ContextualHintProvider.dungeonHint(
            character: char,
            staminaCostPerEntry: Difficulty.easy.staminaCost,
            quests: quests
        )
    }

    // MARK: - What is on the map

    private func places(_ vm: DungeonSelectViewModel) -> [String: WorldPlace] {
        WorldMap.places(for: vm.dungeons)
    }

    private func isOpen(_ dungeon: DungeonInfo, _ vm: DungeonSelectViewModel) -> Bool {
        opening != dungeon.id && vm.isUnlocked(dungeon)
    }

    private func refreshMist(_ vm: DungeonSelectViewModel) {
        let places = places(vm)
        for dungeon in vm.dungeons {
            guard let place = places[dungeon.id] else { continue }
            let isClosed = !vm.isUnlocked(dungeon) || appState.pendingDungeonUnlocks.contains(dungeon.id) || opening == dungeon.id
            stage.setMist(dungeon.id, veil: place.veil, isClosed: isClosed, lifts: false)
        }
        for place in WorldMap.dungeons where WorldMap.landmarks.contains(place.id) && places[place.id] == nil {
            stage.setMist(place.id, veil: place.veil, isClosed: true, lifts: false)
        }
    }

    private func pins(_ vm: DungeonSelectViewModel) -> [WorldPin] {
        let places = places(vm)
        var result = vm.dungeons.compactMap { dungeon -> WorldPin? in
            guard let place = places[dungeon.id] else { return nil }
            let defeated = vm.defeatedCount(for: dungeon)
            let risen = vm.risen(in: dungeon)
            let guardian = risen.min().map { $0 - 1 } ?? defeated
            let state: WorldPin.State
            if !isOpen(dungeon, vm) {
                state = .closed(line: levelLine(dungeon))
            } else if defeated >= dungeon.totalBosses {
                state = risen.isEmpty ? .cleared : .risen(risen.count)
            } else {
                state = .open(line: tr("Boss \(defeated + 1) of \(dungeon.totalBosses)", "Босс \(defeated + 1) из \(dungeon.totalBosses)"))
            }
            let isNext = opening == nil && dungeon.id == vm.nextDungeonId && defeated < dungeon.totalBosses
            return WorldPin(id: dungeon.id, name: dungeon.name, foot: place.foot, state: state, isNext: isNext,
                            boss: dungeon.bosses.indices.contains(guardian) ? dungeon.bosses[guardian] : nil)
        }
        for place in WorldMap.dungeons where WorldMap.landmarks.contains(place.id) && places[place.id] == nil {
            result.append(WorldPin(id: place.id, name: place.name, foot: place.foot, state: .unreachable, isNext: false))
        }
        let dragon = WorldMap.dragon
        result.append(WorldPin(id: dragon.id, name: dragon.name, foot: dragon.foot, state: .dragon, isNext: false))
        return result
    }

    /// Everything the bubbles lead to: the story, the errand, the next fight, the day's jobs.
    private func goals(_ vm: DungeonSelectViewModel) -> [QuestGoal] {
        guard SettingsManager.shared.marksQuests else { return [] }
        let next = vm.nextDungeonId
        let day = appState.cachedTypedQuests ?? cache.cachedDailyQuests()?.quests ?? []
        var goals = QuestGoal.all(hero: appState.currentCharacter, day: day, nextDungeon: next, language: language)
        if let next, !goals.contains(where: { $0.place == .dungeon(next) }) {
            let fight = QuestGoal(place: .dungeon(next), name: nextName(vm), isStory: false, jobs: [])
            goals.insert(fight, at: goals.firstIndex { !$0.isStory } ?? goals.count)
        }
        return goals
    }

    private func signpostTargets(_ goals: [QuestGoal], _ vm: DungeonSelectViewModel) -> [BeaconTarget] {
        let places = places(vm)
        return goals.compactMap { goal in
            switch goal.place {
            case .building:
                return BeaconTarget(id: goal.id, point: WorldPins.gateMark, captionWidth: goal.captionWidth)
            case .dungeon(let id):
                guard let foot = (places[id] ?? WorldMap.place(for: id))?.foot else { return nil }
                return BeaconTarget(id: goal.id, point: WorldPins.dungeonMark(foot), captionWidth: goal.captionWidth)
            case .spot(let name):
                guard let spot = WorldMap.spots.first(where: { $0.name == name }) else { return nil }
                return BeaconTarget(id: goal.id, point: CGPoint(x: spot.point.x, y: spot.point.y - 62), captionWidth: goal.captionWidth)
            case .dragon, .page:
                return nil
            }
        }
    }

    /// A tap on a bubble: the camera rides to the place and its card comes up; a place in the
    /// city is entered through the gate. The ribbon says what to do there.
    private func follow(_ goal: QuestGoal) {
        guard opening == nil else { return finishCeremony() }
        guard darkness == nil else { return }
        tapSound()
        guard let id = goal.building else {
            appState.tellJobs(of: goal)
            appState.worldGoal = goal.place
            return
        }
        guard let route = cityBuildings.first(where: { $0.id == id })?.route else { return }
        appState.tellJobs(of: goal)
        arrival?.cancel()
        SFXManager.shared.play(.dungeonDoorOpen)
        dive(to: WorldMap.gateArch, shade: DarkFantasyTheme.bgAbyss, seconds: MotionConstants.normal) {
            if id == "shop" { appState.shopInitialTab = 0 }
            var path = NavigationPath()
            path.append(route)
            appState.mainPath = path
        }
    }

    // MARK: - The mist lifts

    /// A dungeon was cleared: the hero walks the road to the next one and its
    /// mist blows away. A tap on the map ends it. True when it plays.
    @discardableResult
    private func startCeremony(_ vm: DungeonSelectViewModel) -> Bool {
        guard opening == nil,
              let id = appState.pendingDungeonUnlocks.last,
              let index = vm.dungeons.firstIndex(where: { $0.id == id }),
              // Not open yet by what we know: wait for the server's answer.
              vm.isUnlocked(vm.dungeons[index])
        else { return false }
        appState.pendingDungeonUnlocks.removeAll()
        let places = places(vm)
        guard let place = places[id] else { return false }
        arrival?.cancel()
        stage.showsPins = true
        hasArrived = true

        guard index > 0, !reduceMotion, let start = places[vm.dungeons[index - 1].id] else {
            stage.stand(at: place)
            refreshMist(vm)
            select(.dungeon(id))
            return true
        }

        opening = id
        selection = nil
        dungeonHint = nil
        stage.stand(at: start)
        look(at: start, seconds: 0, over: nil)
        let route = WorldRoute(WorldMap.route(from: start.stand, to: place.stand))
        let seconds = min(4.4, max(2, route.length / 260))
        ceremony = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(600))
                stage.walk(along: route, duration: seconds, isFollowed: true)
                SFXManager.shared.play(.footstepStone)
                try await Task.sleep(for: .seconds(seconds))
                look(at: place, seconds: WorldStage.seconds.glance, over: nil)
                try await Task.sleep(for: .milliseconds(500))
                stage.setMist(id, veil: place.veil, isClosed: false, lifts: true)
                SFXManager.shared.play(.dungeonUnlock)
                HapticManager.heavy()
                try await Task.sleep(for: .milliseconds(1700))
                finishCeremony()
            } catch {
                // Skipped or left: `finishCeremony` has set the final state.
            }
        }
        return true
    }

    private func finishCeremony() {
        guard let id = opening else { return }
        ceremony?.cancel()
        ceremony = nil
        opening = nil
        if let vm, let place = places(vm)[id] {
            stage.stand(at: place)
            stage.setMist(id, veil: place.veil, isClosed: false, lifts: true)
        }
        select(.dungeon(id))
        updateDungeonHint()
    }

    // MARK: - World

    private var figurine: String { appState.currentCharacter?.figurineAsset ?? Character.plainFigurine }

    @ViewBuilder
    private func world(vm: DungeonSelectViewModel, layout: WorldLayout) -> some View {
        let goals = goals(vm)
        let targets = signpostTargets(goals, vm)

        WorldStageView(stage: stage, pins: WorldPins(
            stage: stage,
            pins: pins(vm),
            goals: opening == nil ? goals : [],
            boss: { goal in vm.nextDungeonId.map(LorePlace.dungeon) == goal.place ? nextBoss(vm) : nil },
            onPickGoal: follow,
            figurine: figurine,
            selectedId: selection?.key,
            onPick: { pick($0, vm: vm) },
            onPickSpot: { spot in
                guard opening == nil else { return finishCeremony() }
                tapSound()
                if selection == .spot(spot) { return closeCard() }
                if WorldDeed.isAvailable, vm.deeds?[WorldDeed(spot: spot).id]?.unlocked == false {
                    SFXManager.shared.play(.chainRattle)
                }
                select(.spot(spot))
            },
            onGround: {
                guard opening == nil else { return finishCeremony() }
                closeCard()
                endMeeting()
            },
            onFolk: meet,
            onGate: enterCity
        ))
        .frame(width: layout.size.width, height: layout.size.height)
        // Under the map of the whole world nothing here can be seen: VoiceOver
        // still read every pin of it (QA 2026-12-28).
        .accessibilityHidden(atlas.isOpen)
        .onChange(of: targets, initial: true) { _, targets in stage.signpostTargets = targets }

        scrims(layout: layout)

        WorldSignpostsView(stage: stage, goals: goals,
                           boss: { goal in vm.nextDungeonId.map(LorePlace.dungeon) == goal.place ? nextBoss(vm) : nil },
                           onPick: follow)
        .opacity(selection == nil && meeting == nil && opening == nil && hasArrived ? 1 : 0)
        .allowsHitTesting(selection == nil && meeting == nil)
        .accessibilityHidden(atlas.isOpen)

        WorldAtlasView(atlas: atlas, here: .map, goals: goals.filter { !$0.jobs.isEmpty }, onQuest: { goal in
            atlas.shut()
            follow(goal)
        }) {
            var cut = Transaction()
            cut.disablesAnimations = true
            withTransaction(cut) { appState.mainPath = NavigationPath() }
        }
        .onChange(of: atlas.isReady) { _, isUp in stage.isCovered = isUp }

        sideButtons(vm: vm, layout: layout)

        if let card = shownCard {
            VStack {
                Spacer(minLength: 0)
                cardView(card, vm: vm, metrics: layout.metrics)
                    .padding(.horizontal, WorldCardMetrics.margin)
                    .padding(.bottom, layout.cardBottom)
            }
            .frame(height: layout.size.height)
            .offset(y: selection == nil ? (reduceMotion ? 0 : 140) : 0)
            // Never over the map of the world, whoever asked for the card.
            .opacity(selection == nil || atlas.isOpen ? 0 : 1)
            // Not `.disabled`: the plate would flash grey on the way in.
            .allowsHitTesting(selection != nil && darkness == nil && !atlas.isOpen)
            .accessibilityHidden(selection == nil || atlas.isOpen)
        }

        if let meeting, !atlas.isOpen {
            WorldFolkCard(
                meeting: meeting, metCount: met.count, bottomInset: layout.cardBottom,
                onBook: { page in
                    tapSound()
                    LoreKnown.learn(page)
                    bookLink = LoreLink(id: page)
                },
                onJournal: {
                    SFXManager.shared.play(.scrollUnfurl)
                    HapticManager.selection()
                    isJournalOpen = true
                },
                onClose: endMeeting,
                offer: fightOffer(meeting),
                isOpening: deedOpening != nil,
                onFight: { takeOn(.outline, offer: fightOffer(meeting)) }
            )
            .id(meeting.id)
            .frame(height: layout.size.height, alignment: .bottom)
            .transition(.opacity)
        }

        if isJournalOpen {
            WorldFolkJournal(met: met, lying: Set(stage.folk.finds.filter { !$0.isOpen }.map(\.kind.id)), size: layout.size,
                             top: layout.heroBottom, onPick: find, onClose: { isJournalOpen = false })
                .transition(.opacity)
        }
    }

    private func scrims(layout: WorldLayout) -> some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [DarkFantasyTheme.worldDock.opacity(0.86), DarkFantasyTheme.worldDock.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: layout.headerBottom + 26)
            Spacer(minLength: 0)
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.worldDock.opacity(0), location: 0),
                .init(color: DarkFantasyTheme.worldDock.opacity(0.82), location: 0.3),
                .init(color: DarkFantasyTheme.worldDock, location: 0.56),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: layout.cardHeight(shownCard.map(shape) ?? .boss) + layout.cardBottom + 120)
            .opacity(selection == nil ? 0 : 1)
        }
        .frame(height: layout.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Header

    /// The hero as on the hub, with everything he owns, and nothing under him: the
    /// way back is on the map of the world, the first circle at the side (Art, 2026-12-27).
    private func header(layout: WorldLayout) -> some View {
        // The circles never move, with or without a hero to show.
        Color.clear
            .frame(height: WorldLayout.heroHeight)
            .overlay(alignment: .top) {
                if let hero = appState.currentCharacter {
                    UnifiedHeroWidget(character: hero, context: .world,
                                      onTap: { appState.openHero(from: .map) })
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, layout.headerTop)
    }

    /// So many circles do not fit over the card that is up.
    private func isCrowded(circles: Int, layout: WorldLayout) -> Bool {
        if let selection { return !layout.fits(circles: circles, over: layout.cardHeight(shape(of: selection))) }
        return meeting != nil && !layout.fits(circles: circles, over: cardHeight(meeting))
    }

    /// The map of the world, then what the city has too. Seen from afar, the way back
    /// to the hero comes after the map. A card that comes up to them on a short phone
    /// sends the common ones away until it is down.
    private func sideButtons(vm: DungeonSelectViewModel, layout: WorldLayout) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HudCircle(icon: "hud-circle-map", label: atlas.isOpen ? tr("Close the world map", "Закрыть карту мира") : tr("World map", "Карта мира"),
                      isOpen: atlas.isOpen, action: toggleAtlas)
            if stage.isFar, !atlas.isOpen {
                HudCircle(icon: figurine, label: tr("Back to your hero", "Назад к герою")) { backToHero(vm) }
                    .modifier(StepsAway(isAway: isCrowded(circles: 2, layout: layout)))
            }
            VStack(spacing: LayoutConstants.spaceSM) { HudCommonCircles(place: .map) }
                .modifier(StepsAway(isAway: atlas.land != nil
                    ? atlas.layout.cardMeetsRail
                    : atlas.isOpen ? false : isCrowded(circles: stage.isFar ? 6 : 5, layout: layout)))
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { atlas.layout.rail = $0 }
        .padding(.top, layout.navTop)
        .padding(.trailing, LayoutConstants.screenPadding)
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topTrailing)
    }

    // MARK: - Card

    @ViewBuilder
    private func cardView(_ card: Selection, vm: DungeonSelectViewModel, metrics: WorldCardMetrics) -> some View {
        switch card {
        case .dungeon(let id):
            if let dungeon = vm.dungeons.first(where: { $0.id == id }) { dungeonCard(dungeon, vm: vm, metrics: metrics) }
        case .landmark(let id):
            landmarkCard(id, metrics: metrics)
        case .spot(let spot):
            if let beast = vm.beasts[spot.name], beast.unlocked {
                beastCard(beast, spot: spot, vm: vm, metrics: metrics)
            } else {
                spotCard(spot, beast: vm.beasts[spot.name], metrics: metrics)
            }
        case .dragon:
            dragonCard(metrics: metrics)
        }
    }

    /// A thing with a story and a task; a beast too strong for the hero only stirs.
    /// Closed by level, the place is chained and the hero is on his way to it.
    private func spotCard(_ spot: WorldSpot, beast: WorldBeast?, metrics: WorldCardMetrics) -> some View {
        let offer = WorldDeed.isAvailable ? vm?.deeds?[WorldDeed(spot: spot).id] : nil
        let isClosed = offer?.unlocked == false
        var chain: WorldLevelChain?
        if isClosed, let offer, let hero = appState.currentCharacter {
            chain = WorldLevelChain(hero: hero, opensAt: offer.unlockLevel)
        }
        return WorldPointCard(metrics: metrics, shape: .object, tint: DarkFantasyTheme.worldLine,
                              turn: turnKey(.spot(spot)), isUp: selection != nil, onClose: dismissCard,
                              chain: chain) {
            Image(isClosed ? spot.closedFigureAsset : spot.figureAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .saturation(isClosed ? 0.6 : 1)
                .colorMultiply(isClosed ? DarkFantasyTheme.worldChained : .white)
        } window: {
            WorldPlaceWindow(spot: spot, isClosed: isClosed, isUp: selection != nil)
        } aside: {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Text(spot.name.tr)
                            .font(DarkFantasyTheme.worldCardName)
                            .foregroundStyle(DarkFantasyTheme.worldInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .subtleShadow()
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 0)
                        bookButton(.spot(spot.name), isKnownOnSight: true, isCompact: true)
                            .fixedSize()
                    }
                    Text(spot.line)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                        .lineLimit(3)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let beast {
                    Text(tr("Something hides here. It shows itself at level \(beast.unlockLevel)", "Здесь что-то прячется. Покажется на уровне \(beast.unlockLevel)"))
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.worldLine)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                if WorldDeed.isAvailable {
                    let deed = WorldDeed(spot: spot)
                    let shown = notch(of: deed, offer: offer)
                    WorldDeedPlate(deed: deed, offer: offer, notch: shown)
                    if let offer, offer.unlocked, let top = offer.topNotch, let shown {
                        WorldNotchRow(open: top, shown: shown) { picked in
                            tapSound()
                            notches[deed.id] = picked == top ? nil : picked
                        }
                    }
                    placeAction(spot, offer: offer)
                }
            }
        }
    }

    /// The notch a place's task would be played on: the picked one, else the highest open.
    private func notch(of deed: WorldDeed, offer: WorldDeedOffer?) -> Int? {
        guard let top = offer?.topNotch else { return nil }
        return min(notches[deed.id] ?? top, top)
    }

    /// One button, one word (Art, 2026-12-26). A closed place never has a dead
    /// one: it leads to the nearest place that is open and still pays today.
    @ViewBuilder
    private func placeAction(_ spot: WorldSpot, offer: WorldDeedOffer?) -> some View {
        let deed = WorldDeed(spot: spot)
        let isDuel = deed.isDuel(offer)
        let shown = notch(of: deed, offer: offer)
        let climb = offer?.climbs(at: shown) == true ? shown.map { tr("A win opens notch \($0 + 1)", "Победа откроет зарубку \($0 + 1)") } : nil
        Group {
            if let offer, !offer.unlocked {
                let left = max(1, offer.unlockLevel - (vm?.playerLevel ?? 1))
                let next = nearestOpen(to: spot)
                WorldPlaceAction(title: left == 1 ? tr("Opens in 1 level", "Откроется через 1 уровень") : tr("Opens in \(left) levels", "Откроется через \(left) \(ruPlural(left, "уровень", "уровня", "уровней"))"),
                                 line: next.map { tr("\($0.name) is open", "Открыто: \($0.name.tr)") }) {
                    if let next {
                        Button(tr("Go", "Идти")) {
                            tapSound()
                            select(.spot(next))
                        }
                        .buttonStyle(.fight)
                        .accessibilityLabel("Go to \(next.name)")
                    }
                }
            } else if let offer, offer.paidToday {
                WorldPlaceAction(title: tr("Paid today", "Сегодня оплачено"), line: climb ?? tr("Pays again tomorrow", "Заплатит завтра")) {
                    Button(tr("Again", "Ещё")) { takeOn(deed, offer: offer) }
                        .buttonStyle(.secondary)
                        .accessibilityLabel(deedSpoken(offer, isDuel: isDuel, notch: notch(of: deed, offer: offer)))
                }
            } else {
                let cost = offer?.staminaCost ?? 0
                WorldPlaceAction(title: offer == nil ? tr("No pay here yet", "Здесь пока не платят") : cost > 0 ? tr("\(cost) stamina", "\(cost) выносливости") : tr("Free", "Бесплатно"),
                                 line: offer == nil ? nil : climb ?? tr("Pays once a day", "Платят раз в день"),
                                 icon: cost > 0 ? "icon-stamina" : nil) {
                    Button(isDuel ? tr("Fight", "В бой") : tr("Start", "Начать")) { takeOn(deed, offer: offer) }
                        .buttonStyle(.primary)
                        .accessibilityLabel(deedSpoken(offer, isDuel: isDuel, notch: notch(of: deed, offer: offer)))
                }
            }
        }
        .disabled(deedOpening != nil)
    }

    /// The nearest place whose task this hero may take on, first of all one that still pays today.
    private func nearestOpen(to spot: WorldSpot) -> WorldSpot? {
        guard let deeds = vm?.deeds else { return nil }
        let open = WorldMap.spots.filter { deeds[WorldDeed(spot: $0).id]?.unlocked == true }
        let paying = open.filter { deeds[WorldDeed(spot: $0).id]?.paidToday == false }
        return (paying.isEmpty ? open : paying).min { a, b in
            hypot(a.point.x - spot.point.x, a.point.y - spot.point.y)
                < hypot(b.point.x - spot.point.x, b.point.y - spot.point.y)
        }
    }

    /// The point's beast, out of hiding.
    private func beastCard(_ beast: WorldBeast, spot: WorldSpot, vm: DungeonSelectViewModel,
                           metrics: WorldCardMetrics) -> some View {
        WorldPointCard(metrics: metrics, shape: .boss, tint: DarkFantasyTheme.worldLine,
                       turn: turnKey(.spot(spot)), isUp: selection != nil, onClose: dismissCard) {
            if let boss = WorldBeast.bosses[beast.id] {
                BossArtImage(boss: boss, style: beast.beatenToday ? .defeated : .lit)
            }
        } window: {
            WorldPlaceWindow(spot: spot, isUnderWords: true, isUp: selection != nil)
        } aside: {
            bossPlate(tr("Hides here", "Прячется здесь"), beast.name, beast.beatenToday ? tr("Beaten today", "Сегодня побит") : tr("Waits for you", "Ждёт тебя"))
        } content: {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                cardText(spot.name, beast.line, level: tr("Lv. \(beast.level)", "Ур. \(beast.level)"),
                         isAbove: beast.levelGap != nil || isAboveHero(beast.level))
                if let gap = beast.levelGap, !beast.beatenToday { gapLine(gap) }
                bookButton(.spot(spot.name), isKnownOnSight: true)
                deedButton(spot)
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(beast.loot) { LootSlot(loot: $0, side: 38) }
                }
                .accessibilityHidden(true)
                Text(beast.dropTitle)
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .accessibilityLabel("Drops: \(beast.dropTitle)")
                if let held = beast.finger {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        HandFingerImage(finger: held.finger, side: 38)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(tr("\(held.finger.title) of the hand", "Кость руки: \(held.finger.title.tr)"))
                                .font(DarkFantasyTheme.worldLevel)
                                .foregroundStyle(DarkFantasyTheme.worldInk)
                            Text(held.terms)
                                .font(DarkFantasyTheme.worldLevel)
                                .foregroundStyle(DarkFantasyTheme.worldLine)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if beast.beatenToday {
                    Text(tr("It crawls back tomorrow", "Завтра приползёт обратно"))
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.worldLine)
                } else {
                    Button {
                        tapSound()
                        vm.hunt(beast)
                    } label: {
                        HStack(spacing: LayoutConstants.spaceSM) {
                            Text(tr("Hunt", "Охота"))
                            HStack(spacing: LayoutConstants.space2XS) {
                                Image("icon-stamina")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 26, height: 26)
                                Text("\(beast.staminaCost)")
                            }
                        }
                    }
                    .buttonStyle(.fight)
                    .accessibilityLabel("Hunt \(beast.name), \(beast.staminaCost) stamina")
                }
            }
        }
    }

    private func dragonCard(metrics: WorldCardMetrics) -> some View {
        WorldPointCard(metrics: metrics, shape: .dragon, tint: DarkFantasyTheme.worldTint(WorldMap.dragonId),
                       turn: turnKey(.dragon), isUp: selection != nil, onClose: dismissCard) {
            Image("world-dragon").resizable().interpolation(.high).scaledToFit()
        } window: {
            WorldHallWindow(asset: WorldMap.windowAsset(for: "shadow_realm"))
        } aside: {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                cardText(WorldMap.dragon.name, tr("He has never lost a throw. Four heroes, one of each class.", "Он не проиграл ни одного броска. Четверо героев, по одному от каждого класса."),
                         ink: DarkFantasyTheme.lairSpark)
                bookButton(.dragon)
                Button(tr("Look inside", "Заглянуть")) { enterLair() }
                    .buttonStyle(.secondary)
            }
        }
    }

    private func turnKey(_ card: Selection) -> String { "\(card.key)-\(shownBoss ?? -1)-\(cardTurn)" }

    private func cardText(_ title: String, _ line: String, level: String? = nil, isAbove: Bool = false,
                          ink: Color = DarkFantasyTheme.worldInk) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                Text(title)
                    .font(DarkFantasyTheme.worldCardName)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .subtleShadow()
                Spacer(minLength: 0)
                if let level {
                    Text(level)
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(isAbove ? DarkFantasyTheme.danger : DarkFantasyTheme.worldInkClosed)
                        .fixedSize()
                }
            }
            Text(line)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Who stands in the window.
    private func bossPlate(_ over: String, _ name: String, _ under: String?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(over)
                .font(DarkFantasyTheme.worldPinLine)
                .foregroundStyle(DarkFantasyTheme.worldLine)
            Text(name)
                .font(DarkFantasyTheme.worldBoss)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
            if let under {
                Text(under)
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
            }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5)
        .accessibilityElement(children: .combine)
    }

    private func dungeonCard(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel, metrics: WorldCardMetrics) -> some View {
        let isClosed = !isOpen(dungeon, vm)
        let defeated = vm.defeatedCount(for: dungeon)
        let isCleared = !isClosed && defeated >= dungeon.totalBosses
        let last = max(0, dungeon.bosses.count - 1)
        // Cleared once: who of them stands again.
        let risen = isClosed ? [] : vm.risen(in: dungeon)
        let slain = Set(dungeon.bosses.prefix(defeated).map(\.id)).subtracting(risen)
        // Closed: whoever waits at the end. Open: the one tapped, or the next.
        let shown = isClosed ? last : min(shownBoss ?? risen.min().map { $0 - 1 } ?? defeated, last)
        let isBeaten = slain.contains(shown + 1), standsAgain = risen.contains(shown + 1)
        let boss = dungeon.bosses.indices.contains(shown) ? dungeon.bosses[shown] : nil
        let tint = DarkFantasyTheme.worldTint(dungeon.id)

        return WorldPointCard(metrics: metrics, shape: .boss, tint: tint,
                              turn: turnKey(.dungeon(dungeon.id)), isUp: selection != nil, onClose: dismissCard,
                              isChained: isClosed) {
            // Art still downloading: an empty window, not a placeholder box.
            if let boss, EnemyPortraitResolver.fullBodyAsset(boss) != nil {
                if isClosed {
                    BossArtImage(boss: boss).colorMultiply(DarkFantasyTheme.worldChained)
                        .shadow(color: tint.opacity(0.6), radius: 10)
                } else if isBeaten {
                    BossArtImage(boss: boss, style: .defeated)
                } else if standsAgain || shown == defeated {
                    BossArtImage(boss: boss)
                } else {
                    BossArtImage(boss: boss).colorMultiply(DarkFantasyTheme.worldUnmet)
                        // A soft light, not a line around him.
                        .shadow(color: tint.opacity(0.8), radius: 10)
                }
            }
        } window: {
            WorldHallWindow(asset: WorldMap.windowAsset(for: dungeon.id))
        } aside: {
            if let boss {
                bossPlate(isClosed ? tr("Final boss", "Последний босс") : tr("Boss \(shown + 1) of \(dungeon.totalBosses)", "Босс \(shown + 1) из \(dungeon.totalBosses)"), boss.name,
                          isClosed ? nil : isBeaten ? tr("Beaten", "Побит") : standsAgain ? tr("Stands again", "Стоит снова")
                              : shown == defeated ? tr("Guards the way", "Стережёт путь") : tr("Waits in the dark", "Ждёт в темноте"))
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                // What the one in the window costs a hero under his level.
                if !isClosed, !isBeaten, let gap = boss?.door?.levelGap {
                    LevelGapPlate(gap: gap)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, LayoutConstants.spaceSM)
                }
                cardText(dungeon.name, dungeonLine(dungeon, isCleared: isCleared, hasRisen: !risen.isEmpty, vm: vm),
                         level: levelLine(dungeon),
                         isAbove: dungeon.bosses.first?.door?.levelGap != nil || isAboveHero(dungeon.minLevel))
                // The server may have a dungeon the Book does not.
                if WorldMap.place(for: dungeon.id) != nil { bookButton(.dungeon(dungeon.id)) }
                if isClosed {
                    sealRow(dungeon, vm: vm)
                        .padding(.bottom, LayoutConstants.spaceMS)
                } else {
                    WorldBossRow(bosses: dungeon.bosses, slain: slain, beaten: slain.union(risen), met: defeated + 1, shown: shown + 1) { place in
                        tapSound()
                        shownBoss = place - 1
                    }
                    .padding(.horizontal, -LayoutConstants.spaceXS)
                    .padding(.vertical, LayoutConstants.spaceXS)
                }
                if let boss, boss.randomGear != nil {
                    WorldDropRow(boss: boss) { loot in
                        HapticManager.light()
                        withAnimation(MotionConstants.snappy) { openDrop = OpenDrop(loot: loot, boss: boss) }
                    } onAll: {
                        tapSound()
                        lootOf = dungeon
                    }
                    .padding(.bottom, LayoutConstants.spaceSM)
                }
                dungeonButton(dungeon, isClosed: isClosed, isCleared: isCleared, hasRisen: !risen.isEmpty, vm: vm)
            }
        }
    }

    @ViewBuilder
    private func dungeonButton(_ dungeon: DungeonInfo, isClosed: Bool, isCleared: Bool, hasRisen: Bool,
                               vm: DungeonSelectViewModel) -> some View {
        // A run already paid for goes on for free.
        let isUnderway = vm.underway.contains(dungeon.id)
        if isClosed {
            // Never a dead button: it leads to the dungeon that opens this one.
            let next = vm.nextDungeonId.flatMap { id in vm.dungeons.first { $0.id == id } }
            Button(tr("Go to \(next?.name ?? "the gate")", "Идти: \(next?.name ?? "ворота")")) {
                tapSound()
                if let next { select(.dungeon(next.id)) }
            }
            .buttonStyle(.ghost)
        } else if isCleared, hasRisen {
            Button(isUnderway ? tr("Continue", "Дальше") : tr("Go in", "Войти")) { enter(dungeon, vm: vm) }
                .buttonStyle(.primary)
        } else if isCleared {
            Button(tr("Revisit", "Зайти снова")) { enter(dungeon, vm: vm) }
                .buttonStyle(.secondary)
        } else {
            Button { enter(dungeon, vm: vm) } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(isUnderway ? tr("Continue", "Дальше") : tr("Descend", "Спуститься"))
                    if !isUnderway {
                        HStack(spacing: LayoutConstants.space2XS) {
                            Image("icon-stamina")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 26, height: 26)
                            Text("\(dungeon.energyCost)")
                        }
                    }
                }
            }
            .buttonStyle(.fight)
            .tutorialAnchor(.dungeonEntry)
            .accessibilityLabel(isUnderway ? "Continue in \(dungeon.name)"
                                           : tr("Descend into \(dungeon.name), \(dungeon.energyCost) stamina", "Спуститься: \(dungeon.name.tr), \(dungeon.energyCost) выносливости"))
        }
    }

    /// Painted on the map, switched off on the server.
    private func landmarkCard(_ id: String, metrics: WorldCardMetrics) -> some View {
        let boss = WorldMap.landmarkBosses[id]
        let tint = DarkFantasyTheme.worldTint(id)
        return WorldPointCard(metrics: metrics, shape: .boss, tint: tint, turn: turnKey(.landmark(id)),
                              isUp: selection != nil, onClose: dismissCard, isChained: true) {
            if let boss, let asset = EnemyPortraitResolver.bossAsset(named: boss.asset) {
                Image(asset).resizable().interpolation(.high).scaledToFit()
                    .colorMultiply(DarkFantasyTheme.worldChained)
                    .shadow(color: tint.opacity(0.6), radius: 10)
            }
        } window: {
            WorldHallWindow(asset: WorldMap.windowAsset(for: id))
        } aside: {
            if let boss { bossPlate(tr("Final boss", "Последний босс"), boss.name, nil) }
        } content: {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                cardText(WorldMap.place(for: id)?.name ?? "", WorldMap.lore[id] ?? "")
                bookButton(.dungeon(id))
                Text(tr("No road leads here yet", "Сюда пока нет дороги"))
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(DarkFantasyTheme.worldLine)
            }
        }
    }

    /// What opens a closed dungeon.
    private func sealRow(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> some View {
        let lines = sealLines(dungeon, vm: vm)
        return VStack(alignment: .leading, spacing: 0) {
            Text(lines.how)
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(DarkFantasyTheme.worldLine)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let left = lines.left {
                Text(left)
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func sealLines(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> (how: String, left: String?) {
        guard let index = vm.dungeons.firstIndex(where: { $0.id == dungeon.id }), index > 0 else {
            return (tr("Opens at level \(dungeon.minLevel)", "Откроется на уровне \(dungeon.minLevel)"), nil)
        }
        let before = vm.dungeons[index - 1]
        let how = before.bosses.last.map { tr("Opens when \($0.name) falls", "Откроется, когда падёт \($0.name.tr)") } ?? tr("Opens after \(before.name)", "Откроется после: \(before.name.tr)")
        let now = vm.dungeons.firstIndex { $0.id == vm.nextDungeonId } ?? 0
        let left = index - now
        return (how, left > 1 ? tr("Last boss of \(before.name) · \(left) dungeons to clear", "Последний босс: \(before.name.tr) · осталось подземелий: \(left)") : tr("Last boss of \(before.name)", "Последний босс: \(before.name.tr)"))
    }

    /// A monster above the hero: what the server says his level costs him there.
    private func gapLine(_ gap: LevelGapLine) -> some View {
        Text(gap.line)
            .font(DarkFantasyTheme.worldLevel)
            .foregroundStyle(DarkFantasyTheme.danger)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityLabel(gap.spoken)
    }

    /// The next dungeon opens with the last boss of the one before, whatever the
    /// hero's level: a floor five levels above him is red, not a surprise inside.
    /// With the server's doors (2026-12-29) red starts where the level rule does.
    private func isAboveHero(_ level: Int) -> Bool {
        guard let hero = appState.currentCharacter else { return false }
        return level - hero.level >= 5
    }

    private func levelLine(_ dungeon: DungeonInfo) -> String {
        dungeon.maxLevel > dungeon.minLevel
            ? tr("Lv. \(dungeon.minLevel)–\(dungeon.maxLevel)", "Ур. \(dungeon.minLevel)–\(dungeon.maxLevel)")
            : tr("Lv. \(dungeon.minLevel)", "Ур. \(dungeon.minLevel)")
    }

    private func dungeonLine(_ dungeon: DungeonInfo, isCleared: Bool, hasRisen: Bool, vm: DungeonSelectViewModel) -> String {
        if hasRisen { return tr("They stand again, and their chests are full. Fight whom you like.", "Они снова стоят, и сундуки у них полны. Бей кого хочешь.") }
        return isCleared ? clearedLine(dungeon, vm: vm) : WorldMap.lore[dungeon.id] ?? dungeon.description
    }

    private func clearedLine(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> String {
        dungeon.id == vm.dungeons.last?.id ? tr("Cleared. Only the dragon is left", "Пройдено. Остался только дракон") : tr("Cleared. The road goes on", "Пройдено. Дорога идёт дальше")
    }

    private func nextBoss(_ vm: DungeonSelectViewModel) -> BossInfo? {
        guard let dungeon = vm.dungeons.first(where: { $0.id == vm.nextDungeonId }) else { return nil }
        let defeated = vm.defeatedCount(for: dungeon)
        return dungeon.bosses.indices.contains(defeated) ? dungeon.bosses[defeated] : dungeon.bosses.last
    }

    private func nextName(_ vm: DungeonSelectViewModel) -> String {
        vm.dungeons.first { $0.id == vm.nextDungeonId }?.name ?? tr("the next dungeon", "следующее подземелье")
    }

    // MARK: - Actions

    /// The way into the spot's own business from its beast's card, with what a go
    /// costs and what the place pays today, as the server says. Hunt is the main
    /// button there; without a beast it is `placeAction`.
    @ViewBuilder
    private func deedButton(_ spot: WorldSpot) -> some View {
        if WorldDeed.isAvailable {
            let deed = WorldDeed(spot: spot)
            let offer = vm?.deeds?[deed.id]
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                if let offer, !offer.unlocked {
                    Text(tr("Its task opens at level \(offer.unlockLevel)", "Задание откроется на уровне \(offer.unlockLevel)"))
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.worldLine)
                } else {
                    let isDuel = deed.isDuel(offer)
                    Button { takeOn(deed, offer: offer) } label: { deedLabel(offer, isDuel: isDuel, notch: notch(of: deed, offer: offer)) }
                        .buttonStyle(.secondary)
                    deedTerms(offer, notch: notch(of: deed, offer: offer))
                }
            }
            .disabled(deedOpening != nil)
        }
    }

    private func deedLabel(_ offer: WorldDeedOffer?, isDuel: Bool, notch: Int?) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(isDuel
                 ? (offer?.paidToday == true ? tr("Fight again", "Драться ещё") : tr("Fight", "В бой"))
                 : (offer?.paidToday == true ? tr("Play again", "Сыграть ещё") : tr("Take it on", "Взяться")))
            if let cost = offer?.staminaCost, cost > 0 {
                HStack(spacing: LayoutConstants.space2XS) {
                    Image("icon-stamina")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 26, height: 26)
                    Text("\(cost)")
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(deedSpoken(offer, isDuel: isDuel, notch: notch))
    }

    private func deedSpoken(_ offer: WorldDeedOffer?, isDuel: Bool, notch: Int?) -> String {
        let go = isDuel ? tr("Fight", "В бой") : tr("Take it on", "Взяться")
        guard let offer else { return tr("\(go), no pay here yet", "\(go), здесь пока не платят") }
        if offer.paidToday { return isDuel ? tr("Fight again, paid today", "Драться ещё, сегодня уже заплачено") : tr("Play again, paid today", "Сыграть ещё, сегодня уже заплачено") }
        let cost = offer.staminaCost > 0 ? tr("\(offer.staminaCost) stamina", "\(offer.staminaCost) выносливости") : "free"
        return tr("\(go), \(cost), pays up to \(offer.gold(at: notch)) gold and \(offer.xp) XP once a day", "\(go), \(cost), платит до \(offer.gold(at: notch)) золота и \(offer.xp) опыта раз в день")
    }

    /// What the place pays today, under its button.
    @ViewBuilder
    private func deedTerms(_ offer: WorldDeedOffer?, notch: Int?) -> some View {
        Group {
            if let offer, !offer.paidToday {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(tr("Pays", "Платит"))
                    if offer.gold(at: notch) > 0 { deedPrize("icon-gold", offer.gold(at: notch)) }
                    if offer.xp > 0 { deedPrize("icon-xp", offer.xp) }
                    Text(tr("once a day", "раз в день"))
                }
            } else if offer != nil {
                Text(tr("Paid today. It pays again tomorrow", "Сегодня заплачено. Завтра заплатит снова"))
            } else {
                Text(tr("No pay here yet", "Здесь пока не платят"))
            }
        }
        .font(DarkFantasyTheme.worldLevel)
        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityHidden(true)
    }

    private func deedPrize(_ icon: String, _ amount: Int) -> some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: WorldLayout.deedPrizeIcon, height: WorldLayout.deedPrizeIcon)
            Text("\(amount)")
                .foregroundStyle(DarkFantasyTheme.worldInk)
        }
    }

    /// Into the spot's deed. The server opens the go first: it takes the stamina
    /// and says whether the place still pays today. While it pays nobody for
    /// deeds, the deed is played for nothing.
    private func takeOn(_ deed: WorldDeed, offer: WorldDeedOffer?) {
        tapSound()
        if let vm, deed.isDuel(offer) {
            fight(deed, offer: offer, vm: vm)
            return
        }
        guard let vm, let offer else {
            self.deed = deed
            return
        }
        guard deedOpening == nil else { return }
        guard vm.stamina >= offer.staminaCost else {
            CharacterService.showOutOfStamina(appState: appState)
            return
        }
        deedOpening = deed.id
        Task { @MainActor in
            defer { deedOpening = nil }
            switch await vm.startDeed(deed.id, notch: notch(of: deed, offer: offer)) {
            case .go(let go):
                var opened = deed
                opened.go = go
                opened.day = vm.deeds.map { WorldDeedDay(offers: $0, here: offer) }
                self.deed = opened
            case .outOfStamina:
                CharacterService.showOutOfStamina(appState: appState)
            case .refused(let why):
                appState.showToast(why, type: .error)
            }
        }
    }

    /// A place that is a fight (the Crossroads). Every fight in the game is the
    /// arena's dice duel (Art, 2026-12-26), so nothing is fought on the page: the
    /// server opens the go, takes its stamina and names the hero who waits, and
    /// the duel is pushed against him. The fight settles the go; what it paid is
    /// on the result card, and Continue leads back here.
    private func fight(_ deed: WorldDeed, offer: WorldDeedOffer?, vm: DungeonSelectViewModel) {
        guard deedOpening == nil, let hero = appState.currentCharacter else { return }
        guard cache.interactiveCombatEnabled, !appState.interactiveCombatLocallyDisabled else {
            appState.showToast(tr("Duels are closed right now", "Дуэли сейчас закрыты"), subtitle: tr("Try again later", "Попробуй позже"), type: .info)
            return
        }
        if let offer, vm.stamina < offer.staminaCost {
            CharacterService.showOutOfStamina(appState: appState)
            return
        }
        deedOpening = deed.id
        Task { @MainActor in
            defer { deedOpening = nil }
            switch await vm.startDeed(deed.id, notch: notch(of: deed, offer: offer)) {
            case .go(let go):
                guard let rival = go.rival else {
                    // A server that still leaves this fight to the page: the go is
                    // open and paid for, so it is played there, as before.
                    var opened = deed
                    opened.go = go
                    self.deed = opened
                    return
                }
                HapticManager.heavy()
                appState.mainPath.append(AppRoute.interactiveBattle(
                    characterId: hero.id,
                    opponentId: rival.id,
                    attackerMaxHp: hero.maxHp,
                    defenderMaxHp: rival.maxHp,
                    opponentType: .pvp,
                    deedSessionId: go.sessionId,
                    rival: rival.hint
                ))
            case .outOfStamina:
                CharacterService.showOutOfStamina(appState: appState)
            case .refused(let why):
                // The deeds are shut on a server that cannot open the fight for nothing yet.
                if offer == nil {
                    self.deed = deed
                } else {
                    appState.showToast(why, type: .error)
                }
            }
        }
    }

    /// The deed's screen is gone: what the server paid there flies off the card
    /// into the hero's header (Art, 2026-12-26: "after a task the coins and
    /// everything earned fly into the profile or the widget"). The gold to its
    /// counter, which catches up as the coins land; the XP to the medallion.
    /// The balance is written in the same breath as the coins leave, so the
    /// counter never shows the new sum before they arrive.
    private func bringHome() {
        let paid = haul
        haul = nil
        // The place has been played: what it costs and pays now is the server's to say.
        Task { @MainActor in await vm?.loadDeeds() }
        // It may have been the story's: its bubble moves on.
        Task { await StoryStore.shared.load(for: appState.currentCharacter) }
        guard let paid else { return }
        let flights = appState.currencyFlights
        let source = selection == nil ? Self.deedGround : WorldCardMetrics.figureAnchor
        Task { @MainActor in
            // The cover is still sliding away.
            try? await Task.sleep(for: .seconds(MotionConstants.fast))
            appState.applyAuthoritativeRewardState(
                gold: paid.gold, xp: paid.xp, leveledUp: paid.leveledUp, newLevel: paid.newLevel,
                statPointsAwarded: paid.statPointsAwarded, passivePointsAwarded: paid.passivePointsAwarded)
            flights.gain(.gold, amount: paid.deedGold, from: source)
            if paid.deedGold > 0 {
                try? await Task.sleep(for: .seconds(MotionConstants.flightSpoilStagger))
            }
            flights.carry(paid.spoils, from: source)
        }
    }

    // MARK: - Whoever walks there

    /// A finger on the land: somebody may be under it (`WorldFolk.touch`).
    private func meet(at point: CGPoint) -> Bool {
        guard opening == nil, darkness == nil,
              let answer = stage.folk.touch(at: point, zoom: Double(stage.pointsPerUnit)) else { return false }
        if !hasArrived {
            arrival?.cancel()
            hasArrived = true
        }
        HapticManager.light()
        switch answer {
        case .lamp:
            SFXManager.shared.play(.uiTap)
        case .thing(let thing):
            SFXManager.shared.play(thing.sound)
            begin(WorldMeeting(name: thing.name, line: thing.line), at: point)
        case .folk(let kind, let line, let claim):
            SFXManager.shared.play(kind.sound)
            WorldFolkMet.meet(kind.id)
            met = WorldFolkMet.all
            let next = WorldMeeting(kind: kind, name: kind.name, line: kind.lines[line % kind.lines.count])
            begin(next, at: point)
            if let claim { take(claim, for: next) }
        }
        return true
    }

    /// Whoever can be fought, and what the server asks for it. Nothing while the deeds are shut.
    private func fightOffer(_ meeting: WorldMeeting?) -> WorldDeedOffer? {
        guard meeting?.kind == .shadow else { return nil }
        return vm?.deeds?[WorldDeed.outline.id]
    }

    private func cardHeight(_ meeting: WorldMeeting?) -> CGFloat {
        WorldFolkCard.height + (fightOffer(meeting) == nil ? 0 : WorldFolkCard.fightRow)
    }

    private func begin(_ next: WorldMeeting, at point: CGPoint) {
        closeCard()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { meeting = next }
        guard let measured else { return }
        stage.keep(point, above: cardHeight(next) + measured.cardBottom, below: measured.heroBottom + LayoutConstants.spaceXL)
    }

    private func endMeeting() {
        guard meeting != nil else { return }
        stage.cardClosed()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { meeting = nil }
    }

    /// It has opened under his finger; what it held is the server's to say, and flies to his purse.
    private func take(_ id: String, for asked: WorldMeeting) {
        guard let vm, !vm.findsAreForShow else { return }
        Task { @MainActor in
            switch await vm.takeFind(id) {
            case .paid(let pay):
                let isUp = meeting?.id == asked.id
                if isUp { withAnimation(MotionConstants.sheetSpring) { meeting?.pay = pay } }
                let source = isUp ? WorldFolkCard.figureAnchor : Self.deedGround
                appState.applyAuthoritativeRewardState(gold: pay.gold, gems: pay.gems)
                appState.currencyFlights.gain(.gold, amount: pay.findGold, from: source)
                appState.currencyFlights.gain(.gems, amount: pay.findGems, from: source)
            case .gone:
                // Another day, or another hero of his: look again what lies about.
                await vm.loadFinds()
                stage.folk.lay(vm.finds)
            case .failed:
                if WorldFolkKind.named(id) == nil { stage.folk.shut(id) } else { stage.folk.coinIsBack(with: id) }
                appState.showToast(tr("It would not let go", "Оно не отпускает"), subtitle: tr("No connection. Try again", "Нет связи. Попробуй ещё раз"), type: .error)
            }
        }
    }

    /// The journal leads to him: close enough to poke.
    private func find(_ kind: WorldFolkKind) {
        tapSound()
        isJournalOpen = false
        endMeeting()
        guard let point = stage.folk.whereabouts(of: kind) else { return }
        stage.fly(.init(center: point, zoom: 1.9, duration: WorldStage.seconds.ride, cardHeight: 0))
    }

    private func tapSound() {
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    /// The place's page in the Book. Standing at a small place is enough to have it written down;
    /// a dungeon's page opens to whoever asks here, its keeper's stays under wax till the level.
    private func bookButton(_ place: LorePlace, isKnownOnSight: Bool = false, isCompact: Bool = false) -> some View {
        WorldBookLink(volume: bookVolume(place), isCompact: isCompact) {
            tapSound()
            LoreKnown.learn(place.entryId)
            bookLink = LoreLink(id: place.entryId)
        }
        .accessibilityHint("Opens this place in the Book")
        .onAppear { if isKnownOnSight { LoreKnown.learn(place.entryId) } }
    }

    /// The volume a place's page stands in, for the colour of its ribbon: trials
    /// and their keepers in the fifth, everything else on the land in the sixth,
    /// Places (`LoreVolume.volumes`).
    private func bookVolume(_ place: LorePlace) -> Int {
        if case .dungeon = place { return 4 }
        return 5
    }

    private func pick(_ pin: WorldPin, vm: DungeonSelectViewModel) {
        guard opening == nil else { return finishCeremony() }
        tapSound()
        if !hasArrived {
            arrival?.cancel()
            hasArrived = true
        }
        // The place whose card is up: the second tap puts it down.
        if selection?.key == pin.id { return closeCard() }
        switch pin.state {
        case .dragon:
            select(.dragon)
        case .unreachable:
            SFXManager.shared.play(.chainRattle)
            select(.landmark(pin.id))
        case .closed:
            SFXManager.shared.play(.chainRattle)
            select(.dungeon(pin.id))
        case .open, .risen:
            SFXManager.shared.play(.creatureGrowl)
            select(.dungeon(pin.id))
        case .cleared:
            select(.dungeon(pin.id))
        }
    }

    private func select(_ next: Selection, flies: Bool = true) {
        shownCard = next
        shownBoss = nil
        meeting = nil
        cardTurn += 1
        withAnimation(MotionConstants.sheetSpring) { selection = next }
        if flies { look(at: next, seconds: WorldStage.seconds.glance) }
    }

    private func dismissCard() {
        tapSound()
        closeCard()
    }

    private func closeCard() {
        guard selection != nil else { return }
        stage.cardClosed()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { selection = nil }
    }

    /// A point whose beast is out stands like a boss, on a boss's card.
    private func shape(of card: Selection) -> WorldFigureShape {
        if case .spot(let spot) = card, vm?.beasts[spot.name]?.unlocked == true { return .boss }
        return card.shape
    }

    private func look(at selection: Selection, seconds: Double) {
        switch selection {
        case .dungeon(let id):
            if let vm, let place = places(vm)[id] { look(at: place, seconds: seconds, over: .boss) }
        case .landmark(let id):
            if let place = WorldMap.place(for: id) { look(at: place, seconds: seconds, over: .boss) }
        case .dragon:
            look(at: WorldMap.dragon, seconds: seconds, over: .dragon)
        case .spot(let spot):
            look(at: spot.point, below: 52, seconds: seconds, over: shape(of: selection))
        }
    }

    /// `shape`: whose figure sticks out of the card; nil = no card.
    private func look(at place: WorldPlace, seconds: Double, over shape: WorldFigureShape?) {
        look(at: place.foot, below: 0, seconds: seconds, over: shape)
    }

    /// The point ends up above the card and its figure, or a little over the
    /// middle of the screen when there is no card. `below`: points to keep
    /// clear under it, for a marker's name.
    private func look(at point: CGPoint, below: CGFloat, seconds: Double, over shape: WorldFigureShape?) {
        var drop: CGFloat = 50
        var room: CGFloat = 0
        if let shape, let measured {
            room = measured.cardHeight(shape) + measured.cardBottom
            let overhang = measured.metrics.figure(shape) - measured.metrics.sill
            let clear = measured.size.height - room - overhang - LayoutConstants.spaceMS - below
            // The building keeps clear of the hero's header. On a short phone the building goes under
            // the figure, not under the header, but its foot stays above the card.
            let cardTop = measured.size.height - room - LayoutConstants.spaceMS
            let y = max(clear, min(measured.heroBottom + 150, cardTop))
            drop = (measured.size.height / 2 - y) / WorldStage.unit
        }
        stage.fly(.init(center: CGPoint(x: point.x, y: point.y + drop), zoom: 1,
                        duration: seconds, cardHeight: room))
    }

    /// The map circle: up to the whole world, and back down to where the hero is.
    private func toggleAtlas() {
        HapticManager.selection()
        if atlas.isOpen { return atlas.dive(into: .map) {} }
        finishCeremony()
        SFXManager.shared.play(.uiTap)
        arrival?.cancel()
        hasArrived = true
        stage.showsPins = true
        closeCard()
        endMeeting()
        atlas.open(from: .map)
    }

    private func backToHero(_ vm: DungeonSelectViewModel) {
        if opening != nil { finishCeremony() }
        tapSound()
        arrival?.cancel()
        hasArrived = true
        stage.showsPins = true
        if let id = vm.nextDungeonId { select(.dungeon(id), flies: false) }
        if let selection { look(at: selection, seconds: WorldStage.seconds.ride) }
    }

    private func leave() {
        SFXManager.shared.play(.uiTap)
        appState.mainPath = NavigationPath()
    }

    /// The camera goes in while the screen goes dark, then the screen changes
    /// in the dark. A camera move, not a press effect.
    private func dive(into place: WorldPlace, shade: Color, seconds: Double, then go: @escaping () -> Void) {
        dive(to: CGPoint(x: place.foot.x, y: place.foot.y - 75), shade: shade, seconds: seconds, then: go)
    }

    private func dive(to center: CGPoint, shade: Color, seconds: Double, then go: @escaping () -> Void) {
        guard darkness == nil else { return }
        HapticManager.medium()
        if !reduceMotion {
            stage.fly(.init(center: center, zoom: 0,
                            duration: seconds * 1.5, cardHeight: 0, isDive: true))
        }
        withAnimation(.easeIn(duration: reduceMotion ? MotionConstants.fast : seconds)) { darkness = shade }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(reduceMotion ? MotionConstants.fast : seconds))
            go()
            // Reset under the pushed screen; also the double-tap guard.
            try? await Task.sleep(for: .milliseconds(600))
            darkness = nil
            if let selection { look(at: selection, seconds: 0) }
        }
    }

    private func enter(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) {
        guard darkness == nil, let place = places(vm)[dungeon.id] else { return }
        SFXManager.shared.play(.dungeonDoorOpen)
        dive(into: place, shade: DarkFantasyTheme.bgAbyss, seconds: MotionConstants.normal) {
            vm.enterDungeon(dungeon)
        }
    }

    /// A tap on the city gate: in under the arch.
    private func enterCity() {
        guard opening == nil else { return finishCeremony() }
        guard darkness == nil else { return }
        arrival?.cancel()
        SFXManager.shared.play(.dungeonDoorOpen)
        dive(to: WorldMap.gateArch, shade: DarkFantasyTheme.bgAbyss, seconds: MotionConstants.normal) {
            appState.mainPath = NavigationPath()
        }
    }

    private func enterLair() {
        guard darkness == nil else { return }
        SFXManager.shared.play(.dragonBreath)
        dive(into: WorldMap.dragon, shade: DarkFantasyTheme.lairShade, seconds: MotionConstants.reward) {
            // Dark to dark: the lair opens black, so no slide.
            var cut = Transaction()
            cut.disablesAnimations = true
            withTransaction(cut) { appState.mainPath.append(AppRoute.dragonLair) }
        }
    }
}

// MARK: - Signpost

/// At the edge of the screen while the next fight or a quest's place is out of sight: who
/// waits, and which way. A view of its own: the posts move with every frame of a drag.
private struct WorldSignpostsView: View {
    let stage: WorldStage
    let goals: [QuestGoal]
    let boss: (QuestGoal) -> BossInfo?
    let onPick: (QuestGoal) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(stage.signposts) { post in
                if let goal = goals.first(where: { $0.id == post.id }) {
                    BeaconBubble(goal: goal, beacon: post, boss: boss(goal)) { onPick(goal) }
                }
            }
        }
    }
}

/// Circles a card has no room for fade until it is down.
struct StepsAway: ViewModifier {
    let isAway: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isAway ? 0 : 1)
            .allowsHitTesting(!isAway)
            .accessibilityHidden(isAway)
            .animation(reduceMotion ? nil : MotionConstants.snappy, value: isAway)
    }
}

// MARK: - Layout

private struct WorldLayout: Equatable {
    let size: CGSize
    let topInset: CGFloat
    let bottomInset: CGFloat

    /// The gold and XP in the line under a deed's button.
    static let deedPrizeIcon: CGFloat = 20
    /// The task and its button make a spot's card taller where the deeds are.
    static var deedGrew: CGFloat {
        WorldDeed.isAvailable ? WorldDeedPlate.height + WorldNotchRow.height + LayoutConstants.buttonHeightLG + LayoutConstants.spaceMS * 3 : 0
    }
    /// The way into the Book is a ribbon now, taller than the line it replaced.
    static let bookLinkGrew = WorldBookLink.height - LayoutConstants.touchMin

    /// About how tall each card stands: the camera and the shade under the
    /// card go by it, the card itself is as tall as its text.
    func cardHeight(_ shape: WorldFigureShape) -> CGFloat {
        switch shape {
        case .boss: return metrics.sill + 326 + Self.bookLinkGrew
        case .object: return metrics.sill + 146 + Self.deedGrew
        case .dragon: return metrics.sill + 184 + LayoutConstants.touchMin + Self.bookLinkGrew
        }
    }
    var metrics: WorldCardMetrics { WorldCardMetrics(screenHeight: size.height) }
    /// The panel has a frame of its own: it may stand lower than the safe area.
    var cardBottom: CGFloat { max(bottomInset - LayoutConstants.spaceMS, LayoutConstants.spaceMS) }

    /// The hero's header, as tall as on the hub: the medallion with its shield,
    /// three counters beside it.
    static let heroHeight = LayoutConstants.medallionSize + LayoutConstants.medallionShieldOverhang
    static let heroGap = LayoutConstants.spaceSM

    var headerTop: CGFloat { max(topInset, LayoutConstants.spaceMD) }
    var heroBottom: CGFloat { headerTop + Self.heroHeight }
    /// The first of the circles at the side.
    var navTop: CGFloat { heroBottom + Self.heroGap }
    var headerBottom: CGFloat { heroBottom }

    /// So many circles down the side end above a card of this height, clear of the
    /// cross at its corner.
    func fits(circles: Int, over card: CGFloat) -> Bool {
        let column = CGFloat(circles) * LayoutConstants.hudCircle + CGFloat(circles - 1) * LayoutConstants.spaceSM
        return navTop + column + LayoutConstants.spaceLG <= size.height - cardBottom - card
    }

    /// Where the signposts may stand: under the header, clear of the side
    /// buttons (their words end 24 pt right of them) and the screen's edge.
    var clearArea: CGRect {
        let top = headerBottom + 146
        return CGRect(x: 40, y: top, width: size.width - 56 - LayoutConstants.hudCircle - LayoutConstants.screenPadding * 2, height: max(0, size.height - top - 70))
    }
}
