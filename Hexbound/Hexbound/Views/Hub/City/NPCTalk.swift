import SwiftUI

// MARK: - A talk

/// Somebody waist-up over his words, and what he can be asked: the one talk for a resident in
/// the city and for a keeper over his own house (Art, 2026-12-27, canvas "Hexbound: как
/// говорят NPC"). The words are typed as he says them; the questions wait, dim, until he has
/// finished, and keep their room, so the bubble never moves. A tale goes on by a tap on the
/// bubble; told to the end, its question turns into the way to its page in the Book.
///
/// Fills what it is given and stands at the foot of it. What is not a word, a question or
/// him lets a touch through: the host ends the talk with it.
struct NPCTalkPanel: View {
    let portrait: String
    /// English, as everything the talk of the city is keyed by.
    let name: String
    /// His own first words, never the narrator's about him; a thing's is the narrator's.
    let greeting: String
    let topics: () -> [CityTalk.Topic]
    let bottomInset: CGFloat
    /// Opens the Book at an entry.
    let onBook: (String) -> Void
    /// The hero's level: a question kept for later shows as a secret until then.
    var heroLevel: Int = .max
    /// A thing, not a person: the narrator says everything, and its picture is a close-up.
    var isThing = false
    /// His first words are about a quest: the bubble wears its seal.
    var isQuest = false
    /// Does what a question offers (`CityTalk.Topic.deed`).
    var onDeed: (String) -> Void = { _ in }

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var typing = NPCTyping()
    /// What was said last; nil before the first question.
    @State private var answer: String?
    /// Counts what was said, so that the same answer is typed anew.
    @State private var turn = 0
    @State private var asked: Set<String> = []
    /// Questions whose page is in the Book now.
    @State private var written: Set<String> = []
    @State private var topic: CityTalk.Topic?
    /// How many lines of the topic's tale have been told.
    @State private var told = 0
    /// Questions whose deed is offered now.
    @State private var ready: Set<String> = []
    /// The line said now is the narrator's (a secret not yet open).
    @State private var isAside = false

    private var said: String { answer ?? greeting }
    private var line: NPCLine { NPCLine(language.city(said), spoken: [said], language: language, turn: turn) }
    private var tale: [String] { topic?.tale ?? [] }
    private var hasMore: Bool { told < tale.count }
    private var isTyping: Bool { typing.isBusy(with: line) }
    /// What is said now is about a quest.
    private var isOnQuest: Bool { answer == nil ? isQuest : topic?.isQuest == true && !isAside }
    /// His own words, not the narrator's.
    private var isHisWord: Bool { !isThing && !isAside }

    var body: some View {
        GeometryReader { geo in
            let questions = topics()
            VStack(alignment: .leading, spacing: 0) {
                TalkPortrait(asset: portrait, beat: "\(turn)", height: portraitHeight(in: geo.size.height, questions: questions),
                             fade: isThing ? 0 : TalkPortrait.waistFade, isAlive: !isThing, isClose: isThing,
                             isSpeaking: isTyping && isHisWord)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: goOn)
                    .padding(.bottom, LayoutConstants.spaceXS)
                bubble
                choices(questions)
                    .padding(.top, LayoutConstants.spaceSM)
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.top, 70)
            .padding(.bottom, bottomInset)
            .background { TalkShade().ignoresSafeArea(edges: .bottom) }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .onAppear {
            // Back from the Book the talk appears again: only the first time is a greeting.
            if answer == nil, isTyping { speak(greeting, after: name) }
            #if DEBUG
            CityPreviewView.press = { press($0) }
            #endif
        }
        .onDisappear { NPCVoice.shared.stop() }
    }

    /// What the bubble and the questions leave him, between a face and the whole figure.
    private func portraitHeight(in height: CGFloat, questions: [CityTalk.Topic]) -> CGFloat {
        let plates: [CGFloat] = questions.map { TalkChoice.height(of: language.city($0.question)) + TalkChoice.gap }
        let below: CGFloat = 220 + plates.reduce(0, +)
        return min(236, max(96, height - bottomInset - below - 48))
    }

    // MARK: His words

