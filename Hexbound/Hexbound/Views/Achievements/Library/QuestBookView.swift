import SwiftUI

// MARK: - The quest book before the eyes

/// The book on its way from the table, its cover, the sheets. The header, the plate at the
/// foot and the title cards are the Library's to lay over it.
struct QuestBookView: View {
    let book: QuestBookModel
    let stage: LoreStage
    let language: GameLanguage
    /// The day's quests; nil where the Library was opened over another screen.
    var today: DailyQuestsViewModel?
    let onTravel: (LorePlace) -> Void

    /// How far the finger has carried the sheet; it falls back when let go.
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.18))) private var pull: CGFloat = 0

    private var page: CGRect { stage.page }

    private var home: CGRect {
        let book = QuestThing.book
        return stage.rect(book.minX, book.minY, book.width, book.height)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if book.isOpen {
                sheets
                    .frame(width: page.width, height: page.height)
                    .offset(x: page.minX, y: page.minY)
                    .simultaneousGesture(turning)
                    .transition(.opacity)
            }
            cover
        }
        .onChange(of: pull != 0) { _, isPulled in
            if isPulled {
                book.isHeld = true
            } else {
                // A moment later: the row under the finger must not take the lift for a tap.
                Task {
                    try? await Task.sleep(for: .milliseconds(80))
                    book.isHeld = false
                }
            }
        }
    }

    /// The one on top and the one flying off keep what they are: the scroll stays where it was.
    private var visible: [QuestBookModel.Sheet] { [book.sheet] + [book.leaving].compactMap { $0 } }

    private var sheets: some View {
        ZStack {
            // The sheet below: its edge shows.
            Image("lore-page-3")
                .resizable()
                .brightness(-0.14)
                .rotationEffect(.degrees(0.8))
                .offset(x: 7, y: 2)
                .accessibilityHidden(true)
            ForEach(visible, id: \.self) { sheet in
                let isLeaving = sheet == book.leaving
                let by = isLeaving ? book.leavingBy : pull
                QuestSheet(book: book, sheet: sheet, language: language, size: page.size, today: today, onTravel: { place in
                    guard !book.isHeld else { return }
                    onTravel(place)
                })
                .scrollDisabled(pull != 0)
                .rotationEffect(.degrees(by / 60))
                .offset(x: by)
                .zIndex(isLeaving ? 1 : 0)
                .allowsHitTesting(!isLeaving)
                .accessibilityHidden(isLeaving)
            }
        }
    }

    private var cover: some View {
        let width = min(page.width + 12, (page.height + 12) * 0.76)
        let full = CGRect(x: page.midX - width / 2, y: page.midY - width / 0.76 / 2, width: width, height: width / 0.76)
        let f = book.flight
        return Image("quest-book-cover")
            .resizable()
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 12, y: 10)
            .frame(width: full.width, height: full.height)
            .rotation3DEffect(.degrees(book.coverAngle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
            .scaleEffect(x: home.width / full.width * (1 - f) + f, y: home.height / full.height * (1 - f) + f, anchor: .topLeading)
            .offset(x: home.minX + (full.minX - home.minX) * f, y: home.minY + (full.minY - home.minY) * f)
            .opacity(book.coverOpacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var turning: some Gesture {
        DragGesture(minimumDistance: 16)
            .updating($pull) { drag, pull, _ in
                let move = drag.translation
                guard !book.isStill, !book.isMoving, pull != 0 || abs(move.width) > abs(move.height) * 1.4 else { return }
                pull = book.neighbour(forward: move.width < 0) == nil ? move.width * 0.15 : move.width
            }
            .onEnded { drag in
                let move = drag.translation
                guard abs(move.width) > 60, abs(move.width) > abs(move.height) * 1.2,
                      let next = book.neighbour(forward: move.width < 0) else { return }
                book.turn(to: next, from: move.width, width: page.width)
            }
    }
}

// MARK: - A sheet

/// Paper, the blood that has soaked further with every quest, the words, and what is pinned
/// at the foot: the way there, or the wax and the ribbon.
private struct QuestSheet: View {
    let book: QuestBookModel
    let sheet: QuestBookModel.Sheet
    let language: GameLanguage
    let size: CGSize
    let today: DailyQuestsViewModel?
    let onTravel: (LorePlace) -> Void

    private var isFresh: Bool { book.fresh == sheet && !book.isStill }

    /// Every other sheet lies on its other side, so that no two in a row are alike.
    private var isTurned: Bool { (book.sheets.firstIndex(of: sheet) ?? 0) % 2 == 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            ScrollViewReader { reader in
                ScrollView(showsIndicators: false) {
                    words
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, LoreStage.pageFoot)
                }
                .mask {
                    VStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28)
                    }
                    .padding(.horizontal, -LayoutConstants.spaceSM)
                }
                .onAppear {
                    if case .quest(let id) = sheet, book.writing == id { reader.scrollTo(QuestPageView.endMark, anchor: .bottom) }
                    if sheet == .contents { reader.scrollTo(book.now, anchor: .center) }
                }
            }
            foot
        }
        .padding(EdgeInsets(top: 34, leading: 34, bottom: 32, trailing: 32))
        .frame(width: size.width, height: size.height)
        .background { paper }
    }

    private var paper: some View {
        let soaked = 0.08 + 0.011 * CGFloat(book.story?.done.count ?? 0)
        let side = Image("lore-page-3").resizable().scaleEffect(x: isTurned ? -1 : 1)
        return side
            .overlay(alignment: .bottom) {
                Image("quest-blood")
                    .resizable()
                    .frame(height: size.height * soaked)
                    .blendMode(.multiply)
            }
            .mask { side }
            .compositingGroup()
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 10, y: 8)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var words: some View {
        switch sheet {
        case .contents: QuestContents(book: book, language: language)
        case .today:
            if let today { QuestTodayPage(book: book, vm: today, language: language) }
        case .quest(let id):
            if let page = QuestPage.of(id) { QuestPageView(book: book, page: page, language: language, isFresh: isFresh) }
        case .door: QuestDoorPage(book: book, language: language, isFresh: isFresh)
        case .finds: QuestFinds(book: book, language: language)
        case .seal: QuestSealPage(book: book, language: language)
        }
    }

    // MARK: The foot

    @ViewBuilder
    private var foot: some View {
        switch sheet {
        case .quest(let id):
            if book.isDone(id) {
                stamped(isWritten: book.writing != id, hasNext: true)
            } else if let quest = book.story?.current, let page = QuestPage.of(id) {
                if quest.open {
                    VStack(spacing: LayoutConstants.spaceXS) {
                        ForEach(page.ways) { way($0, wax: page.ways.count > 1 ? 40 : 54) }
                    }
                } else {
                    seal(QuestPage.levels.place, title: language("Level \(quest.level) Needed", "Нужен уровень \(quest.level)"),
                         caption: language("You are \(book.level). The arena is quickest", "Сейчас \(book.level). Быстрее на арене"))
                }
            }
        case .door:
            if book.isDoorOpen {
                stamped(isWritten: true, hasNext: false)
            } else {
                way(book.door == .jawWhole ? QuestPage.descent : QuestPage.tavern)
            }
        case .contents, .today, .finds, .seal: EmptyView()
        }
    }

    private func way(_ way: QuestPage.Way, wax: CGFloat = 54) -> some View {
        let shut = way.place.closedUntil(heroLevel: book.level)
        let caption = if let shut {
            language("The door opens at level \(shut)", "Дверь откроется на уровне \(shut)")
        } else if case .building = way.place {
            language("Go there", "Идти туда")
        } else {
            language("Show it on the map", "Показать на карте")
        }
        return seal(way.place, title: way.name(language), caption: caption, isShut: shut != nil, wax: wax)
    }

    private func seal(_ place: LorePlace, title: String, caption: String, isShut: Bool = false, wax: CGFloat = 54) -> some View {
        Button {
            SFXManager.shared.play(.waxStamp)
            HapticManager.medium()
            onTravel(place)
        } label: {
            LoreSealRow(title: title, caption: caption, language: language, isShut: isShut, wax: wax)
        }
        .buttonStyle(.plain)
        .disabled(isShut)
        .accessibilityElement(children: .combine)
    }

    /// The wax of a finished quest and the ribbon to the next one.
    private func stamped(isWritten: Bool, hasNext: Bool) -> some View {
        HStack {
            if isWritten {
                Image("lore-seal")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 78, height: 78)
                    .rotationEffect(.degrees(-11))
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.45), radius: 3, y: 3)
                    .accessibilityLabel(language("Done", "Сделано"))
                    .transition(book.isStill ? .opacity : .scale(scale: 3).combined(with: .opacity))
            }
            Spacer(minLength: 0)
            if isWritten, hasNext {
                Button {
                    guard !book.isHeld else { return }
                    HapticManager.light()
                    book.turnOver()
                } label: {
                    Text(language("Turn the Page", "Перевернуть"))
                        .font(language.rowFont)
                        .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 1, y: 1)
                        .padding(.leading, 22)
                        .padding(.trailing, 40)
                        .frame(minHeight: 50)
                        .background {
                            Image("lore-ribbon-0").resizable()
                                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 3, y: 3)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 78)
    }
}

