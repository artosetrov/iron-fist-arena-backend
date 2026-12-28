import SwiftUI

// MARK: - The tavern

/// One painted hall to look around in (2026-12-27, the approved prototype "Таверна"). Whoever
/// sits here can be talked to and whatever lies here can be touched: a thing is told about by
/// the narrator, in the Book's words. Up the stairs is the hero's room, and it grows with his
/// chest. Gretta leads down to the Descent, Thorgul to the mine.
///
/// The painting and its light are `PaintedStage`, what stands where is `TavernMap`, who says
/// what is `TavernTalk`. The shell game and the wheel have moved out: their screens are still
/// behind `AppConstants.gamblingMinigamesEnabled`.
struct TavernDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    /// He has moved the painting or touched something once: no more telling him that he can.
    @AppStorage("tavern.lookedAround") private var hasLookedAround = false

    @State private var hall = PaintedStage(place: TavernMap.hall, start: TavernMap.bar)
    /// The hero's room, while he is in it.
    @State private var upstairs: Upstairs?
    @State private var talk: Talk?
    @State private var remark: TavernRemark?
    /// Counts what was said here, so that the same words are typed anew.
    @State private var turn = 0
    @State private var isChoosingChest = false
    @State private var isOnScreen = false
    /// The Book, opened at the page of what was talked about.
    @State private var bookLink: LoreLink?

    private struct Upstairs {
        let room: TavernRoom
        let dress: TavernDress
        let stage: PaintedStage
        var id: String { "\(room.tier)-\(dress)" }
    }

    private struct Talk: Equatable {
        enum Subject: Equatable { case spot(TavernMap.Spot), dress(TavernDress) }
        let subject: Subject
        /// Two talks with the same person are two talks.
        let turn: Int
    }

    private var chest: ChestStore { ChestStore.shared }
    private var stage: PaintedStage { upstairs?.stage ?? hall }
    /// Nothing of the screen's own shows over a talk or a window.
    private var isCovered: Bool { talk != nil || isChoosingChest }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            picture
            if stage.phase == .broken {
                ErrorStateView.loadFailed { stage.reopen() }
            } else if hall.phase == .loading {
                HexPulseLoader(.standard)
            }
            if !isCovered { controls.transition(.opacity) }
            if let talk { talkView(talk) }
            if isChoosingChest {
                ChestShop(waiting: nil, onBought: { goUp() }, onClose: { showsChests(false) })
                    .transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton(action: back).steppedAside(isCovered)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(language.sectionFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4)
                    .steppedAside(isCovered)
            }
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
        .onAppear(perform: appeared)
        .onDisappear {
            isOnScreen = false
            remark = nil
            NPCVoice.shared.stop()
            AmbientManager.shared.setZone(.hub)
        }
        .onChange(of: reduceMotion) { _, still in
            hall.isStill = still
            upstairs?.stage.isStill = still
        }
        // A seal in the Book has taken the hero elsewhere: no talk over the new place.
        .onChange(of: appState.loreTravels) { talk = nil }
        // How many places the chest has, and which room that makes.
        .task {
            _ = await StashService(appState: appState).loadStash()
            await SetBookStore.shared.load(appState)
        }
        .task(id: canRemark) { await remarkNowAndThen() }
    }

    /// Down the stairs first; from the hall back to the city.
    private var back: (() -> Void)? {
        guard upstairs != nil else { return nil }
        return { goDown() }
    }

    private var title: String {
        guard let upstairs else { return language("Tavern", "Таверна") }
        return language.city(upstairs.room.name)
    }

    private func appeared() {
        isOnScreen = true
        hall.isStill = reduceMotion
        hall.onTouch = { hasLookedAround = true }
        AmbientManager.shared.setZone(.tavern)
        #if DEBUG
        TavernPreviewView.ask = { show($0) }
        #endif
        // A bigger chest was bought beside the chest itself.
        if let upstairs, chest.isOwned, upstairs.room.tier != chest.tier { enter() }
    }

    // MARK: - The painting

    private var picture: some View {
        ZStack {
            PaintedStageView(stage: hall, signs: TavernSigns(
                stage: hall, language: language, hasRoom: chest.isOwned, remark: remark,
                onTap: { tapped(at: $0) }, onSpot: { touch($0) }
            ))
            if let upstairs {
                PaintedStageView(stage: upstairs.stage, signs: RoomSigns(
                    stage: upstairs.stage, room: upstairs.room, language: language,
                    onTap: { tappedUpstairs(at: $0) }, onMannequin: { begin(.dress(upstairs.dress)) }, onChest: { openChest() }
                ))
                .id(upstairs.id)
                .transition(.opacity)
            }
            // The bar and the row below read over any part of the painting.
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.bgAbyss.opacity(0.78), location: 0),
                .init(color: .clear, location: 0.18),
                .init(color: .clear, location: 0.8),
                .init(color: DarkFantasyTheme.worldDock.opacity(0.9), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
        // Behind a talk VoiceOver reads the talk alone.
        .accessibilityHidden(isCovered)
    }

    /// The hall fades; the room comes up out of the dark by itself (`PaintedStage`).
    private var fade: Animation? { reduceMotion ? nil : .easeInOut(duration: MotionConstants.fast) }

    // MARK: - Touches

    private func tapped(at tap: CGPoint) {
        guard let point = hall.point(tap) else { return }
        let spot = TavernMap.spot(at: point, stud: LayoutConstants.touchMin / 2 / max(hall.unit, 0.01))
        // Beside a talk a tap ends it; on somebody else it starts the next one.
        if talk != nil { endTalk() }
        if let spot { touch(spot) }
    }

    private func touch(_ spot: TavernMap.Spot) {
        hasLookedAround = true
        guard spot != .ownDoor else { return goUp() }
        if spot.isPerson { hall.look(at: TavernMap.frame(of: spot).midX, seconds: MotionConstants.reward) }
        begin(.spot(spot))
    }

    private func tappedUpstairs(at tap: CGPoint) {
        guard let upstairs, let point = upstairs.stage.point(tap) else { return }
        guard talk == nil else { return endTalk() }
        if upstairs.room.chest.contains(point) {
            openChest()
        } else if upstairs.room.mannequin.contains(point) {
            begin(.dress(upstairs.dress))
        }
    }

    // MARK: - Talk

    private func begin(_ subject: Talk.Subject) {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        turn += 1
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            remark = nil
            talk = Talk(subject: subject, turn: turn)
        }
    }

    private func endTalk() {
        guard talk != nil else { return }
        NPCVoice.shared.stop()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = nil }
    }

    private func talkView(_ talk: Talk) -> some View {
        let speaker: TavernTalk.Speaker
        switch talk.subject {
        case .spot(let spot): speaker = TavernTalk.speaker(spot)
        case .dress(let dress): speaker = TavernTalk.speaker(dress)
        }
        return NPCTalkPanel(portrait: speaker.portrait, name: speaker.name, greeting: speaker.line, isNarrated: true,
                            topics: { topics(of: talk.subject) }, bottomInset: LayoutConstants.spaceSM,
                            onBook: { bookLink = LoreLink(id: $0) }, isThing: speaker.isThing,
                            heroLevel: appState.currentCharacter?.level ?? 1, onDoor: { go(through: $0) })
            .ignoresSafeArea(edges: .top)
            .accessibilityAction(.escape) { endTalk() }
            .id(talk.turn)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
    }

    private func topics(of subject: Talk.Subject) -> [CityTalk.Topic] {
        switch subject {
        case .spot(let spot): TavernTalk.topics(spot, hasRoom: chest.isOwned)
        case .dress(let dress): TavernTalk.topics(dress)
        }
    }

    private func go(through door: CityTalk.Door) {
        switch door.way {
        case .room:
            goUp()
        case .descent:
            endTalk()
            appState.mainPath.append(AppRoute.dungeonRush)
        case .mine:
            endTalk()
            appState.mainPath.append(AppRoute.goldMine)
        case .person(let spot):
            touch(spot)
        }
    }

    // MARK: - The room

    /// Up the stairs. Without a chest there is nothing to keep there: Grotmund sends for one.
    private func goUp() {
        endTalk()
        guard chest.isLoaded else {
            Task {
                _ = await StashService(appState: appState).loadStash()
                if chest.isLoaded { goUp() } else { appState.showToast("The key does not turn. Try again.", type: .error) }
            }
            return
        }
        guard chest.isOwned else { return showsChests(true) }
        HapticManager.medium()
        SFXManager.shared.play(.doorCreak)
        enter()
    }

    private func enter() {
        let room = TavernRoom.of(tier: chest.tier)
        let dress = self.dress
        let stage = PaintedStage(place: room.place(dress: dress), start: room.start)
        stage.isStill = reduceMotion
        hall.isPaused = true
        withAnimation(fade) { upstairs = Upstairs(room: room, dress: dress, stage: stage) }
    }

    private func goDown() {
        endTalk()
        SFXManager.shared.play(.doorCreak)
        hall.isPaused = false
        withAnimation(fade) { upstairs = nil }
    }

    /// The best set he has begun to gather; without one, what his level usually wears.
    private var dress: TavernDress {
        let begun = SetBookStore.shared.sets.filter { appState.ownedPieces(of: $0).count > 1 }.map(\.tier)
        if begun.contains(.eclipse) || begun.contains(.skargath) { return .eclipse }
        if begun.contains(.frost) { return .frost }
        if begun.contains(.rot) { return .rot }
        return (appState.currentCharacter?.level ?? 1) < 10 ? .sand : .city
    }

    private func openChest() {
        endTalk()
        HapticManager.light()
        SFXManager.shared.play(.chestOpen)
        appState.mainPath.append(AppRoute.stash)
    }

    private func showsChests(_ isOpen: Bool) {
        withAnimation(.easeOut(duration: MotionConstants.fast)) { isChoosingChest = isOpen }
    }

    // MARK: - Remarks

    private var canRemark: Bool { isOnScreen && !isCovered && upstairs == nil && hall.phase == .ready }

    /// Now and then somebody in sight says something to nobody.
    private func remarkNowAndThen() async {
        guard canRemark, !UIAccessibility.isVoiceOverRunning else { return }
        #if DEBUG
        if TavernPreviewView.mode == "1" { return }
        #endif
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 7...12)))
            guard !Task.isCancelled else { return }
            say(by: TavernMap.Spot.people.filter { hall.shows(TavernMap.frame(of: $0).midX, margin: 50) }.randomElement())
            try? await Task.sleep(for: .seconds(4.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: MotionConstants.fast)) { remark = nil }
        }
    }

    private func say(by spot: TavernMap.Spot?) {
        guard let spot, let words = TavernTalk.remarks(spot).randomElement() else { return }
        turn += 1
        withAnimation(.easeOut(duration: MotionConstants.fast)) { remark = TavernRemark(spot: spot, words: words, turn: turn) }
    }

    // MARK: - Over the painting

    private var controls: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            purse
            Spacer(minLength: 0)
            if upstairs != nil {
                roomButtons
            } else {
                if !hasLookedAround { hint }
                row
            }
        }
        .padding(.top, LayoutConstants.spaceXS)
        .padding(.bottom, LayoutConstants.spaceSM)
    }

    /// The account's wallet. Every hero carries the same one, so it is read once.
    private var purse: some View {
        CurrencyDisplay(gold: appState.currentCharacter?.gold ?? 0, gems: appState.currentCharacter?.gems ?? 0, size: .compact,
                        animated: false)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceSM)
            .background(ForgedPanel(small: true))
            .allowsHitTesting(false)
    }

    private var hint: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            arrow(turned: 90)
            Text(language("Look around. Touch people and things.", "Листай. Трогай людей и вещи."))
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.medallionParchment)
            arrow(turned: -90)
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .background(ForgedPanel(small: true))
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    private func arrow(turned degrees: Double) -> some View {
        Image(decorative: "guide-arrow")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: 26)
            .rotationEffect(.degrees(degrees))
    }

    /// Whoever is worth finding at once, wherever the painting stands.
    private var row: some View {
        HStack(alignment: .top, spacing: 0) {
            face(.grotmund, "npc-tavern-face", language("Grotmund", "Гротмунд"))
            face(.gretta, "npc-dungeon-face", language("Gretta", "Гретта"))
            face(.thorgul, "npc-mine-face", language("Thorgul", "Торгул"))
            face(.osric, "npc-city-knight-face", language("Osric", "Осрик"))
            face(.thief, "npc-city-thief-face", language("Thief", "Вор"))
            socket(language("Room", "Комната"), action: { visit(.ownDoor) }) {
                Image(decorative: chest.isOwned ? chest.picture : "icon-chest")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 34, height: 34)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
    }

    private func face(_ spot: TavernMap.Spot, _ asset: String, _ name: String) -> some View {
        socket(name, action: { visit(spot) }) {
            Image(decorative: asset)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: 40, height: 40)
                .clipShape(Circle())
        }
    }

    private func socket(_ name: String, action: @escaping () -> Void, @ViewBuilder picture: () -> some View) -> some View {
        Button(action: action) {
            VStack(spacing: LayoutConstants.space2XS) {
                picture()
                    .frame(width: 54, height: 54)
                    .background(ForgedIconPlate(kind: .round))
                Text(name)
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.scalePress)
    }

    /// The camera first, then the words: he is seen before he speaks.
    private func visit(_ spot: TavernMap.Spot) {
        hall.look(at: TavernMap.frame(of: spot).midX, seconds: MotionConstants.reward)
        Task {
            if !reduceMotion { try? await Task.sleep(for: .seconds(MotionConstants.normal)) }
            touch(spot)
        }
    }

    private var roomButtons: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button { openChest() } label: {
                Text.plate("Open the Chest \(chest.used)/\(chest.slots)")
            }
            .buttonStyle(.primary)
            if !chest.isLargest {
                Button("A Bigger Chest, a Bigger Room") { showsChests(true) }
                    .buttonStyle(.secondary)
            }
        }
        .frame(maxWidth: 420)
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - The pictures' walk

    #if DEBUG
    /// What `TavernPreviewView` asks in a finger's stead.
    private func show(_ ask: TavernPreviewView.Ask) {
        endTalk()
        remark = nil
        showsChests(false)
        switch ask {
        case .look(let x): hall.look(at: x, seconds: 0)
        case .spot(let spot): touch(spot)
        case .remark(let spot): say(by: spot)
        case .room: enter()
        case .mannequin: if let upstairs { begin(.dress(upstairs.dress)) }
        case .chests: showsChests(true)
        case .hall: if upstairs != nil { goDown() }
        }
    }
    #endif
}

