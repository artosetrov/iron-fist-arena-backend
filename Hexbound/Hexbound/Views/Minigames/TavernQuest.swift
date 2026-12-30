import SwiftUI

// MARK: - The bone lock

/// Mort's box from the old burial pit: a lock of four bones, three tries a day. Three people
/// remember the order: Mort, who buried, Sir Osric, who stood beside, and a dream in the hero's
/// own bed. One of them lies (the buried bell names the liar). Inside lies a receipt: where the
/// five fingers of the bone hand are. Kept on the device, like the mine's finds: it pays nothing
/// and promises nothing.
enum TavernQuest {
    static let clueMort = "tavern.clue.mort"
    static let clueOsric = "tavern.clue.osric"
    static let clueDream = "tavern.clue.dream"

    /// Head, legs, chest, head: Mort's order, and the dream's.
    static let truth = [0, 2, 1, 0]
    /// Head, chest, legs, head: Sir Osric's.
    static let osricOrder = [0, 1, 2, 0]
    static let triesPerDay = 3

    private static let openKey = "tavern.lock.open"
    private static let turnedKey = "tavern.lock.turned"
    private static let triesKey = "tavern.lock.tries"
    private static let dayKey = "tavern.lock.day"

    static var isOpen: Bool { UserDefaults.standard.bool(forKey: openKey) }

    static func knows(_ clue: String) -> Bool { CityTalk.heard.contains(clue) }

    static func bone(_ index: Int) -> String {
        switch index {
        case 0: TavernTalk.t("Head", "Голова")
        case 1: TavernTalk.t("Chest", "Грудь")
        default: TavernTalk.t("Legs", "Ноги")
        }
    }

    /// How the bones stand now.
    static var turned: [Int] {
        get {
            let saved = UserDefaults.standard.array(forKey: turnedKey) as? [Int] ?? []
            return saved.count == 4 ? saved : [0, 0, 0, 0]
        }
        set { UserDefaults.standard.set(newValue, forKey: turnedKey) }
    }

    /// Tries left today; the lock comes unstuck at midnight UTC.
    static var tries: Int {
        get {
            guard UserDefaults.standard.string(forKey: dayKey) == today else { return triesPerDay }
            return UserDefaults.standard.integer(forKey: triesKey)
        }
        set {
            UserDefaults.standard.set(today, forKey: dayKey)
            UserDefaults.standard.set(newValue, forKey: triesKey)
        }
    }

    /// Turns the bones as they stand: true when the lock gives.
    static func tryLock() -> Bool {
        guard !isOpen, tries > 0 else { return false }
        if turned == truth {
            UserDefaults.standard.set(true, forKey: openKey)
            return true
        }
        tries -= 1
        return false
    }

    private static var today: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let c = calendar.dateComponents([.year, .month, .day], from: Date())
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
}

/// The five fingers the receipt names, and where each one is.
struct TavernFinger {
    let name: String
    let place: String
    let line: String
    /// The thumb comes with the archfiend's goblet.
    var isThumb = false

    static let all: [TavernFinger] = [
        TavernFinger(name: TavernTalk.t("Little finger", "Мизинец"), place: "the-drowned-yard",
                     line: TavernTalk.t("One of Edric's drowned carries it about the flooded graves. He will want your name for it.",
                                        "Один из утопленников Эдрика носит его по затопленному погосту. Взамен попросит имя.")),
        TavernFinger(name: TavernTalk.t("Ring finger", "Безымянный"), place: "magroth-the-molten-king",
                     line: TavernTalk.t("Went up with the night shift's quota. Magroth signed for it.", "Уехал наверх с нормой ночной смены. Расписался Магрот.")),
        TavernFinger(name: TavernTalk.t("Middle finger", "Средний"), place: "mycora-the-overgrowth",
                     line: TavernTalk.t("Rix hired it out. The man took it to the grotto, and Mycora kept them both.",
                                        "Рикс сдал его внаём. Наниматель ушёл с ним в грот, и Микора оставила себе обоих.")),
        TavernFinger(name: TavernTalk.t("Index finger", "Указательный"), place: "beast-bones",
                     line: TavernTalk.t("In the belly of the Rime Scavenger, by the Ribs. That is what they wait for there.", "В брюхе Снежного Падальщика, у Рёбер. Его там и ждут.")),
        TavernFinger(name: TavernTalk.t("Thumb", "Большой"), place: "archfiend-malachar",
                     line: TavernTalk.t("Malachar holds his goblet with it. When the throne is shut, it lies in pledge with Nyxul.",
                                        "Им Малахар держит кубок. Пока трон закрыт, палец в залоге у Никзула."), isThumb: true),
    ]
}

// MARK: - The daily gifts

/// Grotmund's vial and the Thief's find: once per account per UTC day, given by the server
/// (`/api/tavern`, ECONOMY_RULES R22). An older server has no tavern: nothing is offered then.
struct TavernGiftState: Decodable {
    struct Gift: Decodable {
        let ready: Bool
        let nextAt: String
    }

