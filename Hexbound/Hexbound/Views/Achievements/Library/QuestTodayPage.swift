import SwiftUI

// MARK: - The day's quests, a sheet of the quest book

/// Three jobs till midnight and the day's chest (Art, 2026-12-28; before it, a screen of forged
/// cards). Whatever can be taken has a red ribbon; the rest shows how far it is and the way there.
struct QuestTodayPage: View {
    let book: QuestBookModel
    let vm: DailyQuestsViewModel
    let language: GameLanguage

    @Environment(AppState.self) private var appState

    /// At the level cap XP goes nowhere and is not shown.
    private var earnsXp: Bool { appState.currentCharacter?.earnsXp ?? true }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuestHeading(text: language("Today", "Сегодня"), language: language)
            TimelineView(.periodic(from: .now, by: 60)) { timeline in
                let left = QuestDay.untilReset(from: timeline.date)
                // "3h 15m"
                let ru = left.replacingOccurrences(of: "h", with: "\u{a0}ч").replacingOccurrences(of: "m", with: "\u{a0}мин")
                note(language("New quests in \(left)", "Новые дела через \(ru)"))
            }
            .padding(.top, LayoutConstants.spaceXS)
            .padding(.bottom, LayoutConstants.spaceMS)

            if vm.quests.isEmpty {
                empty
            } else {
                ForEach(vm.quests) { row($0) }
                chest
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(language.italicFont)
            .foregroundStyle(DarkFantasyTheme.loreInkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var empty: some View {
        if vm.errorMessage != nil {
            note(language("The page would not open. Check the connection.", "Страница не открылась. Проверь связь."))
                .padding(.bottom, LayoutConstants.spaceMS)
            QuestRibbon(text: language("Try Again", "Ещё раз"), language: language) {
                guard !book.isHeld else { return }
                Task { await vm.loadQuests() }
            }
        } else {
            ForgedSeal(size: 56).frame(maxWidth: .infinity).padding(.top, LayoutConstants.spaceXL)
        }
    }

    // MARK: A job

    private func row(_ quest: Quest) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
            picture(quest)
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                name(quest.dayName(language))
                Text(quest.dayTask(language))
                    .font(language.textFont)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .fixedSize(horizontal: false, vertical: true)
                pay(gold: quest.rewardGold, xp: quest.rewardXp, gems: quest.rewardGems ?? 0)
                if quest.canClaim {
                    QuestRibbon(text: language("Claim", "Забрать"), language: language) { claim(quest) }
                        .disabled(vm.claimingQuestId == quest.id)
                } else if !quest.rewardClaimed {
                    QuestBar(have: min(quest.progress, quest.target), need: quest.target, language: language)
                    if let route = quest.dayRoute { way(quest, to: route) }
                }
            }
            .opacity(quest.rewardClaimed ? 0.62 : 1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, LayoutConstants.spaceMS)
        .overlay(alignment: .top) { LoreRule() }
        .accessibilityElement(children: .contain)
    }

    private func name(_ text: String) -> some View {
        Text(text)
            .font(language.rowFont)
            .foregroundStyle(DarkFantasyTheme.parchmentInk)
            .fixedSize(horizontal: false, vertical: true)
    }

    private static let side: CGFloat = 72

