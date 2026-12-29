import SwiftUI

// MARK: - The Library (the Book on its shelves)
//
// 2026-12-26, Art: the Book was a template list; he wants a cellar library: volumes on a
// shelf, one flies to the table and opens, pages turn, a candle on the table is the light.
// The same room stands on the site (`wiki.html` in hexbound-landing), and the art is the
// site's (`scripts/lore_library_assets.py`).
//
// Exceptions to the motion rules, on purpose (Art approved the prototype): the volume scales
// up from its place on the shelf, and the candle and the vermin never stop. Reduce Motion:
// everything stands still, a volume is simply open.

/// Where things stand. The room is painted for 390 × 844; the shelves keep to the painting,
/// the open page keeps to the screen, so its type is never scaled.
struct LoreStage: Equatable {
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat

    static let headerHeight: CGFloat = 48
    /// Empty paper under the last line, over the torn edge.
    static let pageFoot: CGFloat = 40

    /// Points per unit of the painting.
    var scale: CGFloat { size.height / 844 }
    var left: CGFloat { (size.width - 390 * scale) / 2 }

    func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
        CGRect(x: left + x * scale, y: y * scale, width: width * scale, height: height * scale)
    }

    func spine(_ volume: LoreVolume) -> CGRect {
        // Eight volumes share the upper shelf (the site's step: 39 a spine).
        volume.craft == nil
            ? rect(47 + 39 * CGFloat(volume.id), 342 - volume.height, 39, volume.height)
            : rect(52 + 41 * CGFloat(volume.id - LoreVolume.volumes.count), 530 - volume.height, 40, volume.height)
    }

    var rack: CGRect { rect(229, 404, 126, 126) }

    /// The open page: from under the header to over the plate.
    var page: CGRect {
        let y = top + Self.headerHeight + LayoutConstants.spaceSM
        return CGRect(x: 12, y: y, width: size.width - 24, height: plateY - LayoutConstants.spaceSM - y)
    }

    var plateY: CGFloat { size.height - max(bottom, LayoutConstants.spaceMD) - 56 }

    func home(_ taken: LoreLibraryModel.Taken) -> CGRect {
        switch taken {
        case .volume(let id): spine(LoreVolume.all[id])
        case .scrolls: rack
        }
    }

    func flame(isOpen: Bool) -> CGPoint {
        isOpen
            // On the table both times: by the page's lower corner, clear of the plate; under the shelves.
            ? CGPoint(x: size.width - 72 * scale, y: size.height - 152 * scale)
            : CGPoint(x: left + 78 * scale, y: 664 * scale)
    }
}