    /// The glove the Thief took off the hero's chest: once per account.
    struct Glove: Decodable {
        let ready: Bool
    }

    var vial: Gift
    var find: Gift
    /// nil from a server that knows nothing of it.
    var glove: Glove?
    /// Grotmund's drinks, when asked for a hero; nil from an older server.
    var bar: TavernBarState?
}

/// What the caught Thief gave back (`POST /api/tavern/glove`).
struct ThiefGloveAnswer: Decodable {
    let glove: TributeGift
}

struct TavernGiftAnswer: Decodable {
    let gold: Int?
    let consumableType: String?
    let quantity: Int?
    let nextAt: String
}

private struct TavernGiftRequest: Encodable {
    let characterId: String
}

@MainActor
enum TavernGifts {
    /// `characterId`: whose drinks to show too.
    static func load(characterId: String? = nil) async -> TavernGiftState? {
        try? await APIClient.shared.get(APIEndpoints.tavern, params: characterId.map { ["character_id": $0] } ?? [:])
    }

    /// nil when the gift could not be taken (already taken today, no connection).
    static func take(_ gift: TavernTalk.Deed, characterId: String) async -> TavernGiftAnswer? {
        let path = gift == .vial ? APIEndpoints.tavernVial : APIEndpoints.tavernFind
        return try? await APIClient.shared.post(path, body: TavernGiftRequest(characterId: characterId))
    }

    /// The hero's glove out of the Thief's bag; nil when he gave nothing.
    static func takeGlove(characterId: String) async -> TributeGift? {
        let answer: ThiefGloveAnswer? = try? await APIClient.shared.post(
            APIEndpoints.tavernGlove, body: TavernGiftRequest(characterId: characterId))
        return answer?.glove
    }

    /// "5h 12m" / "5 ч 12 мин" until the next gift.
    static func wait(until iso: String, in language: GameLanguage) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) ?? Date().addingTimeInterval(3600)
        let minutes = max(1, Int(date.timeIntervalSinceNow / 60))
        return language("\(minutes / 60)h \(minutes % 60)m", "\(minutes / 60) ч \(minutes % 60) мин")
    }
}

// MARK: - The cards

/// A card over the tavern: nothing behind it can be touched while it is up, the cross is the
/// way out (as an item's card, Art 2026-12-27).
struct TavernCard<Content: View>: View {
    let onClose: () -> Void
    @ViewBuilder let content: Content
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    /// How tall its words are, and how much room the screen leaves them.
    @State private var wanted: CGFloat = 0
    @State private var room: CGFloat = 0

    /// The room above and below for the title and the thumb.
    private var air: CGFloat { LayoutConstants.spaceLG }
    /// The panel's rim: what scrolls is cut before it, not on it.
    private var rim: CGFloat { LayoutConstants.spaceSM }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityDense)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                    content
                }
                .padding(.horizontal, LayoutConstants.spaceLG)
                .padding(.vertical, LayoutConstants.spaceMD)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wanted = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            // As tall as its words, but never taller than the screen: then it scrolls.
            .frame(height: wanted > 0 && room > 0 ? min(wanted, room) : nil)
            .padding(.vertical, rim)
            .background { ForgedPanel() }
            .overlay(alignment: .topTrailing) {
                Button(action: onClose) {
                    GameGlyph("xmark")
                }
                .buttonStyle(.closeButton)
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                .contentShape(Rectangle())
                .offset(x: 6, y: -6)
                .accessibilityLabel(language("Close", "Закрыть"))
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, air)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 - (air + rim) * 2 }
        .transition(.opacity)
    }
}

/// A word on the kit's plate, as a talk's question is.
private struct TavernPlateStyle: ButtonStyle {
    let family: ForgedPlateFamily

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 1 : 0)
            .background { ForgedPlate(family: family, state: configuration.isPressed ? .pressed : .normal) }
            .contentShape(Rectangle())
    }
}

struct TavernLockCard: View {
    let onClose: () -> Void
    let onReceipt: () -> Void
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var turned = TavernQuest.turned
    @State private var tries = TavernQuest.tries
    @State private var isOpen = TavernQuest.isOpen
    @State private var verdict: String?

    private var page: TavernLore.Page? { TavernLore.pages["the-bone-lock"] }

