import SwiftUI

// MARK: - What the server says about the finds

/// `<kind>-<place>` lying about today, or a walker who carries a coin (`GET /api/world/finds`).
struct WorldFind: Decodable, Equatable {
    let id: String
    let taken: Bool
}

struct WorldFindsResponse: Decodable {
    /// false while the server keeps the finds shut: then nothing lies about.
    let open: Bool
    let finds: [WorldFind]
}

/// What one held (`POST /api/world/finds/take`), and what the account has now.
struct WorldFindPay: Decodable, Equatable {
    let findGold: Int
    let findGems: Int
    /// It told something instead.
    let rumour: Bool
    let gold: Int
    let gems: Int
}

// MARK: - Whom he has met

/// Kept on the device: the journal's count, no reward hangs on it.
enum WorldFolkMet {
    private static let key = "world.folk.met"

    static var all: Set<String> { Set(UserDefaults.standard.stringArray(forKey: key) ?? []) }

    static func meet(_ id: String) {
        var met = all
        guard met.insert(id).inserted else { return }
        UserDefaults.standard.set(met.sorted(), forKey: key)
    }
}

// MARK: - The portrait

/// `folk-<id>`, kept as data and unpacked off the main thread: a journal of them would hold
/// the screen up.
struct WorldFolkPortrait: View {
    let kind: WorldFolkKind
    /// Not met yet: only the outline.
    var isUnmet = false

    @State private var picture: UIImage?
    private static let kept = NSCache<NSString, UIImage>()

    var body: some View {
        Group {
            if let picture = picture ?? Self.kept.object(forKey: kind.portrait as NSString) {
                Image(uiImage: picture)
                    .renderingMode(isUnmet ? .template : .original)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .foregroundStyle(DarkFantasyTheme.worldSocketRim)
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
        .task(id: kind.id) { picture = await Self.unpack(kind.portrait) }
    }

    private static func unpack(_ name: String) async -> UIImage? {
        if let ready = kept.object(forKey: name as NSString) { return ready }
        let picture = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let data = NSDataAsset(name: name)?.data, let packed = UIImage(data: data, scale: 3) else { return nil }
            return packed.preparingForDisplay() ?? packed
        }.value
        if let picture { kept.setObject(picture, forKey: name as NSString) }
        return picture
    }
}

// MARK: - A meeting

/// Whoever was under the finger, and what is said about him.
struct WorldMeeting: Equatable {
    let id = UUID()
    /// nil: a thing painted on the land, with nothing of its own to show.
    var kind: WorldFolkKind?
    let name: FolkWords
    let line: FolkWords
    /// What the server has paid for it.
    var pay: WorldFindPay?

    static func == (a: WorldMeeting, b: WorldMeeting) -> Bool { a.id == b.id && a.pay == b.pay }
}

/// One line about somebody on the open world: the narrator's, in the bubble every word in the
/// game is said in (`NPCSpeech`). Lets a touch through beside itself: the land ends it.
struct WorldFolkCard: View {
    let meeting: WorldMeeting
    let metCount: Int
    let bottomInset: CGFloat
    let onBook: (String) -> Void
    let onJournal: () -> Void
    let onClose: () -> Void
    /// He can be fought (`WorldDeed.outline`): what the server asks and pays. nil: only his line.
    var offer: WorldDeedOffer?
    /// The go is being opened.
    var isOpening = false
    var onFight: () -> Void = {}

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typing = NPCTyping()
    @State private var hasRisen = false

    /// About how tall it stands over the foot of the screen: the camera goes by it.
    static let height: CGFloat = 350
    /// The row with the fight, over the foot of the card.
    static let fightRow: CGFloat = 72
    static let portraitHeight: CGFloat = 132
    /// What a find holds flies out of here.
    static let figureAnchor = "world-folk-figure"

    private var line: NPCLine {
        NPCLine(meeting.line(language), spoken: [meeting.line.en], language: language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: LayoutConstants.spaceSM) {
                if let kind = meeting.kind {
                    WorldFolkPortrait(kind: kind)
                        .frame(maxWidth: 150, alignment: .bottomLeading)
                        .frame(height: Self.portraitHeight, alignment: .bottom)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 8, y: 5)
                        .flightAnchor(Self.figureAnchor)
                        .offset(y: hasRisen ? 0 : Self.portraitHeight * 0.3)
                        .opacity(hasRisen ? 1 : 0)
                }
                Spacer(minLength: 0)
                held
                    .padding(.bottom, LayoutConstants.spaceXL)
            }
            .padding(.leading, LayoutConstants.spaceMS)
            .allowsHitTesting(false)