// MARK: - Names and studs over the hall

/// Somebody's words to nobody.
struct TavernRemark: Equatable {
    let spot: TavernMap.Spot
    let words: String
    let turn: Int
}

/// The names on their plates and the studs on what can be touched, laid out once over the
/// painting; the scroll view moves them. One tap area for the whole hall: `TavernMap.spot`
/// knows what lies where.
private struct TavernSigns: View {
    let stage: PaintedStage
    let language: GameLanguage
    let hasRoom: Bool
    let remark: TavernRemark?
    let onTap: (CGPoint) -> Void
    let onSpot: (TavernMap.Spot) -> Void

    private static let bubble = CGSize(width: 224, height: 260)

    var body: some View {
        let unit = stage.unit
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local, perform: onTap)
                .accessibilityHidden(true)

            ForEach(TavernMap.Spot.allCases, id: \.self) { spot in
                PaintedButton(frame: TavernMap.frame(of: spot), unit: unit, label: label(of: spot)) { onSpot(spot) }
                if let mark = TavernMap.mark(of: spot) {
                    sign(spot)
                        .position(x: mark.x * unit, y: mark.y * unit)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }

            if let remark, let mark = TavernMap.mark(of: remark.spot) { bubble(remark, over: mark, unit: unit) }
        }
        .frame(width: stage.place.size.width * unit, height: stage.place.size.height * unit)
    }

    @ViewBuilder
    private func sign(_ spot: TavernMap.Spot) -> some View {
        if spot.isPerson || spot == .ownDoor {
            NPCNamePlate(name: label(of: spot))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
        } else {
            NPCStepRivets(lit: 1, count: 1)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
        }
    }

    private func label(of spot: TavernMap.Spot) -> String {
        spot == .ownDoor ? language.city(hasRoom ? "Your Room" : "Rooms") : language.city(TavernTalk.plate(of: spot))
    }

    /// Over his name, and never past the painting's end: there the tail moves instead.
    private func bubble(_ remark: TavernRemark, over mark: CGPoint, unit: CGFloat) -> some View {
        let half = Self.bubble.width / 2
        let head: CGFloat = mark.x * unit
        let middle: CGFloat = min(max(head, half + LayoutConstants.spaceSM), stage.place.size.width * unit - half - LayoutConstants.spaceSM)
        let tail: CGFloat = half + head - middle - LayoutConstants.npcBubbleTail.width / 2
        let foot: CGFloat = mark.y * unit - LayoutConstants.npcNamePlateHeight / 2 - LayoutConstants.npcBubbleTailOut
        return NPCRemark(name: nil, line: NPCLine(language.city(remark.words), spoken: [remark.words], language: language, turn: remark.turn),
                         tail: .bottom(tail))
            .frame(width: Self.bubble.width)
            .frame(height: Self.bubble.height, alignment: .bottom)
            .position(x: middle, y: foot - Self.bubble.height / 2)
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}

