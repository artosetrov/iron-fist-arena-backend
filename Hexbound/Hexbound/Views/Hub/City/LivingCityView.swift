import SwiftUI

// MARK: - The living city

/// The hub's city (2026-12-23, Art: "make the hub in the same style, animated,
/// with relief, a mountain, small events besides the buildings; the mine is a
/// quarry, the market is a square with a fountain; the castle wall stays at the
/// bottom, the moon and the clouds in parallax, different weather; dark, nasty,
/// cool"; canvas "Hexbound — живой город"). One painting, brought to life by
/// `CityRenderer`; the panning is a system scroll view (`CityStageController`);
/// what stands where is `CityMap`.
///
/// Replaced `CityMapView`: a flat ground with ten building sprites on it.
struct LivingCityView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let stage: CityStage
    /// Off while another screen lies over the hub.
    let isActive: Bool
    /// The hub's round buttons, on screen: the quests' bubbles keep clear of them.
    let rail: CGRect
    /// Where the quest book sends the hero.
    let goals: [QuestGoal]
    let onQuest: (QuestGoal) -> Void
    let onOpen: (CityBuilding) -> Void
    /// Out through the painted gate.
    let onGate: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var note: Note?
    /// The last note shown, so it doesn't go blank on its way out.
    @State private var shownNote: Note?
    @State private var noteTimer: Task<Void, Never>?
    @State private var pressed: String?
    /// The resident being talked to. What was asked is `NPCTalkPanel`'s.
    @State private var talk: Talk?

    private struct Talk: Equatable {
        let walker: String
        let name: String
        let line: String
        /// Two talks with the same resident are two talks.
        let turn: Int
    }

    /// The hero's glove is still in the Thief's bag; nil until the server has said.
    @State private var thiefHasGlove: Bool?
    @State private var isTakingGlove = false

    /// The Book, opened at the entry a resident spoke of.
    @State private var bookLink: LoreLink?

    private struct Note: Equatable {
        let title: String
        let line: String
        /// The line the narrator's recording is filed under.
        let english: String
        /// Who or what tells it; the sky has no picture.
        var picture: Picture?
    }

    /// The teller of a note, close up over its words.
    private struct Picture: Equatable {
        let asset: String
        /// Its lower edge cuts it and has to melt into the dark.
        let isCutBelow: Bool

        /// A resident is drawn to the waist and cut there.
        static func resident(_ id: String) -> Picture {
            Picture(asset: CityTalk.portrait(ofWalker: id), isCutBelow: true)
        }

        /// A painted thing stands whole, unless its picture runs off below.
        static func place(_ spot: CitySpot) -> Picture {
            Picture(asset: spot.art, isCutBelow: spot.isCutBelow)
        }
    }

    /// Counts the notes, so that each one rises and is typed anew.
    @State private var noteTurn = 0
    @State private var noteTyping = NPCTyping()

    /// The glide from the market to the arena plays once per launch.
    @MainActor private static var hasArrived = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            CityStageView(stage: stage, signs: CitySigns(
                stage: stage, signs: signs, goals: showsMarks ? goals : [], pressed: pressed,
                onTap: { tapped(at: $0) },
                onOpen: { $0 == CityMap.gateID ? leave() : open($0) },
                onPickGoal: enter
            ))
            // The guided tutorial lights a building: this reports its frame.
            if let frame = stage.guideFrame, let focus = GuideManager.shared.hubFocus {
                Color.clear
                    .frame(width: frame.width, height: frame.height)
                    .guideAnchor(focus == "shop" ? GuideAnchorID.hubShop : GuideAnchorID.hubArena)
                    .id(focus)
                    .position(x: frame.midX, y: frame.midY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            CityBeaconsView(stage: stage, goals: goals, onPick: onQuest)
                .opacity(showsBeacons ? 1 : 0)
                .allowsHitTesting(showsBeacons)
                .accessibilityHidden(!showsBeacons)
            noteView
            if let talk { talkView(talk) }
        }
        .onAppear { appeared() }
        .onChange(of: beaconTargets, initial: true) { _, targets in stage.beaconTargets = targets }
        .onChange(of: rail, initial: true) { _, rail in stage.rail = rail }
        .onDisappear {
            noteTimer?.cancel()
            if talk != nil || note != nil { NPCVoice.shared.stop() }
            stage.isTalking = false
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
        .task(id: gloveAsker) { await askAboutGlove() }
        .onChange(of: isActive) { _, active in
            stage.isPaused = !active
            if !active { hideNote(); endTalk() }
        }
        .onChange(of: reduceMotion) { _, still in stage.isStill = still }
        .onChange(of: heroLevel) { refreshMist(lifts: true) }
        .onChange(of: appState.pendingBuildingUnlocks) { old, new in unlocked(old: old, new: new) }
        .onChange(of: GuideManager.shared.hubFocus) { followGuide(seconds: MotionConstants.normal) }
        .task(id: GuideManager.shared.hubFocus) {
            // Again once the screen has settled: the veil's hole must fit.
            guard GuideManager.shared.hubFocus != nil else { return }
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            followGuide(seconds: 0)
        }
    }

    // MARK: - The quests' places

    /// Not over a talk, a note or the guided tutorial, which lights one place alone.
    private var showsBeacons: Bool { isActive && showsMarks }

    private var showsMarks: Bool {
        talk == nil && note == nil && !GuideManager.shared.isRunning && GuideManager.shared.hubFocus == nil
    }

    /// A tap on a bubble that stands on its house: in, and the ribbon says what to do there.
    private func enter(_ goal: QuestGoal) {
        guard let id = goal.building else { return onQuest(goal) }
        appState.tellJobs(of: goal)
        open(id)
    }

    private var beaconTargets: [BeaconTarget] {
        goals.compactMap { goal in
            guard let point = goal.building == nil ? CityMap.gate : goal.building.flatMap(CityMap.sign(of:)) else { return nil }
            return BeaconTarget(id: goal.id, point: point, captionWidth: goal.captionWidth)
        }
    }

    // MARK: - Arriving

    private func appeared() {
        stage.isStill = reduceMotion
        stage.isPaused = !isActive
        stage.onTouch = { hideNote() }
        stage.onStorm = { SFXManager.shared.play(.rainAmbient) }
        stage.onStrike = { SFXManager.shared.play(.thunderRumble) }
        stage.onOmen = { HapticManager.heavy() }
        #if DEBUG
        CityPreviewView.ask = { show($0) }
        CityPreviewView.fly = { stage.fly(.init(center: CGPoint(x: $0, y: CityMap.size.height / 2), duration: 0)) }
        #endif
        // Half a sign: letters of about 10 pt, the iron straps.
        stage.signs = signs.map { ($0.hook.x, CGFloat($0.label.count) * 5 + 26) }
        refreshMist(lifts: false)
        let isFirst = !Self.hasArrived
        Self.hasArrived = true
        if GuideManager.shared.hubFocus != nil {
            followGuide(seconds: 0)
        } else if isFirst, !reduceMotion, !GuideManager.shared.isRunning {
            let middle = CityMap.size.height / 2
            stage.fly(.init(center: CGPoint(x: 720, y: middle), duration: 0))
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                guard note == nil, GuideManager.shared.hubFocus == nil else { return }
                stage.fly(.init(center: CGPoint(x: CityMap.home, y: middle), duration: 2.6))
            }
        }
    }

    /// The guide's "go to the Arena" (or the Shop) step brings it to the middle.
    private func followGuide(seconds: Double) {
        let box = GuideManager.shared.hubFocus.flatMap { CityMap.guideBox(of: $0) }
        stage.guideBox = box
        if let box {
            stage.fly(.init(center: CGPoint(x: box.midX, y: CityMap.size.height / 2), duration: seconds))
        }
    }

    // MARK: - Closed places

    private var heroLevel: Int { appState.currentCharacter?.level ?? 1 }

    private func isLocked(_ building: CityBuilding) -> Bool {
        building.route == nil || !BuildingUnlockConfig.isUnlocked(building.id, characterLevel: heroLevel)
    }

    /// A place waiting for its ceremony stays in the mist until then.
    private func refreshMist(lifts: Bool) {
        for building in cityBuildings {
            let isClosed = isLocked(building) || appState.pendingBuildingUnlocks.contains(building.id)
            stage.setMist(building.id, isClosed: isClosed, lifts: lifts)
        }
    }

    /// The ceremony for a place has begun over the city: go there under it, and
    /// blow its mist away when the ceremony is done.
    private func unlocked(old: [String], new: [String]) {
        guard let id = old.first(where: { !new.contains($0) }), let sign = CityMap.sign(of: id) else {
            refreshMist(lifts: true)
            return
        }
        stage.fly(.init(center: CGPoint(x: sign.x, y: CityMap.size.height / 2), duration: MotionConstants.reward))
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            refreshMist(lifts: true)
        }
    }

    // MARK: - Taps

    private func tapped(at point: CGPoint) {
        // A tap anywhere on the city ends a talk; a tap on a resident starts the next one.
        let hit = stage.hit(at: point)
        if talk != nil {
            endTalk()
            guard case .some(.walker) = hit else { return }
        }
        switch hit {
        case .building(let id):
            open(id)
        case .walker(let walker):
            stage.startle(walker)
            if CityTalk.topics(for: walker.id).isEmpty {
                tell(walker.name, walker.line, picture: .resident(walker.id))
            } else {
                begin(walker)
            }
        case .spot(let spot):
            tell(spot.name, spot.line, picture: .place(spot))
        case .gate:
            leave()
        case .moon:
            stage.turnWeather()
            tell(stage.weather.name, stage.weather.line)
        case nil:
            hideNote()
        }
    }

    /// Out through the gate, by its sign or by the gate itself.
    private func leave() {
        hideNote()
        endTalk()
        press(CityMap.gateID)
        onGate()
    }

    private func open(_ id: String) {
        guard let building = cityBuildings.first(where: { $0.id == id }) else { return }
        hideNote()
        endTalk()
        guard !isLocked(building) else {
            HapticManager.light()
            let level = BuildingUnlockConfig.requiredLevel(for: id)
            appState.lockedPlace = LockedPlace(
                id: id,
                name: building.label.capitalized,
                art: SealedArt.name(for: building.imageName) ?? building.imageName,
                requiredLevel: level,
                condition: level == nil ? tr("Not available yet", "Пока недоступно") : nil,
                description: PlaceLore.building(id)
            )
            return
        }
        HapticManager.medium()
        SFXManager.shared.play(.doorCreak)
        press(id)
        onOpen(building)
    }

    /// The sign lights up under the finger.
    private func press(_ id: String) {
        pressed = id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            pressed = nil
        }
    }

    // MARK: - The note

    private func tell(_ title: String, _ line: String, picture: Picture? = nil) {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        let next = Note(title: language.city(title), line: language.city(line), english: line, picture: picture)
        noteTurn += 1
        shownNote = next
        withAnimation(.easeOut(duration: MotionConstants.fast)) { note = next }
        say(line, after: title)
        noteTimer?.cancel()
        #if DEBUG
        // The pictures' walk photographs a note late: there it stays.
        if CityPreviewView.mode == "1" { return }
        #endif
        noteTimer = Task { @MainActor in
            // Long enough for the narrator to finish the longest line.
            try? await Task.sleep(for: .seconds(6.5))
            guard !Task.isCancelled else { return }
            hideNote()
        }
    }

    private func hideNote() {
        guard note != nil else { return }
        noteTimer?.cancel()
        NPCVoice.shared.stop()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { note = nil }
    }

    /// What somebody in the city has to say, over the wall. A place or a resident tells it
    /// under its own picture (Art, 2026-12-26: "where is the fountain when you tap it").
    private var noteView: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let picture = shownNote?.picture {
                // Still: nothing may breathe on under a note that has gone.
                TalkPortrait(asset: picture.asset, beat: "", height: 176,
                             fade: picture.isCutBelow ? TalkPortrait.waistFade : 0, isAlive: false)
                    .id(noteTurn)
                    .padding(.bottom, picture.isCutBelow ? 0 : LayoutConstants.spaceXS)
            }
            if let shownNote {
                // The narrator speaks, not the place: no tail.
                NPCSpokenLine(line: NPCLine(shownNote.line, spoken: [shownNote.english], language: language, turn: noteTurn),
                              typing: noteTyping, isNarrated: true)
                    .npcBubble(name: shownNote.title)
                    .padding(.top, LayoutConstants.npcNamePlateHeight / 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, 70)
        // Clear of the Adventures button.
        .padding(.bottom, LayoutConstants.safeAreaBottom + 84)
        .background {
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.worldDock.opacity(0), location: 0),
                .init(color: DarkFantasyTheme.worldDock.opacity(0.86), location: 0.36),
                .init(color: DarkFantasyTheme.worldDock.opacity(0.94), location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .opacity(note == nil ? 0 : 1)
        .offset(y: note == nil && !reduceMotion ? 20 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    #if DEBUG
    /// The pictures' walk asks in a finger's stead (`CityPreviewView`).
    private func show(_ ask: CityPreviewView.Ask) {
        endTalk()
        switch ask {
        case .nobody:
            hideNote()
        case .spot(let id):
            guard let spot = CityMap.spots.first(where: { $0.id == id }) else { return }
            tell(spot.name, spot.line, picture: .place(spot))
        case .walker(let id):
            guard let walker = CityWalker.named(id) else { return }
            begin(walker)
        }
    }
    #endif

    // MARK: - Talk

    private func begin(_ walker: CityWalker) {
        hideNote()
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        noteTurn += 1
        stage.isTalking = true
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            let line = walker.id == "thief" && thiefHasGlove == false ? CityTalk.thiefAfter : walker.line
            talk = Talk(walker: walker.id, name: walker.name, line: line, turn: noteTurn)
        }
    }

    /// The narrator, out loud; with VoiceOver on, by VoiceOver alone.
    private func say(_ line: String, after name: String) {
        if UIAccessibility.isVoiceOverRunning {
            let words = [name, line].map(language.city)
            AccessibilityNotification.Announcement(words.joined(separator: ". ")).post()
        } else {
            NPCVoice.shared.speak(line, in: language)
        }
    }

    private func endTalk() {
        guard talk != nil else { return }
        NPCVoice.shared.stop()
        stage.isTalking = false
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = nil }
    }

    /// A resident over the wall; the hub's own things step aside meanwhile (`CityStage.isTalking`).
    private func talkView(_ talk: Talk) -> some View {
        NPCTalkPanel(portrait: CityTalk.portrait(ofWalker: talk.walker), name: talk.name, greeting: talk.line,
                     topics: { talk.walker == "thief" ? CityTalk.thiefTopics(hasGlove: thiefHasGlove) : CityTalk.topics(for: talk.walker) },
                     bottomInset: LayoutConstants.safeAreaBottom,
                     onBook: { bookLink = LoreLink(id: $0) },
                     isQuest: talk.walker == "thief" && thiefHasGlove == true && talk.line != CityTalk.thiefAfter,
                     onDeed: perform)
            .id(talk.turn)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - The Thief's bag

    /// Who may ask for the glove: a hero the tavern is open to, on the city's own screen.
    private var gloveAsker: String? {
        guard isActive, let hero = appState.currentCharacter,
              BuildingUnlockConfig.isUnlocked("tavern", characterLevel: hero.level) else { return nil }
        return hero.id
    }

    private func askAboutGlove() async {
        // Given back is given back: it is not asked again.
        guard gloveAsker != nil, thiefHasGlove != false else { return }
        guard let said = await TavernGifts.load(), !Task.isCancelled else { return }
        thiefHasGlove = said.glove?.ready
    }

    private func perform(_ deed: String) {
        switch CityTalk.ThiefDeed(rawValue: deed) {
        case .glove: takeGlove()
        case .tavern: open("tavern")
        case nil: break
        }
    }

    /// He has said "take it"; the server puts it in the bag, the ribbon says what it was.
    private func takeGlove() {
        guard !isTakingGlove, let characterId = appState.currentCharacter?.id else { return }
        isTakingGlove = true
        Task { @MainActor in
            defer { isTakingGlove = false }
            guard let glove = await TavernGifts.takeGlove(characterId: characterId) else {
                appState.showToast(language("He would not let go of it", "Не отпускает"),
                                   subtitle: language("Try again", "Попробуй ещё раз"), type: .error)
                await askAboutGlove()
                return
            }
            thiefHasGlove = false
            HapticManager.success()
            SFXManager.shared.play(.uiRewardClaim)
            appState.showToast(glove.name, subtitle: glove.isShard ? language("Your bag is full: a shard", "Сумка полна: осколок")
                                                                    : language("In your bag", "В сумке"), type: .reward)
            _ = await InventoryService(appState: appState).loadInventory()
        }
    }

    // MARK: - Signs

    private var signs: [CitySign] {
        let buildings = cityBuildings
        let badges = filteredBadges(for: buildings)
        // The hub's own chain; the book's quests have their bubbles.
        let marked = Set(goals.compactMap(\.building))
        let questTarget = questTargetBuildingId.flatMap { marked.contains($0) ? nil : $0 }
        let places: [CitySign] = buildings.compactMap { building in
            guard let hook = CityMap.sign(of: building.id), let body = CityMap.body(of: building.id) else { return nil }
            let locked = isLocked(building)
            let level = BuildingUnlockConfig.requiredLevel(for: building.id)
            return CitySign(
                id: building.id, label: building.label, hook: hook, body: body,
                badge: locked ? .none : (badges[building.id] ?? .none),
                lockedLine: locked ? (level.map { tr("LV \($0)", "УР \($0)") } ?? tr("Soon", "Скоро")) : nil,
                hasQuest: !locked && building.id == questTarget
            )
        }
        // The way out is never closed and nothing waits there.
        let gate = CitySign(id: CityMap.gateID, label: tr("Adventures", "Приключения"), hook: CityMap.gateSign, body: CityMap.gateBody,
                            badge: .none, lockedLine: nil, hasQuest: false)
        return places + [gate]
    }

    // MARK: - Quest → Building mapping (matches backend TUTORIAL_QUESTS)
    /// Maps quest IDs to the building they direct the player to
    private static let questBuildingMap: [String: String] = [
        "equip_gear": "shop",
        "win_3_pvp": "arena",
        "first_dungeon": "dungeon",
        "start_mining": "gold-mine",
        "try_tavern": "tavern",
        "explore_endgame": "battlepass",
        "join_guild": "guild-hall",
    ]

    /// Returns the building ID that has an active (incomplete) tutorial quest
    private var questTargetBuildingId: String? {
        if let door = FaceDoorStore.shared.signedBuilding(for: appState.currentCharacter) { return door }
        let quests = TutorialManager.shared.tutorialQuests
        for quest in quests {
            if (!quest.isCompleted || !quest.rewardClaimed),
               let buildingId = Self.questBuildingMap[quest.questId] {
                return buildingId
            }
        }
        return nil
    }

    // MARK: - W2.D5 Badge Pipeline

    /// Compute ALL raw badges for the unlocked buildings, then run the cap-3
    /// priority filter so the hub never renders more than three simultaneous
    /// red critical pills at once.
    ///
    /// Input order matters: ties in the cap-3 sort are resolved left-to-right
    /// in the building list, which matches the hub's layout order.
    private func filteredBadges(for buildings: [CityBuilding]) -> [String: BuildingBadge] {
        let raw: [(id: String, badge: BuildingBadge)] = buildings.compactMap { building in
            guard !isLocked(building) else { return nil }
            let badge = badgeFor(building)
            guard badge.shouldShow else { return nil }
            return (building.id, badge)
        }
        return BuildingBadge.applyCap(raw)
    }

    /// Raw badge for a single building (pre-cap). Returns `.none` when the
    /// building has nothing worth surfacing right now.
    ///
    /// W2.D5 priorities (per design doc W2_D5_BADGE_PRIORITY_DESIGN.md):
    ///   - `.critical` — claimable rewards (achievements, battlepass, gold
    ///     mine ready) + urgent social state (unread msgs / incoming duels).
    ///   - `.info`     — free attempts remaining, passive social counters.
    ///   - Dungeon "X bosses left" badge REMOVED — it's metadata, not a
    ///     call to action.
    ///
    /// Severity scales with count so the cap-3 filter prefers the building
    /// with the most rewards waiting when it has to downgrade.
    private func badgeFor(_ building: CityBuilding) -> BuildingBadge {
        switch building.id {

        // Arena — free PvP fights remaining. Useful but not urgent.
        case "arena":
            let used = appState.currentCharacter?.freePvpToday ?? 0
            let limit = cache.gameConfig?.freePvpPerDay ?? AppConstants.freePvpPerDay
            let remaining = limit - used
            guard remaining > 0 else { return .none }
            return .info("FREE \(remaining)", severity: 10 + remaining)

        // Achievements — unclaimed rewards. Actionable → critical.
        case "achievements":
            let claimable = cache.achievements.filter(\.canClaim).count
            guard claimable > 0 else { return .none }
            return .critical("\(claimable)", severity: 50 + claimable * 5)

        // Battle Pass — time-limited season rewards. Highest severity class
        // because tier expiration is the most expensive miss.
        case "battlepass":
            guard let bp = cache.battlePassData else { return .none }
            let claimable = (bp.freeRewards + bp.premiumRewards).filter {
                !$0.claimed && $0.level <= bp.currentLevel && ($0.track == "free" || bp.hasPremium)
            }.count
            guard claimable > 0 else { return .none }
            return .critical("\(claimable)", severity: 60 + claimable * 5)

        // Gold Mine — slots ready to collect. Actionable → critical.
        case "gold-mine":
            let ready = cache.goldMineSlots.filter { $0.resolvedStatus() == .ready }.count
            guard ready > 0 else { return .none }
            return .critical("READY", severity: 40 + ready * 2)

        // Guild Hall — priority depends on social state (see helper).
        case "guild-hall":
            return buildGuildHallBadge()

        // Dungeon — W2.D5: badge REMOVED. "X bosses left" is metadata, not a
        // signal the player can act on differently based on the number.

        default:
            return .none
        }
    }

    /// Guild Hall scales by what's actually waiting:
    ///   - Unread messages or incoming challenges → `.critical` (social
    ///     interaction is time-sensitive).
    ///   - Pending friend requests → `.info` (passive, no expiration pressure).
    ///     Revenges are not counted: they are taken in the Arena, and the hall
    ///     showed "5" with nothing inside (audit 2026-12-23, L15).
    ///   - Nothing → `.none`.
    private func buildGuildHallBadge() -> BuildingBadge {
        guard let social = cache.socialStatus else { return .none }

        let unreadMsg  = social.unreadMessages
        let challenges = social.pendingChallenges
        let friendReq  = social.pendingRequests

        // Critical tier — someone is waiting for a response RIGHT NOW.
        if unreadMsg > 0 || challenges > 0 {
            let total = unreadMsg + challenges
            return .critical("\(total)", severity: 55 + total * 3)
        }

        // Info tier — passive social state, no response deadline.
        if friendReq > 0 {
            return .info("\(friendReq)", severity: 15 + friendReq)
        }

        return .none
    }
}

// MARK: - Bubbles

/// A view of its own: the bubbles move with every frame of a drag.
private struct CityBeaconsView: View {
    let stage: CityStage
    let goals: [QuestGoal]
    let onPick: (QuestGoal) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(stage.beacons) { beacon in
                if let goal = goals.first(where: { $0.id == beacon.id }) {
                    BeaconBubble(goal: goal, beacon: beacon) { onPick(goal) }
                }
            }
        }
    }
}