    private var bubble: some View {
        Button(action: goOn) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                NPCSpokenLine(line: line, typing: typing, isNarrated: !isHisWord)
                    // Two lines and three stand equally tall.
                    .frame(minHeight: 84, alignment: .topLeading)
                HStack(spacing: LayoutConstants.spaceSM) {
                    if !tale.isEmpty { NPCStepRivets(lit: told, count: tale.count) }
                    Spacer(minLength: 0)
                    if hasMore, !isTyping {
                        Text(language("Go on", "Дальше"))
                            .font(DarkFantasyTheme.worldLevel)
                            .foregroundStyle(DarkFantasyTheme.worldLine)
                        Image("guide-arrow")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 28)
                    }
                }
                .frame(height: 28)
            }
            .npcBubble(name: language.city(name), tail: isHisWord ? .top(62) : .none)
            // On the corner of the frame: the words begin clear of it.
            .overlay(alignment: .topLeading) {
                if isOnQuest {
                    QuestSeal(side: 44).offset(x: -10, y: -20)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(language.city(name)): \(line.plain)")
        .accessibilityHint(hasMore ? language("The next line", "Следующая реплика") : "")
    }

    // MARK: What can be asked

    private func choices(_ questions: [CityTalk.Topic]) -> some View {
        let isWaiting = isTyping || hasMore
        return VStack(spacing: TalkChoice.gap) {
            ForEach(questions) { question in
                if let level = question.level, heroLevel < level {
                    TalkChoice(title: language("A secret · opens at level \(level)", "Тайна · откроется на \(level) уровне"),
                               kind: .asked, hint: language("Not yet", "Пока рано")) {
                        aside(language("Too early. People come back to this later.", "Рано. Сюда возвращаются позже."))
                    }
                } else if written.contains(question.id), let page = question.book {
                    TalkChoice(title: language("In the Book", "В Книге"), kind: .book,
                               hint: language("Opens what was told in the Book", "Открывает рассказ в Книге")) {
                        NPCVoice.shared.stop()
                        onBook(page)
                    }
                } else if let deed = question.deed, question.isDeed || ready.contains(question.id) {
                    TalkChoice(title: language.city(question.isDeed ? question.question : question.deedTitle ?? question.question),
                               kind: question.isQuest ? .quest(isDeed: true) : .deed, hint: language("Do it", "Сделать")) {
                        if question.isDeed, !question.answers.isEmpty {
                            ask(question)
                        } else {
                            NPCVoice.shared.stop()
                        }
                        onDeed(deed)
                    }
                } else {
                    let wasAsked = asked.contains(question.id)
                    TalkChoice(title: language.city(question.question), kind: wasAsked ? .asked : question.isQuest ? .quest(isDeed: false) : .question,
                               hasTale: !question.tale.isEmpty,
                               hint: wasAsked ? language("Asked already", "Уже спрашивали") : language("Ask", "Спросить")) {
                        ask(question)
                    }
                }
            }
        }
        .opacity(isWaiting ? 0.22 : 1)
        .animation(.easeOut(duration: MotionConstants.fast), value: isWaiting)
        .allowsHitTesting(!isWaiting)
        .accessibilityHidden(isWaiting)
    }

    #if DEBUG
    /// The pictures' walk presses in a finger's stead: a question by its place, nil = the bubble.
    private func press(_ question: Int?) {
        guard let question else { return goOn() }
        let all = topics()
        if all.indices.contains(question) { ask(all[question]) }
    }
    #endif

    // MARK: Talking

    private func ask(_ question: CityTalk.Topic) {
        guard let words = question.answers.randomElement() else { return }
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        isAside = false
        if let rumour = question.gives { CityTalk.hear(rumour) }
        asked.insert(question.id)
        topic = question
        told = 0
        // A short answer with a page in the Book is written down at once; a tale, when it is told.
        if question.tale.isEmpty { write(question) }
        say(words)
    }

    /// A tap on him: the rest of the line at once, then the next one of the tale.
    private func goOn() {
        guard !isTyping else { return typing.finish(line) }
        guard hasMore, let topic else { return }
        isAside = false
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        let words = tale[told]
        told += 1
        if !hasMore { write(topic) }
        say(words)
    }

    private func write(_ topic: CityTalk.Topic) {
        if topic.deed != nil, !topic.isDeed { ready.insert(topic.id) }
        guard let page = topic.book else { return }
        LoreKnown.learn(page)
        written.insert(topic.id)
    }

    /// The narrator's word between the questions (a secret not open yet).
    private func aside(_ words: String) {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        topic = nil
        told = 0
        isAside = true
        answer = words
        turn += 1
    }

    private func say(_ words: String) {
        answer = words
        turn += 1
        speak(words)
    }

    /// Out loud; with VoiceOver on, by VoiceOver alone: two voices at once are no voice.
    private func speak(_ words: String, after name: String? = nil) {
        if UIAccessibility.isVoiceOverRunning {
            let all = [name, words].compactMap { $0 }.map(language.city)
            AccessibilityNotification.Announcement(all.joined(separator: ". ")).post()
        } else {
            NPCVoice.shared.speak(words, in: language)
        }
    }
}

