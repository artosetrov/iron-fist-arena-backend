import SwiftUI

// MARK: - Beyond the Wall: every place that has a deed, on one page
//
// 2026-12-28, Art, with the prototype's journal on a screenshot: "do we have this in the
// library?" The rules stood on every place's page, the list of the places nowhere. It is the
// first page of volume VI: what a place takes, what it pays, the level it opens at, and which
// have paid today. The numbers are the server's (`WorldDeedOffer`), the names are the Book's.
// A tap opens the place's page at its rules, and the arrow there leads back to the list.

struct LoreDeedsPage: View {
    let model: LoreLibraryModel
    let onTravel: (LorePlace) -> Void
    @Environment(AppState.self) private var appState

    private var language: GameLanguage { model.language }

    static func title(in language: GameLanguage) -> String { language("Beyond the Wall", "Дела за стеной") }
    static func line(in language: GameLanguage) -> String {
        language("What each place wants from you, and what it pays.", "Чего хочет каждое место и сколько платит.")
    }

    /// A place of the map, and the server's word on it; nil while it has not said any.
    private struct Row: Identifiable {
        let spot: WorldSpot
        let id: String
        let offer: WorldDeedOffer?
    }

    /// In the order they open; places of one level as the map lists them.
    private var rows: [Row] {
        let all = WorldMap.spots.map { spot -> Row in
            let id = WorldDeed(spot: spot).id
            return Row(spot: spot, id: id, offer: model.deeds?[id])
        }
        let levels = Set(all.map { $0.offer?.unlockLevel ?? 0 }).sorted()
        return levels.flatMap { level in all.filter { ($0.offer?.unlockLevel ?? 0) == level } }
    }

    var body: some View {
        let rows = self.rows
        ScrollViewReader { reader in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Self.title(in: language))
                        .font(language.titleFont)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                        .accessibilityAddTraits(.isHeader)
                    Text(Self.line(in: language))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, LayoutConstants.spaceXS)