// MARK: - The words of a quest

private struct QuestPageView: View {
    static let endMark = "end"

    let book: QuestBookModel
    let page: QuestPage
    let language: GameLanguage
    let isFresh: Bool

    private var isDone: Bool { book.isDone(page.id) }

    var body: some View {
        let act = QuestAct.of(page.act)
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            if page.number == 1 {
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(act.number(language) + ". " + act.name(language))
                        .font(language.sectionFont)
                        .foregroundStyle(DarkFantasyTheme.loreRubric)
                        .frame(maxWidth: .infinity)
                    DarkFantasyTheme.loreRubric.opacity(0.5).frame(height: 2)
                }
            } else {
                Text(act.number(language) + language(" · sheet \(page.number)", " · лист \(page.number)"))
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
            }
            QuestHeading(text: page.title(language), language: language).wetInk(0, isFresh)
            QuestFigure(name: page.figure, isSmall: isDone).wetInk(1, isFresh)
            QuestText(text: page.story(language), language: language).wetInk(2, isFresh)
            if isDone {
                QuestOutcome(text: page.end(language), language: language, isWriting: book.writing == page.id) { book.seal(page.id) }
                    .id(Self.endMark)
            } else {
                QuestTask(text: page.task(language), language: language).wetInk(3, isFresh)
                if let quest = book.story?.current, quest.id == page.id, quest.need > 1 {
                    QuestBar(have: quest.have, need: quest.need, language: language).wetInk(4, isFresh)
                }
                if book.hasDoor, !book.isDoorOpen {
                    QuestLabel(text: language("More to do", "Ещё дела"))
                    QuestDoorRow(book: book, language: language)
                }
            }
        }
    }
}