// MARK: - A question

/// One thing to ask, on the kit's plate. The painted Book at its end: a tale, and a page for it.
private struct TalkChoice: View {
    /// `quest`: a question about a quest, or its step to take, on crimson with the seal.
    enum Kind: Equatable { case question, asked, book, deed, quest(isDeed: Bool) }

    static let gap: CGFloat = 5

    /// A long question takes two lines and a taller plate.
    static func isLong(_ title: String) -> Bool { title.count > 32 }
    static func height(of title: String) -> CGFloat { isLong(title) ? 64 : 54 }

    let title: String
    let kind: Kind
    var hasTale = false
    let hint: String
    let action: () -> Void

    private var ink: Color {
        switch kind {
        case .question: DarkFantasyTheme.worldLine
        case .asked: DarkFantasyTheme.worldInkClosed
        case .book, .deed: DarkFantasyTheme.textOnGold
        case .quest: DarkFantasyTheme.forgedInkCrimson
        }
    }

    private var isGold: Bool { kind == .book || kind == .deed }
    private var isQuest: Bool { if case .quest = kind { true } else { false } }
    private var isCentred: Bool { isGold || kind == .quest(isDeed: true) }
    private var family: ForgedPlateFamily { isGold ? .gold : isQuest ? .crimson : .smoke }

    var body: some View {
        let isLong = Self.isLong(title)
        Button(action: action) {
            HStack(spacing: LayoutConstants.spaceSM) {
                if isQuest { QuestSeal(side: 36) }
                Text(title)
                    .font(isLong ? DarkFantasyTheme.worldLevel : DarkFantasyTheme.npcChoice)
                    .foregroundStyle(ink)
                    .lineLimit(2)
                    .multilineTextAlignment(isCentred ? .center : .leading)
                    .frame(maxWidth: isCentred && isQuest ? nil : .infinity, alignment: isCentred ? .center : .leading)
                // The crimson plate has rivets where the book would lie, and a mark of its own.
                if (hasTale && !isQuest) || kind == .book {
                    Image("lore-book")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 32)
                        .accessibilityHidden(true)
                }
            }
            // Clear of the gold plate's rivets.
            .padding(.horizontal, isGold ? 34 : 22)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height(of: title))
        }
        .buttonStyle(TalkChoiceStyle(family: family))
        .opacity(kind == .asked ? 0.65 : 1)
        .accessibilityHint(hint)
    }
}

struct TalkChoiceStyle: ButtonStyle {
    let family: ForgedPlateFamily

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 1 : 0)
            .background { ForgedPlate(family: family, state: configuration.isPressed ? .pressed : .normal) }
            .contentShape(Rectangle())
    }
}

// MARK: - The dark under a talk

/// The dark a talk's words stand on: nothing at the top, so whoever speaks stands in the place
/// itself. The same under a resident and under a building's keeper.
struct TalkShade: View {
    var body: some View {
        LinearGradient(stops: [
            .init(color: DarkFantasyTheme.worldDock.opacity(0), location: 0),
            .init(color: DarkFantasyTheme.worldDock.opacity(0.8), location: 0.4),
            .init(color: DarkFantasyTheme.worldDock.opacity(0.96), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .allowsHitTesting(false)
    }
}