// MARK: - Signs over the city

/// One place's sign, as the city shows it.
struct CitySign: Identifiable, Equatable {
    let id: String
    let label: String
    /// City units: where the chains hang from, and the painted building.
    let hook: CGPoint
    let body: CGRect
    let badge: BuildingBadge
    /// What opens it; nil = open.
    let lockedLine: String?
    let hasQuest: Bool
}

/// The hanging signs, laid out once over the painting; the scroll view moves
/// them. One tap area for the whole city: `CityStage.hit` knows who stands
/// where, a walker in front of a building included.
private struct CitySigns: View {
    let stage: CityStage
    let signs: [CitySign]
    /// A bubble stands on every place a quest leads to; the lands' ones in the gate.
    let goals: [QuestGoal]
    let pressed: String?
    let onTap: (CGPoint) -> Void
    let onOpen: (String) -> Void
    let onPickGoal: (QuestGoal) -> Void

    /// Room for a sign with everything that can hang off it.
    private static let box = CGSize(width: 220, height: 130)

    var body: some View {
        let unit = stage.unit
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local, perform: onTap)
                .accessibilityHidden(true)

            ForEach(signs) { sign in
                // For VoiceOver the painted building itself is the button.
                Color.clear
                    .frame(width: sign.body.width * unit, height: sign.body.height * unit)
                    .accessibilityElement()
                    .accessibilityLabel(label(of: sign))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onOpen(sign.id) }
                    .position(x: sign.body.midX * unit, y: sign.body.midY * unit)
                    .allowsHitTesting(false)

