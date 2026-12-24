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

    @State private var vm: DungeonSelectViewModel?
    @State private var stage = WorldStage()
    /// Whose card is up.
    @State private var selection: Selection?
    /// The last card shown, so it doesn't go blank on its way down.
    @State private var shownCard: Selection?
    /// The land whose mist is lifting right now.
    @State private var opening: String?
    @State private var ceremony: Task<Void, Never>?
    @State private var arrival: Task<Void, Never>?
    @State private var hasArrived = false
    /// Into a gate or the dragon's mouth: the colour the screen goes dark in.
    @State private var darkness: Color?
    @State private var dungeonHint: NPCHint?

    private enum Selection: Equatable {
        case dungeon(String), landmark(String), spot(WorldSpot), dragon

        static func == (a: Selection, b: Selection) -> Bool { a.key == b.key }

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
                    } else {
                        world(vm: vm, layout: layout)
                    }
                }
                header(layout: layout)
                (darkness ?? DarkFantasyTheme.bgAbyss)
                    .opacity(darkness == nil ? 0 : 1)
                    .allowsHitTesting(darkness != nil)
                    .accessibilityHidden(true)
            }
            .frame(width: layout.size.width, height: layout.size.height)
            .clipped()
            .ignoresSafeArea()
            .onAppear { stage.clearArea = layout.clearArea }
            .onChange(of: layout.size) { stage.clearArea = layout.clearArea }
        }
        .background(DarkFantasyTheme.worldDark.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .tutorialOverlay(steps: [.dungeonEntry])
        .contextualHint(dungeonHint, onCTA: {
            if dungeonHint?.id == "dungeon_low_hp" {
                appState.mainPath.append(AppRoute.hero)
            }
        }, bottomInset: WorldLayout.cardHeight)
        .task { await open() }
        .onAppear { AmbientManager.shared.setZone(.dungeon) }
        .onDisappear {
            finishCeremony()
            arrival?.cancel()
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
        stage.isStill = reduceMotion
        stage.onTouch = { touched() }
        refreshMist(model)
        if isFirst {
            vm = model
            if let next = model.nextDungeonId, let place = places(model)[next] { stage.stand(at: place) }
        }

        if !startCeremony(model) {
            if isFirst {
                arrive(model)
            } else if let selection {
                look(at: selection, seconds: 0)
            }
        }

        let next = model.nextDungeonId
        await model.loadProgress()
        guard !Task.isCancelled else { return }
        refreshMist(model)
        if !startCeremony(model), opening == nil, model.nextDungeonId != next, let id = model.nextDungeonId {
            // Fresher progress has opened more: that is where the hero stands.
            if let place = places(model)[id] { stage.stand(at: place) }
            if hasArrived, selection == next.map(Selection.dungeon) { select(.dungeon(id)) }
        }
        stage.signpostTarget = signpostTarget(model)
        updateDungeonHint()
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
            let state: WorldPin.State
            if !isOpen(dungeon, vm) {
                state = .closed(line: levelLine(dungeon))
            } else if defeated >= dungeon.totalBosses {
                state = .cleared
            } else {
                state = .open(line: "Boss \(defeated + 1) of \(dungeon.totalBosses)")
            }
            let isNext = opening == nil && dungeon.id == vm.nextDungeonId && defeated < dungeon.totalBosses
            return WorldPin(id: dungeon.id, name: dungeon.name, foot: place.foot, state: state, isNext: isNext)
        }
        for place in WorldMap.dungeons where WorldMap.landmarks.contains(place.id) && places[place.id] == nil {
            result.append(WorldPin(id: place.id, name: place.name, foot: place.foot, state: .unreachable, isNext: false))
        }
        let dragon = WorldMap.dragon
        result.append(WorldPin(id: dragon.id, name: dragon.name, foot: dragon.foot, state: .dragon, isNext: false))
        return result
    }

    private func signpostTarget(_ vm: DungeonSelectViewModel) -> CGPoint? {
        guard let id = vm.nextDungeonId, let place = places(vm)[id] else { return nil }
        return CGPoint(x: place.foot.x, y: place.foot.y - 70)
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
        look(at: start, seconds: 0, cardHeight: 0)
        let route = WorldRoute(WorldMap.route(from: start.stand, to: place.stand))
        let seconds = min(4.4, max(2, route.length / 260))
        ceremony = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(600))
                stage.walk(along: route, duration: seconds, isFollowed: true)
                SFXManager.shared.play(.footstepStone)
                try await Task.sleep(for: .seconds(seconds))
                look(at: place, seconds: WorldStage.seconds.glance, cardHeight: 0)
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
            stage.signpostTarget = signpostTarget(vm)
        }
        select(.dungeon(id))
        updateDungeonHint()
    }

    // MARK: - World

    @ViewBuilder
    private func world(vm: DungeonSelectViewModel, layout: WorldLayout) -> some View {
        WorldStageView(stage: stage, pins: WorldPins(
            stage: stage,
            pins: pins(vm),
            onPick: { pick($0, vm: vm) },
            onPickSpot: { spot in
                guard opening == nil else { return finishCeremony() }
                tapSound()
                select(.spot(spot))
            },
            onGround: { opening == nil ? closeCard() : finishCeremony() }
        ))
        .frame(width: layout.size.width, height: layout.size.height)

        scrims(layout: layout)

        WorldSignpostView(stage: stage, boss: nextBoss(vm), name: nextName(vm)) {
            tapSound()
            if let id = vm.nextDungeonId { select(.dungeon(id)) }
        }
        .opacity(selection == nil && opening == nil && hasArrived ? 1 : 0)
        .allowsHitTesting(selection == nil)

        sideButtons(vm: vm, layout: layout)

        if let card = shownCard {
            VStack {
                Spacer(minLength: 0)
                cardView(card, vm: vm)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.bottom, max(layout.bottomInset, LayoutConstants.spaceMD))
            }
            .frame(height: layout.size.height)
            .offset(y: selection == nil ? 60 : 0)
            .opacity(selection == nil ? 0 : 1)
            // Not `.disabled`: the plate would flash grey on the way in.
            .allowsHitTesting(selection != nil && darkness == nil)
            .accessibilityHidden(selection == nil)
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
            .frame(height: layout.cardTotal + 90)
            .opacity(selection == nil ? 0 : 1)
        }
        .frame(height: layout.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Header

    private func header(layout: WorldLayout) -> some View {
        ZStack {
            Text("Adventures")
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .subtleShadow()
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { leave() } label: {
                    Image("ui-back-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 21)
                }
                .buttonStyle(.forgedIcon(.round, size: WorldLayout.buttonSide))
                .accessibilityLabel("Go back")

                Spacer()

                if let vm {
                    Button {
                        tapSound()
                        vm.goToShop()
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Image("icon-stamina")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 30, height: 30)
                            Text("\(vm.stamina)/\(vm.maxStamina)")
                                .font(DarkFantasyTheme.worldLevel)
                                .foregroundStyle(DarkFantasyTheme.worldLine)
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
        .frame(height: WorldLayout.buttonSide)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, layout.headerTop)
    }

    /// The city and the whole world, one under the other.
    private func sideButtons(vm: DungeonSelectViewModel, layout: WorldLayout) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button { leave(toCity: true) } label: { sideIcon("icon-city") }
                .accessibilityLabel("To the city")
            Button { toggleWorld(vm) } label: { sideIcon(stage.isFar ? "rush2-map-hero" : "icon-map") }
                .accessibilityLabel(stage.isFar ? "Back to your hero" : "See the whole world")
        }
        .buttonStyle(.forgedIcon(.round, size: WorldLayout.buttonSide))
        .padding(.top, layout.headerBottom + LayoutConstants.spaceMS)
        .padding(.trailing, LayoutConstants.screenPadding)
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topTrailing)
    }

    private func sideIcon(_ name: String) -> some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 30, height: 30)
    }

    // MARK: - Card

    @ViewBuilder
    private func cardView(_ card: Selection, vm: DungeonSelectViewModel) -> some View {
        switch card {
        case .dungeon(let id):
            if let dungeon = vm.dungeons.first(where: { $0.id == id }) { dungeonCard(dungeon, vm: vm) }
        case .landmark(let id):
            plainCard(WorldMap.place(for: id)?.name ?? "", (WorldMap.lore[id].map { $0 + " " } ?? "") + "No road leads here yet.")
        case .spot(let spot):
            plainCard(spot.name, spot.line)
        case .dragon:
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                plainCard(WorldMap.dragon.name, "He has never lost a throw. Four heroes, one of each class.",
                          ink: DarkFantasyTheme.lairSpark)
                Button("Look inside") { enterLair() }
                    .buttonStyle(.secondary)
            }
        }
    }

    private func plainCard(_ title: String, _ line: String, ink: Color = DarkFantasyTheme.worldInk) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(DarkFantasyTheme.worldName)
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .subtleShadow()
            Text(line)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func dungeonCard(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> some View {
        let isClosed = !isOpen(dungeon, vm)
        let defeated = vm.defeatedCount(for: dungeon)
        let isCleared = !isClosed && defeated >= dungeon.totalBosses

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                Text(dungeon.name)
                    .font(DarkFantasyTheme.worldName)
                    .foregroundStyle(isClosed ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.worldInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .subtleShadow()
                Spacer(minLength: 0)
                Text(levelLine(dungeon))
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                    .fixedSize()
            }
            .accessibilityElement(children: .combine)

            if isClosed {
                Text(WorldMap.lore[dungeon.id] ?? dungeon.description)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, LayoutConstants.spaceMS)
                sealRow(dungeon, vm: vm)
                    .padding(.bottom, LayoutConstants.spaceMS)
            } else {
                Text(statusLine(dungeon, isCleared: isCleared, defeated: defeated, vm: vm))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.worldLine)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.bottom, LayoutConstants.spaceMS)
                WorldBossRow(bosses: dungeon.bosses, defeated: defeated)
                    .padding(.bottom, LayoutConstants.spaceMS)
            }

            if isClosed {
                // Never a dead button: it leads to the dungeon that opens this one.
                let next = vm.nextDungeonId.flatMap { id in vm.dungeons.first { $0.id == id } }
                Button("Go to \(next?.name ?? "the gate")") {
                    tapSound()
                    if let next { select(.dungeon(next.id)) }
                }
                .buttonStyle(.ghost)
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
    }

    /// What opens a closed dungeon, next to its seal.
    private func sealRow(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> some View {
        let lines = sealLines(dungeon, vm: vm)
        return HStack(spacing: LayoutConstants.spaceMS) {
            Image("gate-seal-locked")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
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
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func sealLines(_ dungeon: DungeonInfo, vm: DungeonSelectViewModel) -> (how: String, left: String?) {
        guard let index = vm.dungeons.firstIndex(where: { $0.id == dungeon.id }), index > 0 else {
            return ("Opens at level \(dungeon.minLevel)", nil)
        }
        let before = vm.dungeons[index - 1]
        let how = before.bosses.last.map { "Opens when \($0.name) falls" } ?? "Opens after \(before.name)"
        let now = vm.dungeons.firstIndex { $0.id == vm.nextDungeonId } ?? 0
        let left = index - now
        return (how, left > 1 ? "Last boss of \(before.name) · \(left) dungeons to clear" : "Last boss of \(before.name)")
    }

    private func levelLine(_ dungeon: DungeonInfo) -> String {
        dungeon.maxLevel > dungeon.minLevel
            ? "Lv. \(dungeon.minLevel)–\(dungeon.maxLevel)"
            : "Lv. \(dungeon.minLevel)"
    }

    private func statusLine(_ dungeon: DungeonInfo, isCleared: Bool,
                            defeated: Int, vm: DungeonSelectViewModel) -> String {
        if isCleared {
            return dungeon.id == vm.dungeons.last?.id ? "Cleared. Only the dragon is left" : "Cleared. The road goes on"
        }
        guard dungeon.bosses.indices.contains(defeated) else { return "The way is open" }
        return "\(dungeon.bosses[defeated].name) guards the way"
    }

    private func nextBoss(_ vm: DungeonSelectViewModel) -> BossInfo? {
        guard let dungeon = vm.dungeons.first(where: { $0.id == vm.nextDungeonId }) else { return nil }
        let defeated = vm.defeatedCount(for: dungeon)
        return dungeon.bosses.indices.contains(defeated) ? dungeon.bosses[defeated] : dungeon.bosses.last
    }

    private func nextName(_ vm: DungeonSelectViewModel) -> String {
        vm.dungeons.first { $0.id == vm.nextDungeonId }?.name ?? "the next dungeon"
    }

    // MARK: - Actions

    private func tapSound() {
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    private func pick(_ pin: WorldPin, vm: DungeonSelectViewModel) {
        guard opening == nil else { return finishCeremony() }
        tapSound()
        if !hasArrived {
            arrival?.cancel()
            hasArrived = true
        }
        switch pin.state {
        case .dragon: select(.dragon)
        case .unreachable: select(.landmark(pin.id))
        case .cleared, .open, .closed: select(.dungeon(pin.id))
        }
    }

    private func select(_ next: Selection, flies: Bool = true) {
        shownCard = next
        withAnimation(MotionConstants.sheetSpring) { selection = next }
        if flies { look(at: next, seconds: WorldStage.seconds.glance) }
    }

    private func closeCard() {
        guard selection != nil else { return }
        stage.cardClosed()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { selection = nil }
    }

    private func look(at selection: Selection, seconds: Double) {
        switch selection {
        case .dungeon(let id):
            if let vm, let place = places(vm)[id] { look(at: place, seconds: seconds) }
        case .landmark(let id):
            if let place = WorldMap.place(for: id) { look(at: place, seconds: seconds) }
        case .dragon:
            look(at: WorldMap.dragon, seconds: seconds)
        case .spot(let spot):
            stage.fly(.init(center: CGPoint(x: spot.point.x, y: spot.point.y + 90), zoom: 1,
                            duration: seconds, cardHeight: WorldLayout.cardHeight))
        }
    }

    /// The building ends up above the card.
    private func look(at place: WorldPlace, seconds: Double, cardHeight: CGFloat = WorldLayout.cardHeight) {
        stage.fly(.init(center: CGPoint(x: place.foot.x, y: place.foot.y + 50), zoom: 1,
                        duration: seconds, cardHeight: cardHeight))
    }

    private func toggleWorld(_ vm: DungeonSelectViewModel) {
        if opening != nil { finishCeremony() }
        tapSound()
        arrival?.cancel()
        hasArrived = true
        stage.showsPins = true
        if stage.isFar {
            if let id = vm.nextDungeonId { select(.dungeon(id), flies: false) }
            if let selection { look(at: selection, seconds: WorldStage.seconds.ride) }
        } else {
            closeCard()
            stage.showAll(duration: WorldStage.seconds.ride)
        }
    }

    private func leave(toCity: Bool = false) {
        SFXManager.shared.play(.uiTap)
        if toCity {
            appState.mainPath = NavigationPath()
        } else if !appState.mainPath.isEmpty {
            appState.mainPath.removeLast()
        }
    }

    /// The camera goes in while the screen goes dark, then the screen changes
    /// in the dark. A camera move, not a press effect.
    private func dive(into place: WorldPlace, shade: Color, seconds: Double, then go: @escaping () -> Void) {
        guard darkness == nil else { return }
        HapticManager.medium()
        if !reduceMotion {
            stage.fly(.init(center: CGPoint(x: place.foot.x, y: place.foot.y - 75), zoom: 0,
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

/// At the edge of the screen while the next fight is out of sight: who waits,
/// and which way.
private struct WorldSignpostView: View {
    let stage: WorldStage
    let boss: BossInfo?
    let name: String
    let action: () -> Void

    var body: some View {
        if let post = stage.signpost {
            Button(action: action) {
                ZStack {
                    SignpostTip()
                        .fill(DarkFantasyTheme.gold)
                        .overlay(SignpostTip().stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1.5))
                        .frame(width: 20, height: 13)
                        .offset(y: -25)
                        .rotationEffect(.radians(post.angle))
                    if let boss {
                        BossArtImage(boss: boss, kind: .portrait, style: .lit, contentMode: .fill)
                            .frame(width: 34, height: 34)
                            .clipShape(Circle())
                    }
                    Circle()
                        .strokeBorder(DarkFantasyTheme.gold, lineWidth: 2.5)
                        .frame(width: 38, height: 38)
                }
                .background(Circle().fill(DarkFantasyTheme.worldDock).frame(width: 36, height: 36))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 2)
                .frame(width: 60, height: 60)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show \(name)")
            .position(post.position)
        }
    }
}

private struct SignpostTip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

// MARK: - Layout

private struct WorldLayout: Equatable {
    let size: CGSize
    let topInset: CGFloat
    let bottomInset: CGFloat

    static let buttonSide: CGFloat = 48
    /// Name, lore, seal, button: the tallest card.
    static let cardHeight: CGFloat = 226

    var headerTop: CGFloat { max(topInset, LayoutConstants.spaceMD) }
    var headerBottom: CGFloat { headerTop + Self.buttonSide }
    var cardTotal: CGFloat { Self.cardHeight + max(bottomInset, LayoutConstants.spaceMD) }

    /// Where the signpost may stand: under the header, clear of the side
    /// buttons and the screen's edge.
    var clearArea: CGRect {
        let top = headerBottom + 150
        return CGRect(x: 40, y: top, width: size.width - 80, height: max(0, size.height - top - 70))
    }
}