            Button {
                typing.isBusy(with: line) ? typing.finish(line) : onClose()
            } label: {
                NPCSpokenLine(line: line, typing: typing, size: .remark, isNarrated: true)
                    .frame(minHeight: 52, alignment: .topLeading)
                    .npcBubble(name: meeting.name(language))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(meeting.name(language)). \(meeting.line(language))")

            if let offer {
                fight(offer)
                    .padding(.top, LayoutConstants.spaceMS)
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                if let kind = meeting.kind {
                    WorldBookLink(volume: 5, isCompact: true) { onBook(kind.book) }
                        .accessibilityHint(language("Opens the page about this in the Book", "Открывает страницу об этом в Книге"))
                }
                Spacer(minLength: 0)
                Button(action: onJournal) {
                    ForgedTag(text: language("Met \(metCount) of \(WorldFolkKind.all.count)", "Встретил \(metCount) из \(WorldFolkKind.all.count)"),
                              ink: DarkFantasyTheme.worldInk, height: 34)
                        .frame(minHeight: LayoutConstants.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(language("Opens the list of whom you have met", "Открывает список встреченных"))
            }
            .padding(.top, LayoutConstants.spaceXS)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.top, LayoutConstants.spaceXL)
        .padding(.bottom, bottomInset)
        .background { TalkShade() }
        .onAppear {
            withAnimation(reduceMotion ? nil : MotionConstants.sheetSpring) { hasRisen = true }
            if UIAccessibility.isVoiceOverRunning {
                AccessibilityNotification.Announcement("\(meeting.name(language)). \(meeting.line(language))").post()
            } else {
                NPCVoice.shared.speak(meeting.line.en, in: language)
            }
        }
        .onDisappear { NPCVoice.shared.stop(meeting.line.en) }
    }

    /// What the fight costs and pays, and one button with one word.
    private func fight(_ offer: WorldDeedOffer) -> some View {
        WorldPlaceAction(title: terms(offer), line: pay(offer)) {
            if offer.unlocked {
                Group {
                    if offer.paidToday {
                        Button(language("Again", "Ещё"), action: onFight).buttonStyle(.secondary)
                    } else {
                        Button(language("Fight", "Бой"), action: onFight).buttonStyle(.fight)
                    }
                }
                .disabled(isOpening)
            }
        }
    }

    private func terms(_ offer: WorldDeedOffer) -> String {
        if !offer.unlocked { return language("Fights from level \(offer.unlockLevel)", "Дерётся с \(offer.unlockLevel) уровня") }
        if offer.paidToday { return language("Beaten today", "Сегодня побит") }
        return offer.staminaCost > 0 ? language("\(offer.staminaCost) stamina", "Энергия: \(offer.staminaCost)") : language("Free", "Бесплатно")
    }

    private func pay(_ offer: WorldDeedOffer) -> String {
        if offer.paidToday { return language("Pays again tomorrow", "Заплатит завтра") }
        return language("\(offer.gold) gold, \(offer.xp) XP", "Золото \(offer.gold), опыт \(offer.xp)")
    }

    /// What it held. Comes with the server's answer.
    @ViewBuilder
    private var held: some View {
        if let pay = meeting.pay {
            Group {
                if pay.findGems > 0 {
                    ForgedTag(text: "+\(pay.findGems)", icon: "icon-gems", ink: DarkFantasyTheme.worldInk, height: 34)
                } else if pay.findGold > 0 {
                    ForgedTag(text: "+\(pay.findGold)", icon: "icon-gold", ink: DarkFantasyTheme.worldInk, height: 34)
                } else if pay.rumour {
                    ForgedTag(text: language("A rumour", "Слух"), ink: DarkFantasyTheme.worldInk, height: 34)
                }
            }
            .transition(.scale(scale: 0.6).combined(with: .opacity))
        }
    }
}

// MARK: - The journal

/// Everybody there is to meet: those not met yet are an outline and the land they walk.
struct WorldFolkJournal: View {
    let met: Set<String>
    /// Finds that lie somewhere today: only to them is there a way.
    let lying: Set<String>
    let size: CGSize
    /// The hero's header ends here: his purse stays in sight.
    let top: CGFloat
    let onPick: (WorldFolkKind) -> Void
    let onClose: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private let columns = [GridItem(.adaptive(minimum: 92), spacing: LayoutConstants.spaceSM, alignment: .top)]
    private static let figure: CGFloat = 66

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(0.72)
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            VStack(spacing: LayoutConstants.spaceMS) {
                Text(language("Met \(met.count) of \(WorldFolkKind.all.count)", "Встретил \(met.count) из \(WorldFolkKind.all.count)"))
                    .font(language.sectionFont)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: LayoutConstants.spaceMS) {
                        ForEach(WorldFolkKind.all) { cell($0) }
                    }
                }
            }
            .padding(LayoutConstants.spaceLG)
            .forgedPanel()
            .overlay(alignment: .topTrailing) {
                Button(action: onClose) {
                    GameGlyph("xmark")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
                .buttonStyle(.forgedIcon(.round, size: 44))
                .offset(x: 2, y: -16)
                .accessibilityLabel(language("Close", "Закрыть"))
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, top + LayoutConstants.spaceXL)
            .padding(.bottom, LayoutConstants.spaceXL)
            .frame(maxWidth: 520)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
    }

    private func cell(_ kind: WorldFolkKind) -> some View {
        let isMet = met.contains(kind.id)
        let hasWay = !kind.isFind || (isMet && lying.contains(kind.id))
        let title: String = isMet ? kind.name(language) : kind.land.map { $0(language) } ?? language("Look closer", "Приглядись")
        return Button { onPick(kind) } label: {
            VStack(spacing: LayoutConstants.spaceXS) {
                WorldFolkPortrait(kind: kind, isUnmet: !isMet)
                    .frame(height: Self.figure)
                Text(title)
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(isMet ? DarkFantasyTheme.worldInk : DarkFantasyTheme.worldInkClosed)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!hasWay)
        .accessibilityHint(hasWay ? language("Shows where it is now", "Показывает, где он сейчас") : "")
    }
}