                CityBuildingLabel(text: sign.label, visible: true, badge: sign.badge, isLocked: sign.lockedLine != nil,
                                  hasQuest: sign.hasQuest, requirement: sign.lockedLine)
                    .brightness(pressed == sign.id ? 0.18 : 0)
                    .frame(width: Self.box.width, height: Self.box.height, alignment: .top)
                    .scaleEffect(scale, anchor: .top)
                    .position(x: sign.hook.x * unit, y: (sign.hook.y - 16) * unit + Self.box.height / 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            // On the sign's plank, over it.
            ForEach(goals.filter { $0.building != nil }) { goal in
                if let hook = goal.building.flatMap(CityMap.sign(of:)) {
                    QuestMarks(goals: [goal], away: stage.signposted, onPick: onPickGoal)
                        .offset(y: -QuestMarks.reach)
                        .scaleEffect(scale)
                        .position(x: hook.x * unit, y: (hook.y - 16) * unit)
                }
            }
            // Under the gate's own sign, in the arch.
            QuestMarks(goals: goals.filter { $0.building == nil }, away: stage.signposted, isUnder: true, onPick: onPickGoal)
                .scaleEffect(scale)
                .position(x: CityMap.gateSign.x * unit, y: (CityMap.gateSign.y + 90) * unit)
        }
        .frame(width: CityMap.size.width * unit, height: CityMap.size.height * unit)
    }

    /// Undoes most of the zoom: a sign grows a little, not with the city.
    private var scale: CGFloat {
        let zoom = max(stage.zoom, 0.01)
        return min(1.12, zoom) / zoom
    }

    private func label(of sign: CitySign) -> String {
        var parts = [sign.label]
        if let line = sign.lockedLine {
            parts.append(line == tr("Soon", "Скоро") ? tr("not open yet", "пока закрыто") : tr("opens at level \(line.dropFirst(3))", "откроется на уровне \(line.dropFirst(3))"))
        }
        if sign.hasQuest { parts.append(tr("quest here", "здесь задание")) }
        if sign.badge.shouldShow {
            if let free = HubSignTag.freeCount(sign.badge.text) {
                parts.append(tr("\(free) free \(free == 1 ? "fight" : "fights")", "бесплатных боёв: \(free)"))
            } else {
                parts.append(sign.badge.text == "READY" ? tr("ready to collect", "можно забрать") : tr("\(sign.badge.text) waiting", "ждёт: \(sign.badge.text)"))
            }
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Talk with the keeper of a building

extension View {
    /// Adds a way to ask the building's keeper to the screen's navigation bar.
    func keeperTalk(_ id: String) -> some View {
        modifier(KeeperTalkModifier(keeperId: id))
    }

    /// The keeper over his own room, the room in sight behind him (Art, 2026-12-27: "no dark
    /// ground behind the NPC"). A cover, not a sheet: a sheet lays its own plate, and on iOS 26
    /// a clear one turns to pale glass. Open it inside `withTransaction(.keeperTalk)`.
    func keeperTalkCover(isPresented: Binding<Bool>, keeper: CityTalk.Keeper) -> some View {
        modifier(KeeperTalkCover(isPresented: isPresented, keeper: keeper))
    }
}

extension Transaction {
    /// The cover itself does not slide: the talk rises inside it.
    static var keeperTalk: Transaction {
        var still = Transaction()
        still.disablesAnimations = true
        return still
    }
}

private struct KeeperTalkCover: ViewModifier {
    @Environment(AppState.self) private var appState
    @Binding var isPresented: Bool
    let keeper: CityTalk.Keeper

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: $isPresented) {
            KeeperTalkSheet(keeper: keeper)
                .environment(appState)
                .presentationBackground(.clear)
        }
    }
}