/// Gretta's errand, the door with a face.
private struct QuestDoorPage: View {
    let book: QuestBookModel
    let language: GameLanguage
    let isFresh: Bool

    static func task(_ stage: FaceDoorQuest.Stage?) -> QuestPage.Words {
        switch stage {
        case .taken, .knotSlain: .init("Go down into the tavern's cellar", "Спуститься в погреб таверны")
        case .jawWhole: .init("Put the jaw into the door", "Вставить челюсть в дверь")
        case .offered, .locked, .open, nil: .init("Speak to Gretta in the tavern", "Поговорить с Греттой в таверне")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            Text(language("An errand · Gretta", "Поручение · Гретта"))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
            QuestHeading(text: language("The Door with a Face", "Дверь с лицом"), language: language).wetInk(0, isFresh)
            QuestFigure(name: "npc-dungeon", isSmall: book.isDoorOpen).wetInk(1, isFresh)
            QuestText(text: language(
                "Under the city there is a door with a face pressed into it. The jaw is missing. The key to it is worn by the rats of the forty-second well. All of them at once.",
                "Под городом есть дверь, на ней вдавлено лицо. Челюсти нет. Ключ к ней носят крысы из сорок второго колодца. Все сразу."
            ), language: language).wetInk(2, isFresh)
            if book.isDoorOpen {
                QuestOutcome(text: language(
                    "The jaw went into its place and the door sank. The Descent is open. The face still lacks five pieces.",
                    "Челюсть встала на место, и дверь ушла вниз. Спуск открыт. Лицу не хватает ещё пяти кусков."
                ), language: language)
            } else {
                QuestTask(text: Self.task(book.door)(language), language: language).wetInk(3, isFresh)
            }
        }
    }
}

