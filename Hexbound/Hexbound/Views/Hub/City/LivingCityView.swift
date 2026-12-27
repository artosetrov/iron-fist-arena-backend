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
    let onOpen: (CityBuilding) -> Void
    /// Out through the painted gate.
    let onGate: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var note: Note?
    /// The last note shown, so it doesn't go blank on its way out.
    @State private var shownNote: Note?
    @State private var noteTimer: Task<Void, Never>?
    @State private var pressed: String?
    /// The resident being talked to, with what was asked so far.
    @State private var talk: Talk?

    private struct Talk: Equatable {
        let walker: String
        let name: String
        var line: String
        var asked: Set<String> = []
        /// What is left of the tale being told.
        var tale: [String] = []
        /// The Book's entry of the tale just told.
        var book: String?
    }

    /// The Book, opened at the entry a resident spoke of.
    @State private var bookLink: LoreLink?

    private struct Note: Equatable {
        let title: String
        let line: String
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

    /// Counts the notes with a picture, so that each one rises anew.
    @State private var noteTurn = 0

    /// The glide from the market to the arena plays once per launch.
    @MainActor private static var hasArrived = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            CityStageView(stage: stage, signs: CitySigns(
                stage: stage, signs: signs, pressed: pressed,
                onTap: { tapped(at: $0) },
                onOpen: { open($0) }
            ))
            // The guided tutorial lights the arena: this reports its frame.
            if let frame = stage.arenaFrame {
                Color.clear
                    .frame(width: frame.width, height: frame.height)
                    .guideAnchor(GuideAnchorID.hubArena)
                    .position(x: frame.midX, y: frame.midY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            noteView
            if let talk { talkView(talk) }
        }
        .onAppear { appeared() }
        .onDisappear {
            noteTimer?.cancel()
            if talk != nil || note != nil { NPCVoice.shared.stop() }
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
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
        #endif
        // Half a sign: letters of about 10 pt, the iron straps.
        stage.signs = cityBuildings.compactMap { building in
            CityMap.sign(of: building.id).map { ($0.x, CGFloat(building.label.count) * 5 + 26) }
        }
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

    /// The guide's "go to the Arena" step brings the arena to the middle.
    private func followGuide(seconds: Double) {
        let isWanted = GuideManager.shared.hubFocus != nil
        stage.marksArena = isWanted
        if isWanted {
            stage.fly(.init(center: CGPoint(x: CityMap.arena.midX, y: CityMap.size.height / 2), duration: seconds))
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
            hideNote()
            onGate()
        case .moon:
            stage.turnWeather()
            tell(stage.weather.name, stage.weather.line)
        case nil:
            hideNote()
        }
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
                condition: level == nil ? "Not available yet" : nil,
                description: PlaceLore.building(id)
            )
            return
        }
        HapticManager.medium()
        SFXManager.shared.play(.doorCreak)
        pressed = id
        onOpen(building)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            pressed = nil
        }
    }

    // MARK: - The note

    private func tell(_ title: String, _ line: String, picture: Picture? = nil) {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        let next = Note(title: language.city(title), line: language.city(line), picture: picture)
        if picture != nil { noteTurn += 1 }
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
            Text(shownNote?.title ?? "")
                .font(language.worldNameFont)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .subtleShadow()
            Text(shownNote?.line ?? "")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                .fixedSize(horizontal: false, vertical: true)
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
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            talk = Talk(walker: walker.id, name: walker.name, line: walker.line)
        }
        say(walker.line, after: walker.name)
    }

    /// Out loud; with VoiceOver on, by VoiceOver alone: two voices at once are no voice.
    private func say(_ line: String, after name: String? = nil) {
        if UIAccessibility.isVoiceOverRunning {
            let words = [name, line].compactMap { $0 }.map(language.city)
            AccessibilityNotification.Announcement(words.joined(separator: ". ")).post()
        } else {
            NPCVoice.shared.speak(line, in: language)
        }
    }

    private func ask(_ topic: CityTalk.Topic) {
        guard var current = talk, let answer = topic.answers.randomElement() else { return }
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        if let rumour = topic.gives { CityTalk.hear(rumour) }
        current.line = answer
        current.asked.insert(topic.id)
        current.tale = topic.tale
        current.book = nil
        // A short answer with a page in the Book is written down at once; a tale, when it is told.
        if topic.tale.isEmpty, let book = topic.book {
            LoreKnown.learn(book)
            current.book = book
        } else if !topic.tale.isEmpty {
            current.book = topic.book
        }
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = current }
        say(answer)
    }

    /// The next line of the tale; after the last one it is in the Book.
    private func goOn() {
        guard var current = talk, !current.tale.isEmpty else { return }
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        current.line = current.tale.removeFirst()
        if current.tale.isEmpty, let book = current.book { LoreKnown.learn(book) }
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = current }
        say(current.line)
    }

    private func talkButton(_ title: String, ink: Color, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin, alignment: .leading)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .background(DarkFantasyTheme.worldSocket.opacity(0.9), in: RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
                .overlay {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .stroke(DarkFantasyTheme.worldSocketRim, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint)
    }

    private func endTalk() {
        guard talk != nil else { return }
        NPCVoice.shared.stop()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = nil }
    }

    /// A resident's answer and what else can be asked, over the wall.
    private func talkView(_ talk: Talk) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            TalkPortrait(asset: CityTalk.portrait(ofWalker: talk.walker), beat: talk.line, height: 176)
                .id(talk.walker)
                .padding(.bottom, -LayoutConstants.spaceSM)
            Text(language.city(talk.name))
                .font(language.worldNameFont)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .subtleShadow()
            Text(language.city(talk.line))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, LayoutConstants.spaceXS)
            if !talk.tale.isEmpty {
                // In the middle of a tale: only the way on.
                talkButton(language("Go on", "Дальше"), ink: DarkFantasyTheme.worldLine,
                           hint: language("The next line", "Следующая реплика")) { goOn() }
            } else {
                if let book = talk.book {
                    talkButton(language("In the Book", "В Книге"), ink: DarkFantasyTheme.worldInk,
                               hint: language("Opens what was told in the Book", "Открывает рассказ в Книге")) {
                        NPCVoice.shared.stop()
                        bookLink = LoreLink(id: book)
                    }
                }
                ForEach(CityTalk.topics(for: talk.walker)) { topic in
                    let asked = talk.asked.contains(topic.id)
                    talkButton(language.city(topic.question),
                               ink: asked ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.worldLine,
                               hint: asked ? language("Asked already", "Уже спрашивали") : language("Ask", "Спросить")) { ask(topic) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, 70)
        // Clear of the Adventures button.
        .padding(.bottom, LayoutConstants.safeAreaBottom + 84)
        .background { TalkShade() }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
    }

    // MARK: - Signs

    private var signs: [CitySign] {
        let buildings = cityBuildings
        let badges = filteredBadges(for: buildings)
        let questTarget = questTargetBuildingId
        return buildings.compactMap { building in
            guard let hook = CityMap.sign(of: building.id), let body = CityMap.body(of: building.id) else { return nil }
            let locked = isLocked(building)
            let level = BuildingUnlockConfig.requiredLevel(for: building.id)
            return CitySign(
                id: building.id, label: building.label, hook: hook, body: body,
                badge: locked ? .none : (badges[building.id] ?? .none),
                lockedLine: locked ? (level.map { "LV \($0)" } ?? "Soon") : nil,
                hasQuest: !locked && building.id == questTarget
            )
        }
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
    let pressed: String?
    let onTap: (CGPoint) -> Void
    let onOpen: (String) -> Void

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
            parts.append(line == "Soon" ? "not open yet" : "opens at level \(line.dropFirst(3))")
        }
        if sign.hasQuest { parts.append("quest here") }
        if sign.badge.shouldShow {
            if let free = HubSignTag.freeCount(sign.badge.text) {
                parts.append("\(free) free \(free == 1 ? "fight" : "fights")")
            } else {
                parts.append(sign.badge.text == "READY" ? "ready to collect" : "\(sign.badge.text) waiting")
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

/// The dark a talk's words stand on: nothing at the top, so whoever speaks stands in the place
/// itself. The same under a resident and under a building's keeper.
private struct TalkShade: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: DarkFantasyTheme.worldDock.opacity(0), location: 0),
            .init(color: DarkFantasyTheme.worldDock.opacity(0.9), location: 0.22),
            .init(color: DarkFantasyTheme.worldDock.opacity(0.96), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .allowsHitTesting(false)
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

/// The keeper's answers, a question at a time; a tale ends with its page in the Book.
/// Looks as a resident's talk in the city does; a touch outside it ends it.
struct KeeperTalkSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    let keeper: CityTalk.Keeper

    @State private var line = ""
    @State private var asked: Set<String> = []
    @State private var tale: [String] = []
    @State private var book: String?
    @State private var bookLink: LoreLink?
    @State private var isShown = false

    var body: some View {
        ZStack(alignment: .top) {
            Button(action: close) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .ignoresSafeArea()
            .accessibilityLabel(language("End the talk", "Закончить разговор"))

            // A tall talk on a small phone scrolls.
            ViewThatFits(in: .vertical) {
                words
                ScrollView { words }
                    .scrollBounceBehavior(.basedOnSize)
            }
            .background { TalkShade().ignoresSafeArea(edges: .bottom) }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 40)
        }
        .accessibilityAction(.escape) { close() }
        // A seal in the Book has taken the hero elsewhere: no talk over the new place.
        .onChange(of: appState.loreTravels) { dismiss() }
        .onAppear {
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isShown = true }
            // Back from the Book the talk appears again: only the first time is a greeting.
            if line.isEmpty { say(keeper.line) }
        }
        .onDisappear { NPCVoice.shared.stop() }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
    }

    /// Whoever keeps the house, his line and what else can be asked.
    private var words: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            TalkPortrait(asset: keeper.portrait, beat: line, height: 176)
                .padding(.bottom, -LayoutConstants.spaceSM)
            Text(language.city(keeper.name))
                .font(language.worldNameFont)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .subtleShadow()
            Text(language.city(line.isEmpty ? keeper.line : line))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, LayoutConstants.spaceXS)
            if !tale.isEmpty {
                plate(language("Go on", "Дальше"), ink: DarkFantasyTheme.worldLine,
                      hint: language("The next line", "Следующая реплика")) { goOn() }
            } else {
                if let book {
                    plate(language("In the Book", "В Книге"), ink: DarkFantasyTheme.worldInk,
                          hint: language("Opens what was told in the Book", "Открывает рассказ в Книге")) {
                        NPCVoice.shared.stop()
                        bookLink = LoreLink(id: book)
                    }
                }
                ForEach(CityTalk.topics(forKeeper: keeper.id)) { topic in
                    let wasAsked = asked.contains(topic.id)
                    plate(language.city(topic.question),
                          ink: wasAsked ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.worldLine,
                          hint: wasAsked ? language("Asked already", "Уже спрашивали") : language("Ask", "Спросить")) { ask(topic) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, 70)
        .padding(.bottom, LayoutConstants.spaceMD)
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

    private func say(_ line: String) {
        if UIAccessibility.isVoiceOverRunning {
            AccessibilityNotification.Announcement(language.city(line)).post()
        } else {
            NPCVoice.shared.speak(line, in: language)
        }
    }

    private func ask(_ topic: CityTalk.Topic) {
        guard let answer = topic.answers.randomElement() else { return }
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        asked.insert(topic.id)
        line = answer
        tale = topic.tale
        book = topic.book
        if topic.tale.isEmpty, let entry = topic.book { LoreKnown.learn(entry) }
        say(answer)
    }

    private func goOn() {
        guard !tale.isEmpty else { return }
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        line = tale.removeFirst()
        if tale.isEmpty, let entry = book { LoreKnown.learn(entry) }
        say(line)
    }

    private func plate(_ title: String, ink: Color, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin, alignment: .leading)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .background(DarkFantasyTheme.worldSocket.opacity(0.9), in: RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
                .overlay {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .stroke(DarkFantasyTheme.worldSocketRim, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint)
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false
    @State private var isBreathingIn = false
    @State private var isNodding = false

    var body: some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .mask { foot }
            .scaleEffect(x: 1, y: isBreathingIn ? 1.022 : 1, anchor: .bottom)
            .rotationEffect(.degrees(isNodding ? -2.5 : 0), anchor: .bottom)
            .offset(y: (hasRisen ? 0 : height * 0.35) + (isNodding ? -5 : 0))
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
        if fade > 0 {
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
