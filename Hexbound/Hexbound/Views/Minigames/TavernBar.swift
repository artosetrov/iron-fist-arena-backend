import SwiftUI

// MARK: - Grotmund's drinks

/// What Grotmund pours for the next fight with a boss or a beast (ECONOMY_RULES R22.1). The
/// server owns the prices, the rules and the effects; the words are here.
enum TavernDrink: String, CaseIterable, Identifiable {
    case beer1 = "beer_1", beer2 = "beer_2", beer3 = "beer_3", water, blood

    var id: String { rawValue }
    /// How many mugs of the blue are in him with this one.
    var mugs: Int {
        switch self {
        case .beer1: 1
        case .beer2: 2
        case .beer3: 3
        case .water, .blood: 0
        }
    }

    var art: String { "tavern-drink-\((Self.allCases.firstIndex(of: self) ?? 0) + 1)" }

    var name: String {
        switch self {
        case .beer1: TavernTalk.t("Blue beer", "Синее пиво")
        case .beer2: TavernTalk.t("Second mug", "Вторая кружка")
        case .beer3: TavernTalk.t("Third. “Flooded”", "Третья. «Залитый»")
        case .water: TavernTalk.t("Clean water", "Чистая вода")
        case .blood: TavernTalk.t("Blood of the Remembering", "Кровь Помнящего")
        }
    }

    /// What it does, in the player's language.
    func effect(in language: GameLanguage, killers: [String]) -> String {
        switch self {
        case .beer1: return language("Start the fight with 3 Focus.", "Бой начнёшь с 3 фокуса.")
        case .beer2: return language("Start with 4 Focus: choose a face right away.", "Бой начнёшь с 4 фокуса: грань выбираешь сразу.")
        case .beer3: return language("Start with 5 Focus.", "Бой начнёшь с 5 фокуса.")
        case .water: return language("You have no scent: the boss misses the first round. One a day.",
                                     "Ты не пахнешь: босс пропускает первый раунд. Одна в день.")
        case .blood:
            let who = killers.isEmpty
                ? language("Against whoever has killed you before.", "Против того, кто тебя уже убивал.")
                : language("Against those who have killed you: ", "Против тех, кто тебя уже убивал: ")
                    + killers.map { language.city($0) }.joined(separator: ", ") + "."
            return who + language(" Where he wounds you first, he then hits half as hard. One a day.",
                                  " Куда ранит первым, туда дальше бьёт вдвое слабее. Одна в день.")
        }
    }

    /// What the third mug takes in return.
    func warning(in language: GameLanguage) -> String? {
        guard self == .beer3 else { return nil }
        return language("For 3 rounds you hit only the head. The boss hits 10% harder.",
                        "3 раунда бьёшь только в голову. Босс бьёт на 10% сильнее.")
    }

    /// What he holds, for the line under the title.
    func held(in language: GameLanguage) -> String {
        let what = switch self {
        case .beer1: language("1 mug", "1 кружка")
        case .beer2: language("2 mugs", "2 кружки")
        case .beer3: language("Flooded", "Залитый")
        case .water: language("No scent", "Не пахнешь")
        case .blood: language("You remember the blow", "Помнишь удар")
        }
        return what + language(": until your next boss or beast", ": до ближайшего босса или зверя")
    }

    /// Grotmund, as he pours it.
    var said: String {
        switch self {
        case .beer1: TavernTalk.t("Drink. It is well water. Almost.", "Пей. Это вода из колодца. Почти.")
        case .beer2: TavernTalk.t("You are glowing already. Lovely. The doctors say it is a bad sign.", "Уже светишься. Красиво. Врачи говорят, зря.")
        case .beer3: TavernTalk.t("A third? Pouring. Tell me your name now. You will not remember it later.", "Третью? Наливаю. Имя скажи сейчас, потом не вспомнишь.")
        case .water: TavernTalk.t("From the king's own barrel. You never drank it, I never sold it.", "Из королевской бочки. Ты её не пил, я её не продавал.")
        case .blood: TavernTalk.t("He remembers every blow. Now so do you. Don't thank me.", "Он помнит каждый удар. Теперь помнишь и ты. Не благодари.")
        }
    }

    static let greeting = TavernTalk.t("What'll it be, warrior? If you don't spend Focus in a fight, skip the beer. It won't help.",
                                       "Чё налить тебе, воин? Не тратишь фокус в бою, пиво не бери. Толку не будет.")
    /// Three mugs are in him.
    static let enough = TavernTalk.t("You have had enough. That is not concern. That is sanitation.", "Тебе хватит. Это не забота, это санитария.")
}

/// The counter, as the server has it for this hero (`GET /api/tavern?character_id=`).
struct TavernBarState: Decodable, Equatable {
    struct Offer: Decodable, Equatable {
        let id: String
        let price: Int
        /// Why he does not pour it now; nil: he does.
        let refusal: String?
    }