struct LoreLibraryView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var model: LoreLibraryModel
    /// The page to open at, by its id; the shelves otherwise. Used once.
    @State private var opening: String?
    /// The step of that page's rules to go down to. Used once.
    @State private var openingRule: Int?
    /// A thing to open at, by its catalog id (The Tale of an item). Used once.
    @State private var openingThing: String?
    /// Volume VIII at its contents (The Collection). Used once.
    @State private var opensThings: Bool
    /// Where the candle was carried to; nil = its own place.
    @State private var flame: CGPoint?
    @State private var grabbedAt: CGPoint?
    @State private var zoneBefore: AmbientZone?
    @State private var hasNotedZone = false
    /// How far the finger has carried the sheet; it falls back when let go.
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.18))) private var pull: CGFloat = 0
    /// Where a sheet that was let go flies; 0 = no sheet in the air.
    @State private var thrown: CGFloat = 0
    @State private var quests: QuestBookModel
    /// The quest book opens by itself at the day's quests. Used once.
    @State private var opensToday: Bool
    private let isOnWorldMap: Bool
    private let today: DailyQuestsViewModel?

    /// `isOnWorldMap`: opened from the map, so a seal that leads beyond the wall rides there on it.
    init(opening: String? = nil, openingRule: Int? = nil, openingThing: String? = nil, opensThings: Bool = false, isOnWorldMap: Bool = false,
         today: DailyQuestsViewModel? = nil, opensToday: Bool = false,
         model: LoreLibraryModel? = nil, quests: QuestBookModel? = nil) {
        _opening = State(initialValue: opening)
        _openingRule = State(initialValue: openingRule)
        _openingThing = State(initialValue: openingThing)
        _opensThings = State(initialValue: opensThings)
        _model = State(initialValue: model ?? LoreLibraryModel())
        _quests = State(initialValue: quests ?? QuestBookModel())
        _opensToday = State(initialValue: opensToday)
        self.today = today
        self.isOnWorldMap = isOnWorldMap
    }

    /// Something from the room is before the reader's eyes.
    private var isReading: Bool { model.taken != nil || quests.isTaken }
    private var story: StoryProgress? { StoryStore.shared.story(of: appState.currentCharacter) }
    private var door: FaceDoorQuest.Stage? { FaceDoorStore.shared.stage(of: appState.currentCharacter) }

    private var heroLevel: Int { appState.currentCharacter?.level ?? 1 }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let stage = LoreStage(
                size: CGSize(width: proxy.size.width, height: proxy.size.height + insets.top + insets.bottom),
                top: insets.top, bottom: insets.bottom
            )
            ZStack(alignment: .topLeading) {
                room(stage)
                shelves(stage)
                    .allowsHitTesting(!isReading)
                    .accessibilityHidden(isReading)
                if !reduceMotion {
                    LoreLife(scale: stage.scale, left: stage.left, isPaused: model.isOpen || quests.isOpen)
                }
                DarkFantasyTheme.loreNight
                    .opacity(isReading ? 0.5 : 0)
                    .animation(.easeOut(duration: MotionConstants.normal), value: isReading)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                if let taken = model.taken { table(taken, stage) }
                if quests.isTaken { QuestBookView(book: quests, stage: stage, language: language, today: today, onTravel: { travel(to: $0) }) }
                // It lights the shelves only: over a page it covered the words (2026-12-27, Art).
                candle(stage)
                    .opacity(isReading ? 0 : 1)
                    .animation(.easeOut(duration: MotionConstants.normal), value: isReading)
                    .allowsHitTesting(!isReading)
                    .accessibilityHidden(isReading)
                header(stage)
                footPlate(stage)
                if !model.isLoaded, !isReading { notice(stage) }
                scenes(stage)
            }
            .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
            .clipped()
            .offset(y: -insets.top)
        }
        .background(DarkFantasyTheme.loreNight.ignoresSafeArea())
        .task { await load() }
        .task {
            quests.hasToday = today != nil
            quests.take(story: story, door: door, hero: appState.currentCharacter)
            if opensToday {
                opensToday = false
                // The room is seen first; the screen has come to rest.
                try? await Task.sleep(for: .milliseconds(350))
                quests.open(atToday: true)
            }
            await FaceDoorStore.shared.load(for: appState.currentCharacter)
            await StoryStore.shared.load(for: appState.currentCharacter)
        }
        .onChange(of: story) { quests.take(story: story, door: door, hero: appState.currentCharacter) }
        .onChange(of: door) { quests.take(story: story, door: door, hero: appState.currentCharacter) }
        .onAppear {
            model.isStill = reduceMotion
            quests.isStill = reduceMotion
            // Once: back from a place the book has led to, the zone is still that place's.
            // None is an answer too: a living dungeon has its own sound.
            if !hasNotedZone { (zoneBefore, hasNotedZone) = (AmbientManager.shared.currentZone, true) }
            AmbientManager.shared.setZone(.library)
            SFXManager.shared.preload([.scrollUnfurl, .waxStamp, .clothRustle])
        }
        .onDisappear {
            LibraryNews.shared.count(for: appState.currentCharacter)
            // Gone to another place already: that one has set its own sound.
            if AmbientManager.shared.currentZone == .library { AmbientManager.shared.setZone(zoneBefore) }
        }
        .onChange(of: reduceMotion) { _, still in
            model.isStill = still
            quests.isStill = still
        }
        .onChange(of: model.taken) { flame = nil }
        .accessibilityAction(.escape) {
            if quests.isOpen { quests.close() } else if model.isOpen { model.goBack() } else { dismiss() }
        }
    }

    private func load() async {
        ItemLoreSource.use(owner: appState.currentCharacter?.id)
        if let openingThing {
            model.open(atThing: openingThing)
            self.openingThing = nil
        } else if opensThings {
            model.openThings()
            opensThings = false
        }
        await model.load(language, heroLevel: heroLevel)
        if let opening, model.isLoaded {
            model.waitingRule = openingRule
            model.open(at: opening)
            self.opening = nil
            openingRule = nil
        }
    }

    private func travel(to place: LorePlace) {
        guard !model.isHeld else { return }
        dismiss()
        appState.travel(to: place, isOnWorldMap: isOnWorldMap)
    }

    // MARK: - The room

    private func room(_ stage: LoreStage) -> some View {
        Image("lore-room")
            .resizable()
            .scaledToFill()
            .frame(width: stage.size.width, height: stage.size.height)
            .clipped()
            .accessibilityHidden(true)
    }

    private func shelves(_ stage: LoreStage) -> some View {
        ZStack(alignment: .topLeading) {
            label(shelfLine, at: stage.rect(58, 148, 280, 24))
            ForEach(LoreVolume.volumes) { spine($0, stage) }
            label(language("THE FOUR CRAFTS", "ЧЕТЫРЕ РЕМЕСЛА"), at: stage.rect(58, 374, 160, 24))
            ForEach(LoreVolume.crafts) { spine($0, stage) }
            rack(stage)
            // The quest book and the things about it lie where the dice lay (Art, 2026-12-28).
            if quests.isThere {
                QuestTable(stage: stage, book: quests, language: language) {
                    HapticManager.light()
                    quests.open()
                }
            } else {
                die("lore-die-1", at: stage.rect(296, 716, 50, 52), lean: -8)
                die("lore-die-2", at: stage.rect(338, 748, 42, 43), lean: 14)
            }
        }
    }

    private var shelfLine: String {
        guard model.isLoaded else { return language("THE BOOK", "КНИГА") }
        let read = model.openIds.count
        return language("THE BOOK · \(read) OF \(model.total)", "КНИГА · \(read) ИЗ \(model.total)")
    }

    private func label(_ text: String, at rect: CGRect) -> some View {
        Text(text)
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreGold)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(width: rect.width, height: rect.height, alignment: .leading)
            .offset(x: rect.minX, y: rect.minY)
    }

    private func spine(_ volume: LoreVolume, _ stage: LoreStage) -> some View {
        let rect = stage.spine(volume)
        // Volume VI is bound in bone: dark lettering.
        let ink = volume.id == 5 ? DarkFantasyTheme.parchmentInk : DarkFantasyTheme.loreSpineInk
        let news = model.unreadCount(in: volume)
        let head: CGFloat = 38
        // The screen opens at zero size for a moment: a frame below zero is a fault to SwiftUI.
        let title = max(0, rect.height - head - 18)
        return Button {
            model.take(volume)
        } label: {
            ZStack(alignment: .top) {
                Image(volume.spineAsset)
                    .resizable()
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 3)
                Group {
                    if let numeral = volume.numeral {
                        Text(numeral).font(DarkFantasyTheme.loreSpine).lineLimit(1).minimumScaleFactor(0.6)
                    } else {
                        Image("lore-emblem-" + volume.key).resizable().scaledToFit()
                            .frame(width: 30, height: 30)
                    }
                }
                .frame(height: head)
                Text(volume.spine(in: language))
                    .font(language.spineFont)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: title, height: rect.width)
                    .rotationEffect(.degrees(-90))
                    .frame(width: rect.width, height: title)
                    .padding(.top, head)
            }
            .foregroundStyle(ink)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(volume.id == 5 ? 0 : 0.9), radius: 1, y: 1)
            .frame(width: rect.width, height: rect.height)
            .overlay(alignment: .topTrailing) {
                if news > 0 { CountStud(news).offset(x: 7, y: -11) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: rect.minX, y: rect.minY - (model.pulled == volume.id ? 24 * stage.scale : 0))
        .opacity(model.missing == volume.id ? 0 : 1)
        .accessibilityLabel(spineLabel(volume, news: news))
    }

    private func spineLabel(_ volume: LoreVolume, news: Int) -> String {
        let number = volume.numeral.map { language("Volume \($0), ", "Том \($0), ") } ?? ""
        let fresh = news > 0 ? language(", new pages: \(news)", ", новых страниц: \(news)") : ""
        return number + volume.title(in: language) + fresh
    }

    private func rack(_ stage: LoreStage) -> some View {
        let rect = stage.rack
        return Button {
            model.takeScrolls()
        } label: {
            Image("lore-rack")
                .resizable()
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 4)
                .frame(width: rect.width, height: rect.height)
                .overlay(alignment: .topLeading) {
                    Text(language("SCROLLS", "СВИТКИ"))
                        .font(DarkFantasyTheme.loreLabel)
                        .foregroundStyle(DarkFantasyTheme.loreGold)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
                        .fixedSize()
                        .offset(y: -28)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: rect.minX, y: rect.minY)
        .accessibilityLabel(language("Scrolls", "Свитки"))
    }

    private func die(_ name: String, at rect: CGRect, lean: Double) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: rect.width, height: rect.height)
            .rotationEffect(.degrees(lean))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 5)
            .offset(x: rect.minX, y: rect.minY)
            .accessibilityHidden(true)
    }

    // MARK: - The table

    /// The volume on its way and on the table: the page, the leaf turning over it, the cover.
    private func table(_ taken: LoreLibraryModel.Taken, _ stage: LoreStage) -> some View {
        let page = stage.page
        let home = stage.home(taken)
        let flight = model.flight
        let carried = thrown == 0 ? pull : thrown
        return ZStack(alignment: .topLeading) {
            // The sheet below: its edge shows, and all of it when the upper one is carried off.
            if model.volumeInHand?.craft == nil, model.taken != .scrolls {
                Image("lore-page-3")
                    .resizable()
                    .brightness(-0.14)
                    .rotationEffect(.degrees(0.8))
                    .offset(x: 9, y: 2)
                    .opacity(model.pageShown)
                    .accessibilityHidden(true)
            }
            ZStack {
                paper
                pages
                    .mask { fade }
                    .padding(margins(page))
                    .scrollDisabled(carried != 0)
            }
            .rotationEffect(.degrees(carried / 60))
            .offset(x: carried)
            .opacity(model.pageShown)

            if model.leafOpacity > 0 || model.isMoving {
                paper
                    .overlay(LinearGradient(colors: [DarkFantasyTheme.loreInkSoft.opacity(0.35), .clear], startPoint: .leading, endPoint: .center))
                    .rotation3DEffect(.degrees(model.leafAngle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
                    .opacity(model.leafOpacity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if let volume = model.volumeInHand { cover(volume, page) }
        }
        .frame(width: page.width, height: page.height)
        .scaleEffect(x: mix(home.width / page.width, 1, flight), y: mix(home.height / page.height, 1, flight), anchor: .topLeading)
        .offset(x: mix(home.minX, page.minX, flight), y: mix(home.minY, page.minY, flight))
        .opacity(model.bodyOpacity)
        .allowsHitTesting(model.isOpen)
        .simultaneousGesture(turning(page.width))
        .onChange(of: pull != 0) { _, isPulled in
            if isPulled {
                model.isHeld = true
            } else {
                // A moment later: the row under the finger must not take the lift for a tap.
                Task {
                    try? await Task.sleep(for: .milliseconds(80))
                    model.isHeld = false
                }
            }
        }
    }

    /// The sheet goes with the finger. Far enough, it flies off and the next one lies there;
    /// with nowhere to go it gives a little and falls back. Reduce Motion: the page changes at once.
    private func turning(_ width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 16)
            .updating($pull) { drag, pull, _ in
                let move = drag.translation
                guard !reduceMotion, model.isOpen, !model.isMoving, pull != 0 || abs(move.width) > abs(move.height) * 1.4 else { return }
                pull = model.neighbour(forward: move.width < 0) == nil ? move.width * 0.15 : move.width
            }
            .onEnded { drag in
                let move = drag.translation
                guard abs(move.width) > 60, abs(move.width) > abs(move.height) * 1.2,
                      let next = model.neighbour(forward: move.width < 0) else { return }
                if !reduceMotion {
                    thrown = move.width
                    withAnimation(.easeIn(duration: 0.2)) { thrown = move.width < 0 ? -width * 1.25 : width * 1.25 }
                }
                model.flick(to: next) { thrown = 0 }
            }
    }

    private func mix(_ a: CGFloat, _ b: CGFloat, _ share: CGFloat) -> CGFloat { a + (b - a) * share }

    /// Three sheets, none alike: a page always lies on the same one, the contents and the
    /// scrolls on the whole one. The sheet with the torn corner went with the candle that
    /// stood in it: the words ran off the paper onto the table.
    private var sheet: Int {
        switch model.page {
        case .entry(let id), .thing(let id): id.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 3 } + 1
        case .contents, .deeds, .scrolls: 3
        }
    }

    /// The words keep to the paper: clear of the first sheet's torn corner and the second's burnt foot.
    private func margins(_ page: CGRect) -> EdgeInsets {
        EdgeInsets(top: sheet == 1 ? page.height * 0.125 : 36, leading: 34,
                   bottom: sheet == 2 ? page.height * 0.165 : 34, trailing: 32)
    }

    /// The last line in sight fades out: more to scroll, and no line cut in half.
    private var fade: some View {
        VStack(spacing: 0) {
            Rectangle()
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28)
        }
        .padding(.horizontal, -LayoutConstants.spaceSM)
    }

    private var paper: some View {
        Image("lore-page-\(sheet)")
            .resizable()
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 10, y: 8)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var pages: some View {
        switch model.page {
        case .contents:
            if let volume = model.volumeInHand { LoreBookMenu(model: model, volume: volume) }
        case .thing(let id):
            LoreThingPage(model: model, catalogId: id, heroLevel: heroLevel).id("thing-" + id)
        case .entry(let id):
            if let entry = model.entry(id) {
                LoreEntryPage(model: model, entry: entry, heroLevel: heroLevel, onTravel: { travel(to: $0) })
                    .id(id)
            }
        case .deeds:
            LoreDeedsPage(model: model, onTravel: { travel(to: $0) })
        case .scrolls:
            LoreScrollsPage(language: language)
        }
    }

    private func cover(_ volume: LoreVolume, _ page: CGRect) -> some View {
        let width = page.width + 20
        let height = min(width / volume.coverAspect, page.height + 20)
        return Image(volume.coverAsset)
            .resizable()
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 12, y: 10)
            .frame(width: width, height: height)
            .rotation3DEffect(.degrees(model.coverAngle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
            .opacity(model.coverOpacity)
            .offset(x: -10, y: (page.height - height) / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - The candle

    private func candle(_ stage: LoreStage) -> some View {
        let own = stage.flame(isOpen: model.taken != nil)
        return LoreCandle(
            flame: flame ?? own, scale: stage.scale, size: stage.size, isHeld: grabbedAt != nil, isReading: model.isOpen,
            onDrag: { move in
                let start = grabbedAt ?? flame ?? own
                grabbedAt = start
                flame = CGPoint(x: min(max(start.x + move.width, 24), stage.size.width - 24),
                                y: min(max(start.y + move.height, stage.top + 60), stage.size.height - 44))
            },
            onDrop: { grabbedAt = nil },
            label: language("The candle. Drag it to move the light.", "Свеча. Потяни, чтобы сдвинуть свет.")
        )
    }

    // MARK: - Over the light: the header, the plate, the wait

    private func header(_ stage: LoreStage) -> some View {
        ZStack {
            Text(headline)
                .font(language.titleFont)
                .foregroundStyle(DarkFantasyTheme.loreGold)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 64)
                .accessibilityAddTraits(.isHeader)
            HStack {
                if model.isOpen || quests.isOpen {
                    Button { back() } label: { ForgedBackArrow() }
                        .buttonStyle(.forgedBack)
                        .accessibilityLabel(backWord)
                }
                Spacer()
                // Always here, over an open page too: one tap back to the item, the map or
                // the city the reader came from (2026-12-27, Art).
                Button { dismiss() } label: { GameGlyph("xmark") }
                    .buttonStyle(.closeButton)
                    .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
                    .accessibilityLabel(language("Leave the library", "Выйти из библиотеки"))
            }
            .padding(.horizontal, LayoutConstants.spaceSM)
        }
        .frame(width: stage.size.width, height: LoreStage.headerHeight)
        .offset(y: stage.top)
    }

    private var headline: String {
        if quests.isTaken {
            return quests.story == nil ? language("Daily Quests", "Дела на сегодня") : language("The Path", "Путь")
        }
        switch model.taken {
        case .volume(let id):
            if model.page == .contents { return language("The Book", "Книга") }
            let volume = LoreVolume.all[id]
            return [volume.numeral, volume.title(in: language)].compactMap { $0 }.joined(separator: "  ")
        case .scrolls: return language("Scrolls", "Свитки")
        case nil: return language("The Library", "Библиотека")
        }
    }

    private var backWord: String {
        if quests.isTaken { return language("Put the book down", "Положить книгу") }
        if model.pageBehind != nil { return language("Back to the page", "Назад к странице") }
        if model.isFromDeeds { return language("Back to the list", "Назад к списку") }
        return model.taken == .scrolls ? language("Roll it up", "Свернуть") : language("Back on the shelf", "На полку")
    }

    private func back() {
        HapticManager.light()
        if quests.isOpen { quests.close() } else { model.goBack() }
    }

    @ViewBuilder
    private func footPlate(_ stage: LoreStage) -> some View {
        if quests.isOpen {
            // The story is shut: one sheet, nowhere to turn to.
            if quests.story != nil { questPlates(stage) }
        } else if model.isOpen {
            if model.hasContentsBehind {
                plate(stage)
            } else if let page = model.pageBehind {
                markPlate(page, stage)
            }
        }
    }

    /// What the quest book shows over everything: the well and the title cards.
    @ViewBuilder
    private func scenes(_ stage: LoreStage) -> some View {
        if let said = quests.turnLines { QuestTurn(said: said, stage: stage, language: language).transition(.opacity) }
        if let act = quests.card {
            QuestActCard(act: act, language: language) { quests.dismissCard() }
                .id(act.act)
                .transition(.opacity)
        }
    }

    /// The one button of a page: its volume's contents, with the page's number on it.
    private func plate(_ stage: LoreStage) -> some View {
        let number = model.pageNumber
        let word = language("Contents", "Оглавление")
        return Button {
            HapticManager.light()
            model.showContents()
        } label: {
            // The numbers in Oswald: Pirata's zero reads as an eight.
            Text.plate(number.map { "\(word)  \($0.place) / \($0.count)" } ?? word)
                .font(language.rowFont)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .buttonStyle(.secondary)
        .accessibilityLabel(number.map { language("\(word), page \($0.place) of \($0.count)", "\(word), страница \($0.place) из \($0.count)") } ?? word)
        .frame(width: 236 * min(1, stage.size.width / 390))
        .frame(width: stage.size.width)
        .offset(y: stage.plateY)
        .transition(.opacity)
    }

    /// Under the quest book: its contents (from there, the quest to do now), and the ribbon to
    /// the day's quests and back.
    private func questPlates(_ stage: LoreStage) -> some View {
        let isContents = quests.sheet == .contents
        let place = quests.sheets.firstIndex(of: quests.sheet) ?? 0
        let word = isContents ? language("To the Quest", "К заданию") : language("Contents", "Оглавление")
        let room = max(LayoutConstants.spaceSM, stage.size.width - 2 * LayoutConstants.spaceMS)
        return HStack(spacing: LayoutConstants.spaceSM) {
            Button {
                HapticManager.light()
                quests.turn(to: isContents ? quests.now : .contents, width: stage.page.width)
            } label: {
                // Beside the ribbon there is no room for the number: the words ran onto the rim.
                Text.plate(isContents || today != nil ? word : "\(word)  \(place) / \(quests.sheets.count - 1)")
                    .font(language.rowFont)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .buttonStyle(.secondary)
            .frame(width: today == nil ? 236 * min(1, stage.size.width / 390) : (room - LayoutConstants.spaceSM) * 0.54)
            if let today { todayRibbon(today, stage).frame(width: (room - LayoutConstants.spaceSM) * 0.46) }
        }
        .frame(width: stage.size.width)
        .offset(y: stage.plateY)
        .transition(.opacity)
    }

    private func todayRibbon(_ today: DailyQuestsViewModel, _ stage: LoreStage) -> some View {
        let isToday = quests.sheet == .today
        let count = isToday ? 0 : today.claimable
        return Button {
            HapticManager.light()
            quests.turn(to: isToday ? quests.now : .today, width: stage.page.width)
        } label: {
            Text(isToday ? language("The Story", "К сюжету") : language("Today", "Сегодня"))
                .font(language.rowFont)
                .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 1, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, LayoutConstants.spaceMS)
                // The ribbon's torn tail.
                .padding(.trailing, 34)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background {
                    Image("lore-ribbon-0").resizable()
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 3)
                }
                .overlay(alignment: .topTrailing) {
                    if count > 0 { CountStud(count).offset(x: -14, y: -8) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(count > 0 ? language("to take: \(count)", "можно забрать: \(count)") : "")
    }

    /// The one button of the menu: a ribbon into the page it was opened from, or out of it.
    private func markPlate(_ page: LoreLibraryModel.Page, _ stage: LoreStage) -> some View {
        let word = model.isMarked(page)
            ? language("Remove Bookmark", "Вынуть закладку")
            : language("Bookmark My Page", "Заложить страницу")
        return Button {
            HapticManager.light()
            SFXManager.shared.play(.clothRustle)
            model.toggleMark(page)
        } label: {
            Text(word)
                .font(language.rowFont)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .buttonStyle(.secondary)
        .frame(width: 236 * min(1, stage.size.width / 390))
        .frame(width: stage.size.width)
        .offset(y: stage.plateY)
        .transition(.opacity)
    }

    @ViewBuilder
    private func notice(_ stage: LoreStage) -> some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            if model.hasFailed {
                Text(language("The book would not open.", "Книга не открылась."))
                    .font(language.sectionFont)
                Text(language("Check the connection and try again.", "Проверь связь и попробуй ещё раз."))
                    .font(language.italicFont)
                Button { Task { await load() } } label: { Text(language("Try Again", "Ещё раз")) }
                    .buttonStyle(.compactPrimary)
            } else {
                ForgedSeal(size: 64)
            }
        }
        .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
        .multilineTextAlignment(.center)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
        .padding(.horizontal, LayoutConstants.spaceLG)
        .frame(width: stage.size.width)
        .offset(y: 600 * stage.scale)
    }
}