// MARK: - The contents

private struct QuestContents: View {
    let book: QuestBookModel
    let language: GameLanguage

    var body: some View {
        let story = book.story
        let total = QuestPage.all.count
        let done = story?.done.count ?? 0
        VStack(alignment: .leading, spacing: 0) {
            QuestHeading(text: language("The Path", "Путь"), language: language)
            Text(language("I write this for myself. There is nobody else here to believe.", "Пишу для себя. Больше тут верить некому."))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, LayoutConstants.spaceXS)
            QuestBar(have: done, need: total, language: language).padding(.top, LayoutConstants.spaceSM)

            ForEach(QuestAct.all.prefix(2), id: \.act) { act in chapter(act) }

            if book.hasDoor {
                QuestLabel(text: language("Errands", "Поручения")).padding(.top, LayoutConstants.spaceMD)
                QuestDoorRow(book: book, language: language)
            }
            if book.sheets.contains(.finds) {
                QuestLabel(text: language("Pasted in", "Вклеено")).padding(.top, LayoutConstants.spaceMD)
                QuestRow(book: book, sheet: .finds, title: language("Finds", "Находки"),
                         note: language("The mask, the pages, the hand", "Маска, страницы, рука"), language: language)
            }
            QuestLabel(text: language("Six chapters", "Шесть глав")).padding(.vertical, LayoutConstants.spaceSM).padding(.top, LayoutConstants.spaceSM)
            gallery
        }
    }

    @ViewBuilder
    private func chapter(_ act: QuestAct) -> some View {
        let pages = QuestPage.all.filter { $0.act == act.act }
        let shown = pages.filter { book.sheets.contains(.quest($0.id)) }
        if !shown.isEmpty {
            QuestLabel(text: act.number(language) + ". " + act.name(language)).padding(.top, LayoutConstants.spaceMD)
            ForEach(shown, id: \.id) { page in
                let isNow = book.now == .quest(page.id)
                QuestRow(book: book, sheet: .quest(page.id), number: page.number, title: page.title(language),
                         note: isNow ? page.task(language) : nil, isNow: isNow, language: language)
            }
            let blank = pages.count - shown.count
            if blank > 0 {
                Text(language("Blank sheets: \(blank)", "Пустых листов: \(blank)"))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    .frame(minHeight: LayoutConstants.touchMin)
                    .padding(.leading, 40)
            }
        }
    }

    /// The six title cards. A shut act's lies under wax, but it may be looked at.
    private var gallery: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM), count: 3), spacing: LayoutConstants.spaceSM) {
            ForEach(QuestAct.all, id: \.act) { act in
                let level = book.story?.acts.first { $0.act == act.act }?.level ?? 1
                let isShut = !(act.act == 0 || book.sheets.contains { if case .quest(let id) = $0 { QuestPage.of(id)?.act == act.act } else { false } })
                let caption = isShut ? act.number(language) + "\n" + language("level \(level)", "уровень \(level)") : act.number(language)
                Button {
                    guard !book.isHeld else { return }
                    book.show(card: act.act)
                } label: {
                    Color.clear
                        .aspectRatio(9 / 14, contentMode: .fit)
                        .overlay {
                            Image(act.painting).resizable().scaledToFill()
                                .saturation(isShut ? 0.25 : 1)
                                .brightness(isShut ? -0.22 : 0)
                        }
                        .overlay {
                            if isShut {
                                Image("lore-seal").resizable().scaledToFit().frame(width: 44, height: 44)
                                    .rotationEffect(.degrees(-9)).offset(y: -14)
                            }
                        }
                        .overlay(alignment: .bottom) {
                            Text(caption)
                                .font(DarkFantasyTheme.loreLabel)
                                .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity)
                                .padding(.top, LayoutConstants.spaceMD)
                                .padding(.bottom, LayoutConstants.spaceXS)
                                .background(LinearGradient(colors: [.clear, DarkFantasyTheme.loreNight.opacity(0.85)], startPoint: .top, endPoint: .center))
                        }
                        .clipped()
                        .overlay(Rectangle().stroke(DarkFantasyTheme.loreInkSoft, lineWidth: 2))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(act.number(language) + ", " + act.name(language)
                                    + (isShut ? language(", opens at level \(level)", ", откроется на уровне \(level)") : ""))
            }
        }
    }
}