private struct KeeperTalkModifier: ViewModifier {
    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    let keeperId: String
    @State private var isAsking = false

    func body(content: Content) -> some View {
        if let keeper = CityTalk.keeper(keeperId) {
            content
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            HapticManager.light()
                            SFXManager.shared.play(.uiTap)
                            withTransaction(.keeperTalk) { isAsking = true }
                        } label: {
                            // The one you will talk to, not a chat icon (Art, 2026-12-26).
                            Image(keeper.face)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFill()
                                .frame(width: 40, height: 40)
                                .background(DarkFantasyTheme.bgTertiary)
                                .clipShape(Circle())
                                .overlay { Circle().strokeBorder(DarkFantasyTheme.borderOrnament, lineWidth: 2) }
                                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 2)
                                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(language("Ask", "Спросить")): \(language.city(keeper.name))")
                    }
                    .noGlassPlatter()
                }
                .keeperTalkCover(isPresented: $isAsking, keeper: keeper)
        } else {
            content
        }
    }
}

/// A building's keeper in talk (`NPCTalkPanel`), as a resident is in the city; a touch outside
/// ends it.
struct KeeperTalkSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    let keeper: CityTalk.Keeper

    @State private var bookLink: LoreLink?
    @State private var isShown = false

    var body: some View {
        ZStack {
            Button(action: close) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .ignoresSafeArea()
            .accessibilityLabel(language("End the talk", "Закончить разговор"))

            NPCTalkPanel(portrait: keeper.portrait, name: keeper.name, greeting: keeper.line,
                         topics: { CityTalk.topics(forKeeper: keeper.id) },
                         bottomInset: LayoutConstants.spaceSM,
                         onBook: { bookLink = LoreLink(id: $0) })
                .opacity(isShown ? 1 : 0)
                .offset(y: isShown || reduceMotion ? 0 : 40)
        }
        .accessibilityAction(.escape) { close() }
        // A seal in the Book has taken the hero elsewhere: no talk over the new place.
        .onChange(of: appState.loreTravels) { dismiss() }
        .task {
            // The quest book waits for these two talks.
            let heard: StoryStore.Heard? = switch keeper.id {
            case "chronicle": .velmor
            case "herald": .herald
            default: nil
            }
            if let heard { await StoryStore.shared.hear(heard, for: appState.currentCharacter) }
        }
        .onAppear {
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isShown = true }
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
    }

    private func close() {
        guard isShown else { return }
        NPCVoice.shared.stop()
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            isShown = false
        } completion: {
            withTransaction(.keeperTalk) { dismiss() }
        }
    }
}

