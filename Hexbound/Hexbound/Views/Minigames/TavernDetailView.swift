import SwiftUI

// MARK: - The tavern

/// The living tavern (prototype "Живая таверна", Art 2026-12-30): one painted hall swiped sideways
/// like the hub, everyone in it moving, a balcony of drinkers, Grotmund's drinks for the next
/// boss, and everything in it tied to the Book. The wagering games are gone from here; Grotmund rents a room to whoever owns a chest,
/// and the room grows with the chest. Who and what is in the hall: `TavernScene`; how they
/// move: `TavernHallLife`; what they say: `TavernTalk`; the drinks: `TavernBar`; the room and the trophy wall: `TavernRoom.swift`; the bone lock: `TavernQuest`.
struct TavernDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private enum Place { case hall, room, trophies }
    private enum Card { case lock, fingers, bar }

    private struct Talk: Identifiable {
        let id: Int
        let who: TavernTalk.Who
    }

    private struct Remark: Equatable {
        let host: String
        let line: String
        let turn: Int
        /// He has no name in the hall: it stands on his bubble.
        var isNamed = false
        /// Where the bubble's middle is, in points of the hall: over him, but whole on the screen.
        var middle: CGFloat
    }

    @State private var place: Place = .hall
    @State private var life = TavernLife()
    @State private var clock = TavernHallClock()
    @State private var isOnScreen = false
    @State private var talk: Talk?
    @State private var card: Card?
    @State private var isChestShopOpen = false
    @State private var bookLink: LoreLink?
    @State private var remark: Remark?
    @State private var remarks: Task<Void, Never>?
    @State private var noises: Task<Void, Never>?
    /// Whose line comes next, by a tap.
    @State private var said: [String: Int] = [:]
    /// The narrator's word at the door of the hero's room, once a visit.
    @State private var isAtDoor = false
    @State private var hasSeenRoom = false
    @State private var pouring: TavernDrink?
    @State private var poured: TavernDrink?
    @State private var camera = TavernCamera()
    @State private var isDark = false
    @State private var turn = 0
    /// Today's vial and find, as the server says; nil while unknown or from an older server.
    @State private var gifts: TavernGiftState?
    @State private var isTaking = false
    /// The seal of a quest just taken.
    @State private var isStamping = false

    #if DEBUG
    /// Where the pictures' walk looks (`TavernPreviewView`), hall pixels.
    @State private var lookAt: CGFloat = 0

    private func answer(_ ask: TavernPreviewView.Ask) {
        switch ask {
        case .look(let x):
            lookAt = x
            print("[tavern] looks from \(camera.x), \(camera.width) wide, scale \(camera.scale), guide \(GuideManager.shared.isRunning)")
        case .tap("bar"): perform(TavernTalk.Deed.bar.rawValue)
        case .tap(let id): tapped(id)
        case .bar(let bar):
            let gift = TavernGiftState.Gift(ready: true, nextAt: "")
            gifts = TavernGiftState(vial: gift, find: gift, glove: nil, bar: bar)
        case .closeAll:
            endTalk()
            closeCard()
            isChestShopOpen = false
        }
    }
    #endif

    private var level: Int { appState.currentCharacter?.level ?? 1 }

    /// The keepers this hero has slain, by their place on the wall.
    private var slain: Set<Int> {
        let progress = cache.dungeonProgress
        return Set(TavernKeeper.all.indices.filter { (progress[TavernKeeper.all[$0].dungeon] ?? 0) >= 10 })
    }

    private var hero: TavernTalk.Hero {
        TavernTalk.Hero(level: level, hasChest: ChestStore.shared.isOwned, hasThumb: slain.contains(TavernKeeper.all.count - 1),
                        vial: gifts?.vial.ready, find: gifts?.find.ready,
                        nextGift: gifts.map { TavernGifts.wait(until: $0.vial.ready ? $0.find.nextAt : $0.vial.nextAt, in: language) } ?? "",
                        hasGloveBack: gifts?.glove?.ready == false,
                        door: FaceDoorStore.shared.stage(of: appState.currentCharacter), hasBar: gifts?.bar != nil)
    }

    /// What Grotmund has poured into him.
    private var drink: TavernDrink? { gifts?.bar?.drink }

    private var room: TavernRoom { TavernRoom.of(ChestStore.shared.tier) }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()

            hall
                .modifier(TavernDaze(drink: drink))
                // Outside the rocking: a tilted view loses the way under the bars.
                .ignoresSafeArea()
                .opacity(place == .hall ? 1 : 0)
                .allowsHitTesting(place == .hall && talk == nil)

            if place != .hall {
                TavernRoomView(room: room, set: TavernSet.of(level: level), life: life,
                               isLive: isOnScreen && place == .room && talk == nil,
                               onMannequin: { open(TavernTalk.mannequin(TavernSet.of(level: level))) },
                               onChest: { appState.mainPath.append(AppRoute.stash) },
                               onBed: {
                                   CityTalk.hear(TavernQuest.clueDream)
                                   open(TavernTalk.dream(tier: room.tier))
                               },
                               onBoard: { withAnimation(.easeOut(duration: MotionConstants.fast)) { place = .trophies } })
                    .allowsHitTesting(place == .room && talk == nil)
            }

            if isAtDoor, place == .room, talk == nil { doorWord }

            if place == .trophies {
                TavernTrophyWall(slain: slain) { index in
                    open(TavernTalk.trophy(TavernKeeper.all[index], isSlain: slain.contains(index)))
                }
                .transition(.opacity)
                .allowsHitTesting(talk == nil)
            }

            DarkFantasyTheme.bgAbyss
                .ignoresSafeArea()
                .opacity(isDark ? 1 : 0)
                .allowsHitTesting(false)

            if let talk { talkView(talk) }

            if let card { cardView(card) }

            if isStamping {
                QuestTakenStamp(quest: language("The Door with a Face", "Дверь с лицом"), art: "door-face-shut") {
                    withAnimation(.easeOut(duration: MotionConstants.fast)) { isStamping = false }
                    // She goes on from where the quest stands now.
                    open(TavernTalk.host("gretta", hero: hero))
                }
                .transition(.opacity)
            }

            if isChestShopOpen {
                ChestShop(waiting: nil,
                          onBought: { goUp() },
                          onClose: { isChestShopOpen = false })
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .top) { topScrim }
        .overlay(alignment: .top) { purse.opacity(isStamping ? 0 : 1) }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton(action: { back() })
                    .steppedAside(card != nil || isChestShopOpen || isStamping)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Button {
                    guard place == .hall, let who = TavernTalk.thing("tavern", hero: hero) else { return }
                    open(who)
                } label: {
                    Text(title)
                        .font(language.sectionFont)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .subtleShadow()
                }
                .buttonStyle(.plain)
                .steppedAside(isStamping)
                .accessibilityHint(place == .hall ? language("About the tavern", "Про таверну") : "")
            }
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
        .task { await load() }
        .onAppear {
            isOnScreen = true
            AmbientManager.shared.setZone(.tavern)
            startRemarks()
            startNoises()
            #if DEBUG
            TavernPreviewView.ask = { answer($0) }
            #endif
        }
        .onDisappear {
            isOnScreen = false
            remarks?.cancel()
            noises?.cancel()
            NPCVoice.shared.stop()
            AmbientManager.shared.setZone(.hub)
        }
    }

    private var title: String {
        switch place {
        case .hall: language("Tavern", "Таверна")
        case .room: language.city(room.name)
        case .trophies: language("Trophy wall", "Стена трофеев")
        }
    }

    // MARK: - The hall

    private var hall: some View {
        GeometryReader { geo in
            let scale = geo.size.height / TavernArt.hallSize.height
            let width = TavernArt.hallSize.width * scale
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        Image("tavern-hall")
                            .resizable()
                            .interpolation(.high)
                            .frame(width: width, height: geo.size.height)
                            .accessibilityHidden(true)

                        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isOnScreen || place != .hall)) { timeline in
                            let t = timeline.date.timeIntervalSinceReferenceDate - life.epoch
                            let frame = life.frame(at: t, lighting: TavernScene.lighting, still: reduceMotion)
                            let motion = reduceMotion ? TavernMotion() : clock.motion(at: t)
                            let unit = scale * TavernHall.unit
                            let seen = camera.seen(unit: unit)
                            ZStack(alignment: .topLeading) {
                                if !reduceMotion { TavernWarpLayer(motion: motion, unit: unit, seen: seen) }
                                pieces(frame, motion, scale)
                                blinks(frame, motion, scale)
                                glow(width: width, height: geo.size.height, strength: drink == .water ? 1 : 0)
                                    .saturation(0)
                                TavernLightLayer(lighting: TavernScene.lighting, artSize: TavernArt.hallSize, scale: scale, strength: frame.light)
                                glow(width: width, height: geo.size.height,
                                     strength: drink == .water ? 0 : 0.62 + (reduceMotion ? 0 : 0.38 * sin(t * 2.6)))
                                    .blendMode(.plusLighter)
                                if !reduceMotion { TavernParticles(motion: motion, unit: unit, seen: seen, isSober: drink == .water) }
                            }
                            .frame(width: width, height: geo.size.height, alignment: .topLeading)
                        }
                        .allowsHitTesting(false)

                        studs(scale)

                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: width, height: geo.size.height)
                            .onTapGesture(coordinateSpace: .local) { location in
                                tapped(at: CGPoint(x: location.x / scale, y: location.y / scale))
                            }
                            .accessibilityHidden(true)

                        tabs(scale)
                        accessibleSpots(scale)

                        if let remark, let host = TavernScene.hosts.first(where: { $0.id == remark.host }) {
                            // Over his head; under those upstairs, whose heads are by the title.
                            let below = host.isUpstairs
                            NPCRemark(name: remark.isNamed ? language.city(TavernTalk.tab(host.id)) : nil,
                                      line: NPCLine(language.city(remark.line), spoken: [remark.line], language: language, turn: remark.turn),
                                      tail: below ? .none : .bottom(min(170, max(14, 92 + host.mouth.x * scale - remark.middle)))) { hush() }
                                .frame(width: 210)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(width: 210, height: 1, alignment: below ? .top : .bottom)
                                .position(x: remark.middle,
                                          y: host.mouth.y * scale + (below ? 0 : -LayoutConstants.npcBubbleTailOut))
                                .transition(.opacity)
                                .id(remark.turn)
                        }

                        mark("start", at: TavernScene.start * scale)
                        #if DEBUG
                        mark("look", at: lookAt * scale)
                        #endif
                    }
                    .frame(width: width, height: geo.size.height, alignment: .topLeading)
                    // The hall ends at its walls: a pull past them showed the dark behind (Art, 2026-12-30).
                    .background(ScrollBounceDisabler())
                    .background {
                        GeometryReader { content in
                            Color.clear.preference(key: TavernScrollKey.self, value: content.frame(in: .named("tavern-hall")).minX)
                        }
                    }
                }
                .coordinateSpace(name: "tavern-hall")
                .scrollBounceBehavior(.basedOnSize)
                .onPreferenceChange(TavernScrollKey.self) { minX in
                    camera.x = -minX
                    camera.width = geo.size.width
                    camera.scale = scale
                }
                .onAppear {
                    camera.width = geo.size.width
                    camera.scale = scale
                    guard !camera.hasStarted else { return }
                    camera.hasStarted = true
                    proxy.scrollTo("start", anchor: .center)
                }
                #if DEBUG
                .onChange(of: lookAt) { proxy.scrollTo("look", anchor: .center) }
                #endif
            }
        }
    }

    /// A place to scroll to. Laid out there, not moved there: `.position` leaves the view as wide as
    /// the hall, and the hall opened on its middle.
    private func mark(_ id: String, at x: CGFloat) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: max(0, x), height: 1)
            Color.clear.frame(width: 1, height: 1).id(id)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The blue blood of the painting, alone: it glows over the dark.
    private func glow(width: CGFloat, height: CGFloat, strength: Double) -> some View {
        Image("tavern-glow")
            .resizable()
            .frame(width: width, height: height)
            .opacity(strength)
    }

    /// Grotmund's rag and Osric's mug, turned about their pivots, carried by their bodies.
    private func pieces(_ frame: TavernFrame, _ motion: TavernMotion, _ scale: CGFloat) -> some View {
        ForEach(["groth", "osric"], id: \.self) { id in
            if let piece = TavernArt.pieces[id] {
                let angle = id == "groth" ? frame.groth : frame.osric
                let shift = motion[TavernHall.hands[id] ?? id].shift
                Image("tavern-piece-\(id)")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: piece.frame.width * scale, height: piece.frame.height * scale)
                    .rotationEffect(.degrees(angle), anchor: UnitPoint(x: (piece.pivot.x - piece.frame.minX) / piece.frame.width,
                                                                       y: (piece.pivot.y - piece.frame.minY) / piece.frame.height))
                    .offset(x: (piece.frame.minX + shift.width) * scale, y: (piece.frame.minY + shift.height) * scale)
            }
        }
    }

    /// The shut eyes, turned with the head they are on.
    private func blinks(_ frame: TavernFrame, _ motion: TavernMotion, _ scale: CGFloat) -> some View {
        ForEach(Array(TavernArt.blinks.keys).sorted(), id: \.self) { id in
            if let box = TavernArt.blinks[id], let head = TavernHall.zones[TavernHall.eyes[id] ?? id] {
                let pose = motion[head.id]
                let pivotX: CGFloat = (head.pivot.x * TavernHall.unit - box.minX) / box.width
                let pivotY: CGFloat = (head.pivot.y * TavernHall.unit - box.minY) / box.height
                Image("tavern-blink-\(id)")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: box.width * scale, height: box.height * scale)
                    .rotationEffect(.radians(pose.turn), anchor: UnitPoint(x: pivotX, y: pivotY))
                    .offset(x: (box.minX + pose.shift.width) * scale, y: (box.minY + pose.shift.height) * scale)
                    .opacity(frame.blinks[id] == true ? 1 : 0)
            }
        }
    }

    /// Small gold studs on what can be touched (prototype v3).
    private func studs(_ scale: CGFloat) -> some View {
        ForEach(TavernScene.things.filter { $0.stud != nil }) { thing in
            if let stud = thing.stud {
                TavernStud()
                    .position(x: stud.x * scale, y: stud.y * scale)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A name over each head, and the way up to the rooms.
    private func tabs(_ scale: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(TavernScene.hosts.filter { !$0.isUpstairs }) { host in
                NPCNamePlate(name: language.city(TavernTalk.tab(host.id)))
                    .scaleEffect(0.72)
                    .position(x: host.tab.x * scale, y: host.tab.y * scale)
                if host.id == "gretta", hasQuest {
                    QuestSeal(side: 52)
                        // In a talk the bubble wears it: two at once would point at two things.
                        .opacity(talk == nil ? 1 : 0)
                        .position(x: host.tab.x * scale, y: host.tab.y * scale - 42)
                }
            }
            NPCNamePlate(name: language("Your room", "Твоя комната"))
                .scaleEffect(0.72)
                .position(x: TavernScene.doorTab.x * scale, y: TavernScene.doorTab.y * scale)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Gretta is where the quest of the door goes on.
    private var hasQuest: Bool { !FaceDoorTalk.topics(at: hero.door).isEmpty }

    /// For VoiceOver: every person and thing as a button where it stands.
    private func accessibleSpots(_ scale: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(TavernScene.hosts) { host in
                Color.clear
                    .frame(width: host.box.width * scale, height: host.box.height * scale)
                    .offset(x: host.box.minX * scale, y: host.box.minY * scale)
                    .accessibilityElement()
                    .accessibilityLabel(language.city(TavernTalk.tab(host.id)))
                    .accessibilityHint(host.id == "gretta" && hasQuest ? language("Has a quest for you", "У неё есть задание") : "")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { tapped(host.id) }
            }
            Color.clear
                .frame(width: TavernScene.door.width * scale, height: TavernScene.door.height * scale)
                .offset(x: TavernScene.door.minX * scale, y: TavernScene.door.minY * scale)
                .accessibilityElement()
                .accessibilityLabel(language("Your room", "Твоя комната"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { tapped("door") }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Touch

    private func tapped(at point: CGPoint) {
        guard let id = TavernScene.target(at: point) else { return }
        tapped(id)
    }

    private func tapped(_ id: String) {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        hush()
        clock.poke(id)
        if id == "door" { return goUp() }
        // The rat does not talk: it squeaks and jumps.
        if id == "rat" { return SFXManager.shared.play(.ratSqueak) }
        if let host = TavernScene.hosts.first(where: { $0.id == id }), host.isUpstairs { return speak(host) }
        if TavernTalk.hostIds.contains(id) {
            open(TavernTalk.host(id, hero: hero))
            if id == "groth" { Task { await StoryStore.shared.hear(.grotmund, for: appState.currentCharacter) } }
        } else if let who = TavernTalk.thing(id, hero: hero) {
            open(who)
        }
    }

    // MARK: - Talk

    private func open(_ who: TavernTalk.Who) {
        turn += 1
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = Talk(id: turn, who: who) }
    }

    private func endTalk() {
        guard talk != nil else { return }
        NPCVoice.shared.stop()
        withAnimation(.easeOut(duration: MotionConstants.fast)) { talk = nil }
    }

    private func talkView(_ talk: Talk) -> some View {
        ZStack {
            Button(action: endTalk) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .ignoresSafeArea()
            .accessibilityLabel(language("End the talk", "Закончить разговор"))

            NPCTalkPanel(portrait: talk.who.portrait, name: talk.who.name, greeting: talk.who.greeting,
                         topics: talk.who.topics,
                         bottomInset: LayoutConstants.safeAreaBottom,
                         onBook: { bookLink = LoreLink(id: $0) },
                         heroLevel: level, isThing: talk.who.isThing, isQuest: talk.who.isQuest,
                         onDeed: { perform($0) })
                .id(talk.id)
                .ignoresSafeArea(edges: .bottom)
        }
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
        .accessibilityAction(.escape) { endTalk() }
    }

    private func perform(_ deed: String) {
        guard let deed = TavernTalk.Deed(rawValue: deed) else { return }
        switch deed {
        case .lock:
            endTalk()
            withAnimation(.easeOut(duration: MotionConstants.fast)) { card = .lock }
        case .fingers:
            endTalk()
            withAnimation(.easeOut(duration: MotionConstants.fast)) { card = .fingers }
        case .room:
            endTalk()
            goUp()
        case .chests:
            endTalk()
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isChestShopOpen = true }
        case .descent:
            endTalk()
            appState.mainPath.append(AppRoute.dungeonRush)
        case .takeDoor:
            takeDoor()
        case .bar:
            endTalk()
            poured = nil
            withAnimation(.easeOut(duration: MotionConstants.fast)) { card = .bar }
        case .cellar:
            endTalk()
            appState.mainPath.append(AppRoute.tavernCellar)
        case .door:
            endTalk()
            appState.mainPath.append(AppRoute.dungeonRush)
        case .mine:
            endTalk()
            appState.mainPath.append(AppRoute.goldMine)
        case .groth, .mort, .gretta, .thorgul:
            if place != .hall { place = .hall }
            open(TavernTalk.host(deed.rawValue, hero: hero))
        case .vial, .find:
            take(deed)
        }
    }

    /// The quest of the door: the server writes it down, the seal comes down.
    private func takeDoor() {
        guard !isTaking else { return }
        isTaking = true
        Task { @MainActor in
            defer { isTaking = false }
            guard await FaceDoorStore.shared.act(.take, for: appState.currentCharacter) != nil else {
                appState.showToast(language("She did not hear you", "Она не расслышала"),
                                   subtitle: language("No connection. Try again.", "Нет связи. Попробуй ещё раз."), type: .error)
                return
            }
            endTalk()
            isStamping = true
        }
    }

    /// The vial or the find: the server gives it, the ribbon says what it was, and the talk goes on
    /// with the wait till tomorrow in its place.
    private func take(_ gift: TavernTalk.Deed) {
        guard !isTaking, let characterId = appState.currentCharacter?.id else { return }
        isTaking = true
        Task { @MainActor in
            defer { isTaking = false }
            guard let answer = await TavernGifts.take(gift, characterId: characterId) else {
                gifts = await TavernGifts.load(characterId: characterId) ?? gifts
                appState.showToast(language("Not today", "Сегодня нет"), type: .info)
                return
            }
            if gift == .vial { gifts?.vial = .init(ready: false, nextAt: answer.nextAt) } else { gifts?.find = .init(ready: false, nextAt: answer.nextAt) }
            // The talk goes on with the answers as they are now: the vial just drunk was still offered.
            if let talk, TavernTalk.hostIds.contains(talk.who.id) {
                self.talk = Talk(id: talk.id, who: TavernTalk.host(talk.who.id, hero: hero))
            }
            HapticManager.success()
            SFXManager.shared.play(.uiRewardClaim)
            if let gold = answer.gold {
                let before = appState.currentCharacter?.gold ?? gold
                appState.currentCharacter?.gold = gold
                appState.showToast(language("+\(max(0, gold - before)) gold", "+\(max(0, gold - before)) золота"), type: .reward)
            } else {
                let isStamina = answer.consumableType == "stamina_potion_small"
                appState.showToast(isStamina ? language("+1 Small Stamina Potion", "+1 Малое зелье выносливости")
                                             : language("+1 Small Health Potion", "+1 Малое зелье здоровья"),
                                   type: .reward)
                // The flask by the HP bar counts the bag.
                _ = await InventoryService(appState: appState).loadInventory()
            }
        }
    }

    @ViewBuilder
    private func cardView(_ card: Card) -> some View {
        switch card {
        case .lock:
            TavernLockCard(onClose: closeCard, onReceipt: {
                withAnimation(.easeOut(duration: MotionConstants.fast)) { self.card = .fingers }
            })
        case .fingers:
            TavernFingersCard(hasThumb: hero.hasThumb, onClose: closeCard, onBook: { bookLink = LoreLink(id: $0) })
        case .bar:
            if let bar = gifts?.bar {
                TavernBarCard(bar: bar, gold: appState.currentCharacter?.gold ?? 0, pouring: pouring, poured: poured,
                              onBuy: { pour($0) }, onClose: closeCard)
            }
        }
    }

    /// Gold down, mug up: the server pours, and the hall changes before his eyes.
    private func pour(_ drink: TavernDrink) {
        guard pouring == nil, let characterId = appState.currentCharacter?.id else { return }
        pouring = drink
        Task { @MainActor in
            defer { pouring = nil }
            guard let answer = await TavernGifts.buy(drink, characterId: characterId) else {
                // Taken on another phone, or no connection: show the counter as it is.
                gifts = await TavernGifts.load(characterId: characterId) ?? gifts
                HapticManager.error()
                appState.showToast(language("He did not pour it", "Не налил"),
                                   subtitle: language("Your gold is with you. Try again.", "Золото при тебе. Попробуй ещё раз."), type: .error)
                return
            }
            appState.currentCharacter?.gold = answer.gold
            gifts?.bar = answer.bar
            poured = drink
            clock.poke("groth")
            HapticManager.success()
            SFXManager.shared.play(.coinsJingle)
            try? await Task.sleep(for: .milliseconds(350))
            SFXManager.shared.play(.potionUse)
            if drink == .beer3 || drink == .blood {
                try? await Task.sleep(for: .milliseconds(450))
                SFXManager.shared.play(.magicShimmer)
            }
        }
    }

    private func closeCard() {
        withAnimation(.easeOut(duration: MotionConstants.fast)) { card = nil }
    }

    // MARK: - Up and down the stairs

    /// Up to the room: with no chest there is no room yet, and the chests are offered.
    private func goUp() {
        guard ChestStore.shared.isOwned else {
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isChestShopOpen = true }
            return
        }
        hush()
        SFXManager.shared.play(.doorCreak)
        walk(to: .room)
        guard !hasSeenRoom else { return }
        hasSeenRoom = true
        isAtDoor = true
    }

    /// The narrator, on the way in.
    private var doorWord: some View {
        NPCRemark(name: nil, line: NPCLine.said(TavernTalk.yourRoom, in: language)) { isAtDoor = false }
            .frame(maxWidth: 300)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, LayoutConstants.spaceXL)
            .transition(.opacity)
            .task {
                NPCVoice.shared.speak(TavernTalk.yourRoom, in: language)
                try? await Task.sleep(for: .seconds(7))
                withAnimation(.easeOut(duration: MotionConstants.fast)) { isAtDoor = false }
            }
    }

    private func back() {
        switch place {
        case .trophies: withAnimation(.easeOut(duration: MotionConstants.fast)) { place = .room }
        case .room: walk(to: .hall)
        case .hall: if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        }
    }

    /// The screen goes dark and the other place is simply there (as a door in the city).
    private func walk(to next: Place) {
        guard !reduceMotion else {
            place = next
            return
        }
        withAnimation(.easeIn(duration: 0.22)) { isDark = true } completion: {
            place = next
            withAnimation(.easeOut(duration: 0.26)) { isDark = false }
        }
    }

    // MARK: - Remarks

    /// Nothing lies over the hall.
    private var isQuiet: Bool { place == .hall && talk == nil && card == nil && !isChestShopOpen && !isStamping }

    private func sees(_ host: TavernScene.Host) -> Bool {
        let x = host.mouth.x * camera.scale - camera.x
        return x > 90 && x < camera.width - 90
    }

    /// Now and then someone in sight says a line, unasked, aloud.
    private func startRemarks() {
        remarks?.cancel()
        guard !reduceMotion else { return }
        remarks = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 5...10)))
                guard !Task.isCancelled else { return }
                guard isQuiet, remark == nil, !GuideManager.shared.isRunning else { continue }
                guard let host = TavernScene.hosts.filter(sees).randomElement() else { continue }
                // He is clean: they notice.
                let odd = drink == .water && Double.random(in: 0...1) < 0.7 ? TavernTalk.aboutSober(host.id) : nil
                guard let line = odd ?? TavernTalk.remarks(host.id).randomElement() else { continue }
                await say(line, by: host)
            }
        }
    }

    /// A tap on one of those upstairs: his next line.
    private func speak(_ host: TavernScene.Host) {
        let lines = TavernTalk.remarks(host.id)
        guard !lines.isEmpty else { return }
        let next = said[host.id] ?? 0
        said[host.id] = next + 1
        switch host.id {
        case "skeleton": SFXManager.shared.play(.teethClatter, level: 0.6)
        case "wolf": SFXManager.shared.play(.creatureGrowl, level: 0.4)
        default: break
        }
        Task { @MainActor in await say(lines[next % lines.count], by: host) }
    }

    /// The bubble stands while the voice lasts, and long enough to be read without one.
    private func say(_ line: String, by host: TavernScene.Host) async {
        turn += 1
        let mine = turn
        if line == TavernTalk.toast { clock.toast() } else { clock.poke(host.id) }
        NPCVoice.shared.speak(line, in: language)
        let half: CGFloat = 105 + LayoutConstants.spaceSM
        let middle = min(camera.x + camera.width - half, max(camera.x + half, host.mouth.x * camera.scale))
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            remark = Remark(host: host.id, line: line, turn: mine, isNamed: host.isUpstairs, middle: middle)
        }
        let voice = await NPCVoice.shared.seconds(ofPlaying: [line], in: language)
        let read = 1.6 + Double(language.city(line).count) * 0.06
        try? await Task.sleep(for: .seconds(max(3.2, read, (voice ?? 0) + 1.2)))
        if remark?.turn == mine { hush() }
    }

    /// The house itself: the rat, a door in the draught, somebody's coins.
    private func startNoises() {
        noises?.cancel()
        noises = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 7...15)))
                guard !Task.isCancelled else { return }
                guard isQuiet, remark == nil else { continue }
                switch Int.random(in: 0...2) {
                case 0:
                    clock.poke("rat")
                    SFXManager.shared.play(.ratSqueak, level: 0.4)
                case 1: SFXManager.shared.play(.coinsJingle, level: 0.25)
                default: SFXManager.shared.play(.doorCreak, level: 0.25)
                }
            }
        }
    }

    private func hush() {
        guard let remark else { return }
        NPCVoice.shared.stop(remark.line)
        withAnimation(.easeOut(duration: MotionConstants.fast)) { self.remark = nil }
    }

    // MARK: - Top

    /// Darkens the beams behind the title and the purse.
    private var topScrim: some View {
        LinearGradient(
            colors: [
                DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityOpaque),
                DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityStrong),
                .clear,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 110)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }

    /// The account's wallet: every hero carries the same one.
    private var purse: some View {
        HeroPurse(
            gold: appState.currentCharacter?.gold ?? 0,
            gems: appState.currentCharacter?.gems ?? 0,
            staminaOf: appState.currentCharacter,
            opensShop: true
        )
        .padding(.top, LayoutConstants.spaceXS)
        .allowsHitTesting(talk == nil && card == nil && !isChestShopOpen)
        .opacity(card == nil && !isChestShopOpen ? 1 : 0)
    }

    // MARK: - Loading

    /// The chest decides the room; the trials slain decide the trophies. A failure keeps what was
    /// known and says nothing: the room and the wall show what they last knew.
    private func load() async {
        await FaceDoorStore.shared.load(for: appState.currentCharacter)
        gifts = await TavernGifts.load(characterId: appState.currentCharacter?.id)
        _ = await StashService(appState: appState).loadStash()
        if let snapshot = await DungeonService(appState: appState).getProgress() {
            cache.cacheDungeonProgress(snapshot.progress)
        }
    }
}

// MARK: - Where the hall is scrolled to

/// Read by the remarks only, so a scroll redraws nothing.
final class TavernCamera {
    var x: CGFloat = 0
    var width: CGFloat = 0
    var scale: CGFloat = 0
    var hasStarted = false

    /// The part of the hall on the screen, in scene units, with a margin for a swipe.
    func seen(unit: CGFloat) -> CGRect {
        guard unit > 0, width > 0 else { return CGRect(origin: .zero, size: TavernHall.size) }
        return CGRect(x: (x - 80) / unit, y: 0, width: (width + 160) / unit, height: TavernHall.size.height)
    }
}

private struct TavernScrollKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// A small gold diamond on a thing that can be touched.
private struct TavernStud: View {
    var body: some View {
        Rectangle()
            .fill(LinearGradient(colors: [DarkFantasyTheme.goldBright.opacity(0.95), DarkFantasyTheme.gold, DarkFantasyTheme.goldDim],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Rectangle().strokeBorder(DarkFantasyTheme.npcFrameBronze, lineWidth: 1))
            .frame(width: 9, height: 9)
            .rotationEffect(.degrees(45))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 2, y: 1)
    }
}