    var body: some View {
        TavernCard(onClose: onClose) {
            Text(language.city(page?.title ?? "The Bone Lock"))
                .font(language.sectionFont)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .padding(.trailing, LayoutConstants.touchMin)
            if let lead = page?.lead {
                Text(language.city(lead))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            witnesses
            if isOpen {
                Text(language("The lock is open. A receipt was inside.", "Замок открыт. Внутри была расписка."))
                    .font(DarkFantasyTheme.machineText)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Button(language("Read the receipt", "Читать расписку"), action: onReceipt)
                    .buttonStyle(.primary)
            } else {
                Text(language("Tap a bone to turn it: head, chest, legs.", "Тапай кость, чтобы повернуть её: голова, грудь, ноги."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                bones
                Text(verdict ?? (tries > 0 ? language("Tries left: \(tries)", "Попыток: \(tries)")
                                          : language("The lock is jammed until tomorrow.", "Замок заклинило до завтра.")))
                    .font(DarkFantasyTheme.machineText)
                    .foregroundStyle(tries > 0 ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
                if tries > 0 {
                    Button(language("Turn the bones", "Повернуть кости"), action: turn)
                        .buttonStyle(.primary)
                }
            }
        }
    }

    private var witnesses: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            Text(language("Who remembers what", "Кто что помнит"))
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(DarkFantasyTheme.worldLine)
            witness(language("Mort, who buried", "Морт, хоронил"), TavernQuest.clueMort, TavernQuest.truth)
            witness(language("Sir Osric, who stood beside", "Сэр Осрик, стоял рядом"), TavernQuest.clueOsric, TavernQuest.osricOrder)
            witness(language("A dream in your room", "Сон в твоей комнате"), TavernQuest.clueDream, TavernQuest.truth)
            if let bell = TavernLore.pages["buried-bell"]?.text.first {
                Text(language.city(bell))
                    .font(DarkFantasyTheme.body)
                    .italic()
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, LayoutConstants.spaceXS)
            }
        }
        .padding(LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .forgedWell()
    }

    private func witness(_ who: String, _ clue: String, _ order: [Int]) -> some View {
        let known = TavernQuest.knows(clue)
        let words = known ? order.map { language.city(TavernQuest.bone($0)) }.joined(separator: " · ")
                          : language("not known yet", "пока не знаешь")
        return (Text(who + ": ").foregroundColor(DarkFantasyTheme.goldBright) + Text(words).foregroundColor(known ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textSecondary))
            .font(DarkFantasyTheme.body)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var bones: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            ForEach(0..<4, id: \.self) { index in
                Button {
                    HapticManager.light()
                    SFXManager.shared.play(.uiTap)
                    turned[index] = (turned[index] + 1) % 3
                    TavernQuest.turned = turned
                    verdict = nil
                } label: {
                    Text(language.city(TavernQuest.bone(turned[index])))
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                }
                .buttonStyle(TavernPlateStyle(family: .iron))
                .accessibilityLabel(language("Bone \(index + 1): ", "Кость \(index + 1): ") + language.city(TavernQuest.bone(turned[index])))
            }
        }
    }

    private func turn() {
        if TavernQuest.tryLock() {
            HapticManager.success()
            SFXManager.shared.play(.uiConfirm)
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isOpen = true }
        } else {
            HapticManager.error()
            SFXManager.shared.play(.uiError)
            tries = TavernQuest.tries
            verdict = tries > 0 ? language("An empty click. Somebody lied. Tries left: \(tries)", "Щёлкнуло впустую. Кто-то соврал. Попыток: \(tries)")
                                : language("The lock is jammed until tomorrow.", "Замок заклинило до завтра.")
        }
    }
}

struct TavernFingersCard: View {
    let hasThumb: Bool
    let onClose: () -> Void
    let onBook: (String) -> Void
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        TavernCard(onClose: onClose) {
            Text(language("Five fingers", "Пять пальцев"))
                .font(language.sectionFont)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .padding(.trailing, LayoutConstants.touchMin)
            if let lead = TavernLore.pages["the-right-hand"]?.lead {
                Text(language.city(lead))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(TavernFinger.all, id: \.name) { finger in
                row(finger)
            }
            Text(language("Gather the whole hand, and the dragon's door will open.", "Собери кисть целиком, и дверь дракона откроется."))
                .font(DarkFantasyTheme.body)
                .italic()
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(language("In the Book: the Bone Hand", "В Книге: Костяная рука")) { onBook("the-right-hand") }
                .buttonStyle(.primary)
        }
    }

    private func row(_ finger: TavernFinger) -> some View {
        let isHis = finger.isThumb && hasThumb
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack {
                Text(language.city(finger.name))
                    .font(DarkFantasyTheme.machineText)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Spacer(minLength: LayoutConstants.spaceSM)
                if isHis {
                    ForgedTag(text: language("Yours", "У тебя"), ink: DarkFantasyTheme.goldBright)
                }
            }
            Text(language.city(TavernLore.pages[finger.place]?.title ?? finger.place))
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(DarkFantasyTheme.worldLine)
            Text(isHis ? language("The goblet hangs on your wall. The thumb is with it.", "Кубок висит у тебя на стене. Палец при нём.")
                       : language.city(finger.line))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Button { onBook(finger.place) } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(language("In the Book", "В Книге"))
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.worldLine)
                    Image("lore-book")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 26)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 22)
                .frame(height: 46)
            }
            .buttonStyle(TavernPlateStyle(family: .smoke))
        }
        .padding(LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .forgedWell()
    }
}