    private func picture(_ quest: Quest) -> some View {
        Color.clear
            .frame(width: Self.side, height: Self.side)
            // The subject stands near the banner's right end.
            .overlay(alignment: .trailing) {
                if let art = quest.bannerArt {
                    Image(decorative: art).resizable().interpolation(.high).scaledToFill()
                        .frame(height: Self.side)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .background(DarkFantasyTheme.loreInkSoft)
            .clipped()
            .overlay(Rectangle().stroke(DarkFantasyTheme.loreInkSoft, lineWidth: 2))
            .overlay(alignment: .bottomTrailing) {
                if quest.rewardClaimed {
                    Image("slot-seal-claimed")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 46, height: 46)
                        .rotationEffect(.degrees(-12))
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.45), radius: 2, y: 2)
                        .offset(x: 10, y: 10)
                        .accessibilityLabel(language("Claimed", "Забрано"))
                }
            }
            .accessibilityHidden(!quest.rewardClaimed)
    }

    private func pay(gold: Int, xp: Int, gems: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            if gold > 0 { sum("icon-gold", gold, language("gold", "золото")) }
            if xp > 0, earnsXp { sum("icon-xp", xp, language("XP", "опыт")) }
            if gems > 0 { sum("icon-gems", gems, language("gems", "камни")) }
        }
    }

    private func sum(_ icon: String, _ amount: Int, _ word: String) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon).resizable().scaledToFit().frame(width: 20, height: 20)
            Text("\(amount)")
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(amount) \(word)")
    }

    private func way(_ quest: Quest, to route: AppRoute) -> some View {
        Button {
            guard !book.isHeld else { return }
            HapticManager.light()
            SFXManager.shared.play(.uiTap)
            appState.goToDayQuest(route)
        } label: {
            Text(quest.dayWay(language))
                .font(language.rowFont)
                .foregroundStyle(DarkFantasyTheme.loreRubric)
                .underline()
                .frame(minHeight: LayoutConstants.touchMin, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func claim(_ quest: Quest) {
        guard !book.isHeld else { return }
        HapticManager.success()
        SFXManager.shared.play(.waxStamp)
        Task { await vm.claimQuest(quest) }
    }

    // MARK: The chest

    private var chest: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
            Image(decorative: "rush2-chest-gold-closed")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: Self.side + LayoutConstants.spaceSM, height: Self.side + LayoutConstants.spaceSM)
                .overlay {
                    // Emptied: waxed shut, as the board left it.
                    if vm.bonusClaimedToday {
                        Image("lore-seal").resizable().scaledToFit().frame(width: 34, height: 34).offset(y: 8)
                    }
                }
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                name(language("The Day's Chest", "Сундук дня"))
                if vm.bonusClaimedToday {
                    note(language("Emptied and sealed till the next quests.", "Пуст и запечатан до новых дел."))
                } else {
                    pay(gold: vm.bonusReward.gold, xp: vm.bonusReward.xp, gems: vm.bonusReward.gems)
                    if vm.canClaimBonus {
                        QuestRibbon(text: language("Open", "Открыть"), language: language) {
                            guard !book.isHeld else { return }
                            HapticManager.success()
                            Task { await vm.claimBonus() }
                        }
                        .disabled(vm.isClaimingBonus)
                    } else {
                        note(language("Opens when all are claimed: \(vm.claimedCount) of \(vm.quests.count)",
                                      "Откроется, когда заберёшь всё: \(vm.claimedCount) из \(vm.quests.count)"))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, LayoutConstants.spaceMS)
        .overlay(alignment: .top) { LoreRule() }
        .accessibilityElement(children: .contain)
    }
}

/// A red ribbon to pull: something is given for it.
private struct QuestRibbon: View {
    let text: String
    let language: GameLanguage
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(language.rowFont)
                .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 1, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.leading, 22)
                .padding(.trailing, 40)
                .frame(minHeight: 48)
                .background {
                    Image("lore-ribbon-0").resizable()
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 3, y: 3)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The words of a job and the way to it

extension Quest {
    /// The server writes them in English only (`daily-quest-meta.ts`).
    private var russian: (name: String, task: String)? {
        switch type {
        case "pvp_wins":          ("Воин", "Победы на арене: \(target)")
        case "dungeons_complete": ("Подземный гость", "Пройти подземелий: \(target)")
        case "gold_spent":        ("Транжира", "Потратить золота: \(target)")
        case "item_upgrade":      ("Кузнец", "Улучшить вещей: \(target)")
        case "consumable_use":    ("Алхимик", "Выпить или потратить припасов: \(target)")
        case "shell_game_play":   ("Скорлупки", "Сыграть в скорлупки, раз: \(target)")
        case "gold_mine_collect": ("Старатель", "Забрать золото из шахты, раз: \(target)")
        default: nil
        }
    }

    func dayName(_ language: GameLanguage) -> String { language(title, russian?.name ?? title) }
    func dayTask(_ language: GameLanguage) -> String { language(description, russian?.task ?? description) }

    var dayRoute: AppRoute? {
        switch type {
        case "pvp_wins": .arena
        case "dungeons_complete": .dungeonMap
        case "gold_spent": .shop
        case "consumable_use", "item_upgrade": .hero
        // The store build ships without the Shell Game; the server stops issuing this quest
        // too (backend lib/game/gambling.ts).
        case "shell_game_play": AppConstants.gamblingMinigamesEnabled ? .shellGame : nil
        case "gold_mine_collect": .goldMine
        default: nil
        }
    }

    func dayWay(_ language: GameLanguage) -> String {
        switch type {
        case "pvp_wins": language("To the Arena", "На арену")
        case "dungeons_complete": language("To the Dungeons", "К подземельям")
        case "gold_spent": language("To the Shop", "В лавку")
        case "consumable_use", "item_upgrade": language("To the Hero", "К герою")
        case "shell_game_play": language("To the Tavern", "В таверну")
        case "gold_mine_collect": language("To the Mine", "В шахту")
        default: language("Go", "Идти")
        }
    }
}

extension AppState {
    /// Back from there leads to the book again; from the dungeons, to the city, as from the hub.
    func goToDayQuest(_ route: AppRoute) {
        switch route {
        case .shop:
            shopInitialTab = 0
            mainPath.append(route)
        case .hero:
            openHero()
        case .dungeonMap:
            var path = NavigationPath()
            path.append(AppRoute.dungeonMap)
            mainPath = path
        default:
            mainPath.append(route)
        }
    }
}

// MARK: - What is new in the Library

/// How many pages the hero has not read, for the Library's circle: the Book's and the quest
/// book's. Both keep what was read on the device; the Book itself comes from the site once.
@MainActor @Observable
final class LibraryNews {
    static let shared = LibraryNews()

    private(set) var pages = 0
    /// The level each written page of the shelves opens at.
    @ObservationIgnored private var levels: [String: Int] = [:]

    func load(for hero: Character?, language: GameLanguage) async {
        count(for: hero)
        // Before the first visit nothing is news: no need to ask for the Book.
        guard levels.isEmpty, LoreRead.all != nil, let book = try? await LoreBookSource.load(language) else { return }
        let bound = Set(LoreVolume.volumes.flatMap(\.sections))
        for entry in book.entries where entry.isWritten && bound.contains(entry.cat) {
            if let id = entry.id { levels[id] = entry.level }
        }
        guard !Task.isCancelled else { return }
        count(for: hero)
    }

    func count(for hero: Character?) {
        guard let hero else {
            pages = 0
            return
        }
        var sum = 0
        if let read = LoreRead.all {
            let known = LoreKnown.all
            sum = levels.filter { (hero.level >= $0.value || known.contains($0.key)) && !read.contains($0.key) }.count
        }
        let quests = QuestBookModel()
        quests.take(story: StoryStore.shared.story(of: hero), door: FaceDoorStore.shared.stage(of: hero), hero: hero)
        sum += quests.news
        if pages != sum { pages = sum }
    }
}