private struct QuestRow: View {
    let book: QuestBookModel
    let sheet: QuestBookModel.Sheet
    var number: Int?
    let title: String
    var note: String?
    var isNow = false
    let language: GameLanguage

    var body: some View {
        let isNew = book.isNew(sheet)
        Button {
            guard !book.isHeld else { return }
            book.turn(to: sheet)
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Group {
                    if isNew || isNow {
                        Image("lore-new-ink").resizable().scaledToFit()
                    } else if let number {
                        Text("\(number)")
                            .font(DarkFantasyTheme.loreLabel)
                            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    } else {
                        Image("lore-seal").resizable().scaledToFit()
                    }
                }
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(language.rowFont)
                        .foregroundStyle(isNow || isNew ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.parchmentInk)
                    if let note {
                        Text(note)
                            .font(language.italicFont)
                            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    }
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin, alignment: .leading)
            .padding(.vertical, LayoutConstants.spaceXS)
            .background {
                if isNow {
                    LinearGradient(colors: [DarkFantasyTheme.loreCandle.opacity(0.45), DarkFantasyTheme.loreCandle.opacity(0)],
                                   startPoint: .leading, endPoint: .trailing)
                        .padding(.horizontal, -LayoutConstants.spaceSM)
                }
            }
            .overlay(alignment: .top) { LoreRule() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(sheet)
    }
}

private struct QuestDoorRow: View {
    let book: QuestBookModel
    let language: GameLanguage

    var body: some View {
        QuestRow(book: book, sheet: .door, title: language("The Door with a Face", "Дверь с лицом"),
                 note: book.isDoorOpen ? language("Done", "Сделано") : QuestDoorPage.task(book.door)(language), language: language)
    }
}

// MARK: - What is pasted in

/// The mask, the pages of that night and the hand on the cover: one long look at how much
/// of the story is still missing.
private struct QuestFinds: View {
    let book: QuestBookModel
    let language: GameLanguage

    private static let roman = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

    var body: some View {
        let halves = switch book.door {
        case .jawWhole, .open: 2
        case .knotSlain: 1
        case .locked, .offered, .taken, nil: 0
        }
        let hasPage = book.isDone("bonebreaker")
        let hasCorner = book.isDone("the_yard")
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            QuestHeading(text: language("Finds", "Находки"), language: language)

            QuestLabel(text: language("The servant's mask · \(halves) of 7", "Маска служки · \(halves) из 7"))
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(0..<7, id: \.self) { index in
                    if index < halves {
                        Image(index == 0 ? "jaw-left" : "jaw-right").resizable().scaledToFit().frame(maxWidth: .infinity)
                    } else {
                        slot(Ellipse())
                    }
                }
            }
            .frame(height: 50)
            .accessibilityHidden(true)
            note(halves == 2
                 ? language("The rest lie in the dungeons. The face can wait.", "Остальные лежат в подземельях. Лицо подождёт.")
                 : language("Gretta says it was broken into seven.", "Гретта говорит, её раскололи на семь."))