                    if model.deeds != nil {
                        let open = rows.filter { $0.offer?.unlocked == true }
                        let waiting = open.filter { $0.offer?.paidToday == false }
                        today(done: open.count - waiting.count, of: open.count, gold: waiting.reduce(0) { $0 + gold($1) })
                        chapter(language("NOT DONE TODAY", "ЕЩЁ НЕ СДЕЛАНО"), waiting)
                        chapter(language("DONE TODAY", "СДЕЛАНО СЕГОДНЯ"), open.filter { $0.offer?.paidToday == true })
                        chapter(language("TOO EARLY FOR YOU", "ТЕБЕ ЕЩЁ РАНО"), rows.filter { $0.offer?.unlocked != true })
                    } else {
                        unknown
                        chapter(language("THE PLACES", "МЕСТА"), rows)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, LoreStage.pageFoot)
            }
            .onAppear {
                // Back from a place's rules: the list lies open where it was.
                if let last = model.lastDeed { reader.scrollTo(last, anchor: .center) }
            }
        }
        .task { await model.loadDeeds(appState) }
    }

    /// What a clean win pays on the highest notch open there.
    private func gold(_ row: Row) -> Int {
        row.offer.map { $0.gold(at: $0.topNotch) } ?? 0
    }

    // MARK: Today

    private func today(done: Int, of open: Int, gold: Int) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedProgressBar(fraction: open > 0 ? Double(done) / Double(open) : 0, height: 16)
                Text(language("\(done) of \(open)", "\(done) из \(open)"))
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(language("\(done) of \(open) places done today", "Сделано сегодня мест: \(done) из \(open)"))
            if gold > 0 {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(language("Still lying out there:", "Там ещё лежит:"))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    number("reward-gold", gold)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(language("Gold still lying out there: \(gold)", "Там ещё лежит золота: \(gold)"))
            }
        }
        .padding(.top, LayoutConstants.spaceSM)
    }

    /// The server has said nothing: on the way, no connection, or the deeds are shut.
    @ViewBuilder
    private var unknown: some View {
        if model.isAskingDeeds {
            Text(language("Asking what they pay today…", "Узнаю, сколько платят сегодня…"))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .padding(.top, LayoutConstants.spaceSM)
        } else {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                Text(language("No word on what they take and pay today.", "Что берут и сколько платят сегодня, неизвестно."))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Button { Task { await model.loadDeeds(appState) } } label: { Text(language("Try Again", "Ещё раз")) }
                    .buttonStyle(.compactPrimary)
            }
            .padding(.top, LayoutConstants.spaceSM)
        }
    }

    // MARK: The list

    @ViewBuilder
    private func chapter(_ name: String, _ rows: [Row]) -> some View {
        if !rows.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text(name)
                    .foregroundStyle(DarkFantasyTheme.loreRubric)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: LayoutConstants.spaceSM)
                Text("\(rows.count)")
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            }
            .font(DarkFantasyTheme.loreLabel)
            .padding(.top, LayoutConstants.spaceMD)
            .padding(.bottom, LayoutConstants.spaceXS)
            ForEach(rows) { row in line(row).id(row.id) }
        }
    }

    private func line(_ row: Row) -> some View {
        let place = LorePlace.spot(row.spot.name)
        let isShut = row.offer?.unlocked == false
        let canRead = model.openIds.contains(row.spot.bookEntry)
        return Button {
            HapticManager.light()
            if canRead { model.turnToRules(of: row.spot.bookEntry, deed: row.id) } else { onTravel(place) }
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(row.spot.iconAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
                    .grayscale(isShut ? 1 : 0)
                    .opacity(isShut ? 0.6 : 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.title(of: place))
                        .font(language.rowFont)
                        .foregroundStyle(row.id == model.lastDeed ? DarkFantasyTheme.loreRubric
                                         : isShut ? DarkFantasyTheme.loreInkSoft : DarkFantasyTheme.parchmentInk)
                    Text(LoreDeedWords.line(row.id, language))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let offer = row.offer { terms(offer, gold: gold(row)) }
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .padding(.vertical, LayoutConstants.spaceXS)
            .overlay(alignment: .top) { LoreRule() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Its page is under wax and the place itself is shut: nowhere to go yet.
        .disabled(isShut && !canRead)
        .accessibilityElement(children: .combine)
        .accessibilityHint(canRead ? language("Opens its rules", "Откроет правила") : language("Leads there on the map", "Приведёт туда на карте"))
    }

    /// The right edge of a row: the level, or that it is done, or the price over the pay.
    @ViewBuilder
    private func terms(_ offer: WorldDeedOffer, gold: Int) -> some View {
        Group {
            if !offer.unlocked {
                Text(language("LEVEL \(offer.unlockLevel)", "УР. \(offer.unlockLevel)"))
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            } else if offer.paidToday {
                Text(language("DONE", "СДЕЛАНО"))
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            } else {
                VStack(alignment: .trailing, spacing: 0) {
                    if offer.staminaCost > 0 {
                        number("icon-stamina", offer.staminaCost)
                            .accessibilityLabel(language("takes \(offer.staminaCost) stamina", "берёт энергии: \(offer.staminaCost)"))
                    } else {
                        Text(language("FREE", "ДАРОМ")).foregroundStyle(DarkFantasyTheme.loreRubric)
                    }
                    if gold > 0 {
                        number("reward-gold", gold)
                            .accessibilityLabel(language("pays \(gold) gold", "платит золота: \(gold)"))
                    }
                }
            }
        }
        .font(DarkFantasyTheme.loreLabel)
        .lineLimit(1)
        .fixedSize()
    }

    private func number(_ picture: String, _ amount: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: picture)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
            Text("\(amount)")
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.parchmentInk)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The way to the list, first under the heading of volume VI.
struct LoreDeedsLink: View {
    let model: LoreLibraryModel

    private var language: GameLanguage { model.language }

    var body: some View {
        Button {
            HapticManager.light()
            model.turnToDeeds()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(decorative: "spot-icon-sword")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 1) {
                    Text(LoreDeedsPage.title(in: language))
                        .font(language.rowFont)
                        .foregroundStyle(DarkFantasyTheme.loreRubric)
                    if model.isHere(.deeds) { LoreHereMark(language: language) }
                    Text(LoreDeedsPage.line(in: language))
                        .font(language.italicFont)
                        .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                LoreRowEnd(model: model, page: .deeds)
                Image(decorative: "ui-arrow-right")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
            }
            .padding(.vertical, LayoutConstants.spaceXS)
            .padding(.horizontal, LayoutConstants.spaceSM)
            .background(
                DarkFantasyTheme.loreCandle.opacity(0.22),
                in: RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .stroke(DarkFantasyTheme.loreInkSoft.opacity(0.45), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, LayoutConstants.spaceMD)
        .accessibilityElement(children: .combine)
    }
}

/// "The Five · puzzle": a deed and its kind, as its own page names them (`js/data.js`).
/// Every spot of the map needs its line here; `scripts/check_howto.py` holds it to that.
enum LoreDeedWords {
    static func line(_ id: String, _ language: GameLanguage) -> String {
        guard let words = all[id] else { return "" }
        return language(words.en, words.ru)
    }

    private static let all: [String: (en: String, ru: String)] = [
        "stones": ("The Five · puzzle", "Пятеро · головоломка"),
        "sword": ("Pull · reflex", "Тяни · реакция"),
        "colossus": ("Rivets · puzzle", "Заклёпки · головоломка"),
        "bones": ("Dice by the Fire · dice", "Кости у костра · кости"),
        "wreck": ("The Bone Lock · code lock", "Костяной замок · замок с кодом"),
        "mill": ("Millstones · puzzle", "Жернова · головоломка"),
        "camp": ("One Throw · dice", "Один бросок · кости"),
        "tower": ("Don't Blink · reflex", "Не моргай · реакция"),
        "pines": ("The Trail · puzzle", "Тропа · головоломка"),
        "cart": ("Sort the Load · puzzle", "Разбери груз · головоломка"),
        "skull": ("The Dig · search", "Раскопки · поиск"),
        "rock": ("Check the Tide · place", "Сверь прилив · место"),
        "bell": ("Who Lies · riddle", "Кто врёт · загадка"),
        "wheel": ("The Pointer · puzzle", "Стрелка · головоломка"),
        "ice": ("Find Your Own · search", "Найди своего · поиск"),
        "graves": ("Lay the Slabs · puzzle", "Уложи плиты · головоломка"),
        "shallows": ("Low Tide · gathering", "Отлив · сбор"),
        "pool": ("A Sip · memory", "Глоток · память"),
        "lantern": ("Light the Torch · place", "Зажги факел · место"),
        "cross": ("The One Who Waits · fight", "Тот, кто ждёт · бой"),
        "shore": ("Stand and Listen · risk", "Стой и слушай · риск"),
        "gallery": ("The Night Shift's Lock · code lock", "Замок ночной смены · замок с кодом"),
        "burrow": ("Keep Quiet · puzzle", "Не шуми · головоломка"),
    ]
}