    let held: String?
    let killers: [String]
    let drinks: [Offer]

    var drink: TavernDrink? { held.flatMap(TavernDrink.init) }
}

struct TavernDrinkAnswer: Decodable {
    let gold: Int
    let bar: TavernBarState
}

private struct TavernDrinkRequest: Encodable {
    let characterId: String
    let drink: String
}

extension TavernGifts {
    static func buy(_ drink: TavernDrink, characterId: String) async -> TavernDrinkAnswer? {
        try? await APIClient.shared.post(APIEndpoints.tavernDrink, body: TavernDrinkRequest(characterId: characterId, drink: drink.rawValue))
    }
}

// MARK: - The counter

struct TavernBarCard: View {
    let bar: TavernBarState
    let gold: Int
    /// The one being poured.
    let pouring: TavernDrink?
    /// The last one poured here: Grotmund speaks of it.
    let poured: TavernDrink?
    let onBuy: (TavernDrink) -> Void
    let onClose: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var typing = NPCTyping()

    private var words: String { poured?.said ?? (bar.drink == .beer3 ? TavernDrink.enough : TavernDrink.greeting) }

    var body: some View {
        TavernCard(onClose: onClose) {
            Text(language("Grotmund's bar", "Стойка Гротмунда"))
                .font(language.sectionFont)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .padding(.trailing, LayoutConstants.touchMin)
            HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
                Image(decorative: NPCSpeaker.tavern.face)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 60, height: 60)
                NPCSpokenLine(line: NPCLine(language.city(words), spoken: [words], language: language), typing: typing, size: .remark)
                    // Two lines and three stand equally tall.
                    .frame(minHeight: 62, alignment: .leading)
            }
            if let held = bar.drink {
                Text(held.held(in: language))
                    .font(DarkFantasyTheme.machineText)
                    .foregroundStyle(DarkFantasyTheme.info)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(TavernDrink.allCases) { drink in
                if let offer = bar.drinks.first(where: { $0.id == drink.rawValue }) { row(drink, offer) }
            }
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(language("In your purse", "В кошельке"))
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                CurrencyDisplay(gold: gold, size: .compact, currencyType: .gold, animated: false)
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear { NPCVoice.shared.speak(words, in: language) }
        .onChange(of: poured) { NPCVoice.shared.speak(words, in: language) }
        .onDisappear { NPCVoice.shared.stop() }
    }

    /// The name and the price on one line, what it does under both.
    private func row(_ drink: TavernDrink, _ offer: TavernBarState.Offer) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Image(decorative: drink.art)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 48, height: 60)
                .saturation(offer.refusal == nil ? 1 : 0.35)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(language.city(drink.name))
                        .font(language == .en ? DarkFantasyTheme.cardTitle : DarkFantasyTheme.npcNameCyrillic)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    deal(drink, offer)
                }
                .frame(minHeight: LayoutConstants.buttonHeightSM)
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(drink.effect(in: language, killers: bar.killers))
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                    if let warning = drink.warning(in: language) {
                        Text(warning)
                            .foregroundStyle(DarkFantasyTheme.textDanger)
                    }
                }
                .font(DarkFantasyTheme.itemCardLabel)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(LayoutConstants.spaceMS)
        .forgedWell()
    }

    /// The price to tap, or why he does not pour.
    @ViewBuilder
    private func deal(_ drink: TavernDrink, _ offer: TavernBarState.Offer) -> some View {
        if let why = refusal(offer.refusal) {
            Text(why)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .multilineTextAlignment(.trailing)
                // Only the long one wraps: the short ones leave the name its line.
                .fixedSize(horizontal: offer.refusal != "nobody_killed_you", vertical: true)
        } else {
            Button { onBuy(drink) } label: {
                if pouring == drink {
                    ForgedCogLoader().tint(DarkFantasyTheme.gold)
                } else {
                    CurrencyDisplay(gold: offer.price, size: .mini, currencyType: .gold, animated: false,
                                    textColorOverride: gold < offer.price ? DarkFantasyTheme.danger : nil)
                }
            }
            .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
            .fixedSize()
            .contentShape(Rectangle().inset(by: -6))
            .disabled(pouring != nil || gold < offer.price)
            .accessibilityLabel(language("Buy \(language.city(drink.name)) for \(offer.price) gold",
                                         "Купить: \(language.city(drink.name)), \(offer.price) золота"))
        }
    }

    private func refusal(_ code: String?) -> String? {
        switch code {
        case nil: nil
        case "drunk": language("Drunk", "Выпито")
        case "no_mixing": language("No mixing", "Не мешаем")
        case "too_early": language("Too early", "Рано")
        case "tomorrow": language("Tomorrow", "Завтра")
        case "nobody_killed_you": language("Nobody has killed you yet", "Тебя ещё никто не убил")
        default: language("Not now", "Не сейчас")
        }
    }
}