            QuestLabel(text: language("The pages of that night · \(hasPage ? 1 : 0) of 11", "Страницы той ночи · \(hasPage ? 1 : 0) из 11"))
                .padding(.top, LayoutConstants.spaceSM)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceXS), count: 6), spacing: LayoutConstants.spaceXS) {
                ForEach(Array(Self.roman.enumerated()), id: \.offset) { index, numeral in
                    ZStack {
                        if index == 0, hasPage || hasCorner {
                            Image("lore-page-2").resizable()
                                .mask { if hasPage { Rectangle() } else { TornCorner() } }
                                .shadow(color: DarkFantasyTheme.loreInkSoft.opacity(0.5), radius: 2, y: 2)
                        } else {
                            slot(Rectangle())
                        }
                        if index > 0 || hasPage || !hasCorner {
                            Text(numeral)
                                .font(DarkFantasyTheme.loreLabel)
                                .foregroundStyle(index == 0 && hasPage ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.loreInkSoft.opacity(0.7))
                        }
                    }
                    .aspectRatio(3 / 4, contentMode: .fit)
                }
            }
            .accessibilityHidden(true)
            note(hasPage ? language("Bragg carried the first.", "Первую носил Брагг.")
                 : hasCorner ? language("Only a corner so far. Bragg has the rest.", "Пока только угол. Остальное у Брагга.")
                 : language("Not one.", "Ни одной."))

            QuestLabel(text: language("The hand · 0 of 5", "Рука · 0 из 5")).padding(.top, LayoutConstants.spaceSM)
            Image("quest-book-cover")
                .resizable()
                .scaledToFill()
                .frame(width: 330, height: 434)
                .frame(width: 220, height: 220)
                .mask(RadialGradient(colors: [.black, .black, .clear], center: .center, startRadius: 0, endRadius: 108))
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            note(language("Five empty sockets. The cover was like this when the book came to me.",
                          "Пять пустых гнёзд. Обложка была такой, когда книга попала ко мне."))
        }
    }

    private func slot(_ shape: some Shape) -> some View {
        shape.stroke(DarkFantasyTheme.loreInkSoft.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(language.italicFont)
            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// What fell off the thing in the Yard.
    private struct TornCorner: Shape {
        func path(in rect: CGRect) -> Path {
            let edge: [(x: CGFloat, y: CGFloat)] = [(0, 0), (0.62, 0), (0.46, 0.18), (0.52, 0.3), (0.3, 0.38), (0.2, 0.54), (0, 0.58)]
            return Path { path in
                path.addLines(edge.map { CGPoint(x: rect.minX + rect.width * $0.x, y: rect.minY + rect.height * $0.y) })
                path.closeSubpath()
            }
        }
    }
}

/// The act that is not open yet.
private struct QuestSealPage: View {
    let book: QuestBookModel
    let language: GameLanguage

    var body: some View {
        let act = QuestAct.of(2)
        let level = book.story?.acts.first { $0.act == 2 }?.level ?? 10
        VStack(spacing: LayoutConstants.spaceMS) {
            Text(act.number(language) + ". " + act.name(language))
                .font(language.titleFont)
                .foregroundStyle(DarkFantasyTheme.loreRubric)
                .accessibilityAddTraits(.isHeader)
            Button {
                guard !book.isHeld else { return }
                book.show(card: 2)
            } label: {
                Color.clear
                    .frame(height: 230)
                    .overlay { Image(act.painting).resizable().scaledToFill() }
                    .clipped()
                    .overlay(Rectangle().stroke(DarkFantasyTheme.loreInkSoft, lineWidth: 3))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language("The title card of act II", "Заставка второго акта"))
            Text(act.question(language))
                .font(language.sectionFont)
                .foregroundStyle(DarkFantasyTheme.loreRubric)
            Image("lore-seal").resizable().scaledToFit().frame(width: 84, height: 84).rotationEffect(.degrees(-9)).accessibilityHidden(true)
            Text(book.level < level
                 ? language("The seal breaks at level \(level). You are \(book.level).", "Печать треснет на уровне \(level). Сейчас \(book.level).")
                 : language("The seal holds. The sheet under it is still blank.", "Печать держится. Лист под ней ещё пустой."))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - The parts of a page

struct QuestHeading: View {
    let text: String
    let language: GameLanguage

    var body: some View {
        Text(text)
            .font(language.titleFont)
            .foregroundStyle(DarkFantasyTheme.parchmentInk)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

struct QuestLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreRubric)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct QuestText: View {
    let text: String
    let language: GameLanguage

    var body: some View {
        Text(text)
            .font(language.textFont)
            .foregroundStyle(DarkFantasyTheme.parchmentInk)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct QuestFigure: View {
    let name: String
    let isSmall: Bool

    var body: some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(maxWidth: .infinity)
            .frame(height: isSmall ? 130 : 170)
            .shadow(color: DarkFantasyTheme.loreInkSoft.opacity(0.45), radius: 6, y: 5)
            .accessibilityHidden(true)
    }
}

private struct QuestTask: View {
    let text: String
    let language: GameLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(language("What to do", "Что сделать"))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            Text(text)
                .font(language.textFont)
                .foregroundStyle(DarkFantasyTheme.loreRubric)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct QuestBar: View {
    let have: Int
    let need: Int
    let language: GameLanguage

    var body: some View {
        let words = language("\(have) of \(need)", "\(have) из \(need)")
        HStack(spacing: LayoutConstants.spaceSM) {
            ForgedProgressBar(fraction: need > 0 ? Double(have) / Double(need) : 0, height: 16)
            Text(words)
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
    }
}

/// How it came out, in red. Written letter by letter the first time; a tap ends the writing.
private struct QuestOutcome: View {
    let text: String
    let language: GameLanguage
    var isWriting = false
    var onWritten: () -> Void = {}

    @State private var written = 0

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            DarkFantasyTheme.loreRubric.opacity(0.6).frame(width: 64, height: 2)
            Text(ink)
                .font(language.italicFont)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .contentShape(Rectangle())
        .onTapGesture { if isWriting { written = text.count } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .task(id: isWriting) {
            guard isWriting else { return }
            // The sheet comes to rest first.
            try? await Task.sleep(for: .milliseconds(500))
            while written < text.count {
                guard !Task.isCancelled else { return }
                written += 1
                if written % 60 == 0 { SFXManager.shared.play(.quillScratch, level: 0.7) }
                try? await Task.sleep(for: .milliseconds(24))
            }
            guard !Task.isCancelled else { return }
            onWritten()
        }
    }

    /// All of it is laid out at once, so that no word jumps to the next line under the pen.
    private var ink: AttributedString {
        var ink = AttributedString(text)
        ink.foregroundColor = DarkFantasyTheme.loreRubric
        if isWriting, written < text.count {
            let from = ink.characters.index(ink.startIndex, offsetBy: written)
            ink[from..<ink.endIndex].foregroundColor = Color.clear
        }
        return ink
    }
}

// MARK: - Wet ink

private struct WetInk: ViewModifier {
    let line: Int
    let isWet: Bool
    @State private var isDry = false

    func body(content: Content) -> some View {
        content
            .mask {
                GeometryReader { proxy in
                    // Past the edges: the shadow of a picture is not cut.
                    Rectangle()
                        .frame(width: !isWet || isDry ? proxy.size.width + 40 : 0, height: proxy.size.height + 40)
                        .offset(x: -20, y: -20)
                }
            }
            .onAppear {
                guard isWet else { return }
                withAnimation(.easeOut(duration: 0.75).delay(0.2 + 0.28 * Double(line))) { isDry = true }
            }
    }
}

private extension View {
    /// A line written before the eyes, from left to right, after the lines above it.
    func wetInk(_ line: Int, _ isWet: Bool) -> some View { modifier(WetInk(line: line, isWet: isWet)) }
}

// MARK: - The things on the table

/// The quest book and what lies about it.
struct QuestTable: View {
    let stage: LoreStage
    let book: QuestBookModel
    let language: GameLanguage
    let onBook: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(QuestThing.all) { thing($0) }
            lyingBook
            if let told = book.told { line(told) }
        }
        .task(id: book.told?.id) {
            guard book.told != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: MotionConstants.fast)) { book.told = nil }
        }
    }

    private func thing(_ thing: QuestThing) -> some View {
        let rect = stage.rect(thing.frame.minX, thing.frame.minY, thing.frame.width, thing.frame.height)
        return Button {
            HapticManager.light()
            SFXManager.shared.play(thing.isGlass ? .potionUse : .vegBone, level: 0.5)
            withAnimation(.easeOut(duration: MotionConstants.fast)) { book.told = thing }
        } label: {
            Image(thing.asset)
                .resizable()
                .scaledToFit()
                .frame(width: rect.width, height: rect.height)
                .rotationEffect(.degrees(thing.lean))
                .background {
                    if thing.isAlive { hum(max(rect.width, rect.height) * 1.7) }
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 4, y: 4)
                .contentShape(Rectangle().inset(by: -5))
        }
        .buttonStyle(.plain)
        .offset(x: rect.minX, y: rect.minY)
        .accessibilityLabel(thing.name(language))
        .accessibilityHint(thing.line(language))
    }

    /// His blood glows: slowly up, slowly down.
    @ViewBuilder
    private func hum(_ side: CGFloat) -> some View {
        let glow = RadialGradient(colors: [DarkFantasyTheme.info.opacity(0.7), DarkFantasyTheme.info.opacity(0.2), .clear],
                                  center: .center, startRadius: 0, endRadius: side / 2)
            .frame(width: side, height: side)
        if reduceMotion {
            glow.opacity(0.6)
        } else {
            glow.phaseAnimator([0.25, 1.0]) { glow, strength in
                glow.opacity(strength)
            } animation: { _ in .easeInOut(duration: 2) }
        }
    }

    private var lyingBook: some View {
        let news = book.news
        let place = QuestThing.book
        let rect = stage.rect(place.minX, place.minY, place.width, place.height)
        return Button(action: onBook) {
            Image("quest-book-lying")
                .resizable()
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 9)
                .frame(width: rect.width, height: rect.height)
                .overlay(alignment: .topTrailing) {
                    if news > 0 {
                        Image("lore-bookmark")
                            .resizable()
                            .frame(width: 34, height: 54)
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
                            .overlay(alignment: .topTrailing) { CountStud(news).offset(x: 11, y: -4) }
                            .offset(x: -14, y: -22)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(book.isTaken ? 0 : 1)
        .offset(x: rect.minX, y: rect.minY)
        .accessibilityLabel(language("The quest book", "Книга заданий")
                            + (news > 0 ? language(", new sheets: \(news)", ", новых листов: \(news)") : ""))
    }

    private func line(_ thing: QuestThing) -> some View {
        Text(thing.line(language))
            .font(language.italicFont)
            .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, LayoutConstants.spaceLG)
            .padding(.vertical, LayoutConstants.spaceMS)
            .frame(maxWidth: min(stage.size.width, 430) - 2 * LayoutConstants.spaceMD)
            .background(DarkFantasyTheme.loreNight.opacity(0.88), in: RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
            .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM).stroke(DarkFantasyTheme.loreGold.opacity(0.5), lineWidth: 1))
            .frame(width: stage.size.width, height: 100, alignment: .bottom)
            .offset(y: 546 * stage.scale - 100)
            .allowsHitTesting(false)
            .transition(.opacity)
            .id(thing.id)
    }
}

// MARK: - What leaves no trace on the server

extension View {
    /// The hero has been told or shown this: a quest may be waiting for it.
    func storyHears(_ what: StoryStore.Heard) -> some View { modifier(StoryHears(what: what)) }
}

private struct StoryHears: ViewModifier {
    let what: StoryStore.Heard
    @Environment(AppState.self) private var appState

    func body(content: Content) -> some View {
        content.task { await StoryStore.shared.hear(what, for: appState.currentCharacter) }
    }
}