/// The same over the hero's room.
private struct RoomSigns: View {
    let stage: PaintedStage
    let room: TavernRoom
    let language: GameLanguage
    let onTap: (CGPoint) -> Void
    let onMannequin: () -> Void
    let onChest: () -> Void

    var body: some View {
        let unit = stage.unit
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local, perform: onTap)
                .accessibilityHidden(true)
            PaintedButton(frame: room.mannequin, unit: unit, label: language("The mannequin", "Манекен"), action: onMannequin)
            PaintedButton(frame: room.chest, unit: unit, label: language("Your chest", "Твой сундук"), action: onChest)
            ForEach([room.mannequin, room.chest], id: \.minX) { frame in
                NPCStepRivets(lit: 1, count: 1)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                    .position(x: frame.midX * unit, y: (frame.minY + 20) * unit)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: stage.place.size.width * unit, height: stage.place.size.height * unit)
    }
}

/// For VoiceOver the painted thing itself is the button.
private struct PaintedButton: View {
    let frame: CGRect
    let unit: CGFloat
    let label: String
    let action: () -> Void

    var body: some View {
        Color.clear
            .frame(width: frame.width * unit, height: frame.height * unit)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
            .position(x: frame.midX * unit, y: frame.midY * unit)
            .allowsHitTesting(false)
    }
}