// MARK: - The one being talked to

/// A half-length picture of whoever is talking. It rises into place, breathes while it waits,
/// and gives a small nod each time a new line is said. With Reduce Motion it only appears.
///
/// A figure drawn to the waist is cut straight by its picture's lower edge: there it melts
/// into the dark (Art, 2026-12-26: "where is the fade"). Never show such a cut bare.
struct TalkPortrait: View {
    /// How much of a waist-length figure melts at its foot.
    static let waistFade: CGFloat = 0.24

    let asset: String
    /// Changes when a new line is said.
    let beat: String
    let height: CGFloat
    /// The share of the height that melts at the foot; 0 for a thing drawn whole.
    var fade: CGFloat = TalkPortrait.waistFade
    /// A place neither breathes nor nods: it only rises.
    var isAlive = true
    /// A close-up cut out of a painting: it melts into the dark all round, not only at the foot.
    var isClose = false
    /// Sways while his words are being typed.
    var isSpeaking = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false
    @State private var isBreathingIn = false
    @State private var isNodding = false
    @State private var isSwaying = false

    var body: some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .mask { foot }
            .scaleEffect(x: 1, y: isBreathingIn ? 1.022 : 1, anchor: .bottom)
            .rotationEffect(.degrees(isNodding ? -2.5 : 0), anchor: .bottom)
            .rotationEffect(.degrees(isSwaying ? -1.4 : 0), anchor: .bottom)
            .offset(y: (hasRisen ? 0 : height * 0.35) + (isNodding ? -5 : 0) + (isSwaying ? -4 : 0))
            .opacity(hasRisen ? 1 : 0)
            .shadow(color: .black.opacity(0.55), radius: 10, y: 6)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else {
                    hasRisen = true
                    return
                }
                withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { hasRisen = true }
                guard isAlive else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { isBreathingIn = true }
            }
            .onChange(of: isSpeaking, initial: true) { _, speaks in
                guard isAlive, !reduceMotion, speaks != isSwaying else { return }
                withAnimation(speaks ? .easeInOut(duration: 0.32).repeatForever(autoreverses: true)
                                     : .easeOut(duration: MotionConstants.fast)) { isSwaying = speaks }
            }
            .onChange(of: beat) {
                guard isAlive, !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.12)) { isNodding = true }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(130))
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.5)) { isNodding = false }
                }
            }
    }

    /// Whole above, gone at the lower edge.
    @ViewBuilder private var foot: some View {
        if isClose {
            EllipticalGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 0.6),
                .init(color: .clear, location: 1),
            ], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
        } else if fade > 0 {
            LinearGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 1 - fade),
                .init(color: .clear, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        } else {
            Color.black
        }
    }
}
