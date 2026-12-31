import SwiftUI

// The board when the day's notices are all paid (2026-12-28; Art of the "All Done!" screen with
// the sword it replaces: it showed nothing of what was done and led nowhere). The room's own board
// stays the screen: the day's notices hang on it under their seals, the chest on the shelf is
// waxed shut till the next ones, the day's haul stands under it and one plate leads on.
//
// Right after the chest is claimed the board plays it (`plays`): the seals come down one by one,
// the chest gives up its money into the wallet above, shuts and is waxed. Any other visit finds
// it as it was left. Everything is laid out in the painting's own points (`BoardLayout`).

// MARK: - The day

enum QuestDay {
    /// Quests change at midnight UTC, on the server.
    static func untilReset(from now: Date = .now) -> String {
        let left = 86_400 - Int(now.timeIntervalSince1970) % 86_400
        return "\(left / 3600)h \(left % 3600 / 60)m"
    }

    /// Under "Paid in Full", one a day.
    static func words(notices: Int, on day: Date = .now) -> String {
        var lines = [
            tr("The work is done. The gravedigger sends his thanks.", "Работа сделана. Могильщик передаёт спасибо."),
            tr("No one else needs help today. The ones who did are quiet now.", "Сегодня помощь больше никому не нужна. Те, кому была нужна, уже молчат.")
        ]
        if notices == 3 { lines.append(tr("All three settled up. One of them from the grave.", "Все трое расплатились. Один из могилы.")) }
        return lines[Int(day.timeIntervalSince1970) / 86_400 % lines.count]
    }
}

extension Quest {
    /// The painted scene of this kind of quest (`docs/08_prompts/QUEST_BANNERS_PROMPTS.md`);
    /// nil for a kind without one.
    var bannerArt: String? {
        switch type {
        case "pvp_wins":          return "quest-banner-pvp"
        case "dungeons_complete": return "quest-banner-dungeon"
        case "gold_spent":        return "quest-banner-shop"
        case "item_upgrade":      return "quest-banner-upgrade"
        case "consumable_use":    return "quest-banner-alchemy"
        case "shell_game_play":   return "quest-banner-shell"
        case "gold_mine_collect": return "quest-banner-mine"
        default:                  return nil
        }
    }

    /// What is written under a paid notice.
    fileprivate var epitaph: String? {
        switch type {
        case "pvp_wins":          return tr("They came for you. The sand is still being raked.", "Они пришли за тобой. Песок до сих пор ровняют.")
        case "dungeons_complete": return tr("Whatever lived down there has stopped.", "Что бы там внизу ни жило, оно перестало.")
        case "gold_spent":        return tr("The merchant counted it twice. Then he bit it.", "Торговец пересчитал дважды. Потом попробовал на зуб.")
        case "item_upgrade":      return tr("The smith burned his hand. He asks you not to mention it.", "Кузнец обжёг руку. Просит об этом не говорить.")
        case "consumable_use":    return tr("It tasted of something that once had a name.", "На вкус как что-то, у чего раньше было имя.")
        case "shell_game_play":   return tr("You watched the cup. Everyone watches the cup.", "Глаз с кружки не спускает никто. Ты тоже.")
        case "gold_mine_collect": return tr("The cart came back full. The last crew did not.", "Вагонетка вернулась полной. Прошлая бригада не вернулась.")
        default:                  return nil
        }
    }
}

// MARK: - Layout

/// Where the painted board lies on this screen. `bg-quest-board` is 765 × 1360 of its own points;
/// the board and the shelf are fitted between the words and the haul on every phone.
private struct BoardLayout {
    static let art = CGSize(width: 765, height: 1360)
    /// The board from rim to rim, and the shelf's edge.
    private static let boardWidth: CGFloat = 640
    private static let top: CGFloat = 440
    private static let bottom: CGFloat = 1060

    static let headerHeight = LayoutConstants.medallionSize + LayoutConstants.medallionShieldOverhang
    static let wordsHeight: CGFloat = 62
    static let haulHeight: CGFloat = 64

    let size: CGSize
    let insets: EdgeInsets
    /// Screen points in one point of the painting.
    let scale: CGFloat
    private let origin: CGPoint
    let headerTop: CGFloat
    let wordsTop: CGFloat
    let haulTop: CGFloat
    let buttonTop: CGFloat

    init(size: CGSize, insets: EdgeInsets) {
        self.size = size
        self.insets = insets
        headerTop = max(insets.top, LayoutConstants.spaceMD)
        buttonTop = size.height - max(insets.bottom, LayoutConstants.spaceSM) - LayoutConstants.buttonHeightLG
        haulTop = buttonTop - LayoutConstants.spaceSM - Self.haulHeight
        let headerBottom = headerTop + Self.headerHeight + LayoutConstants.spaceXS
        let room = haulTop - LayoutConstants.spaceXS - headerBottom - Self.wordsHeight
        let tall = Self.bottom - Self.top
        scale = max(0.1, min(size.width * 1.018 / Self.boardWidth, room / tall))
        // What is left over goes above and below the words.
        let spare = max(0, room - tall * scale)
        // On the smallest phone there is nothing over: the words come up beside the medallion's
        // plate, or their second line would stand on the board's beam.
        wordsTop = headerBottom + spare / 3 - max(0, LayoutConstants.spaceSM - spare / 3)
        origin = CGPoint(x: size.width / 2 - 382.5 * scale,
                         y: haulTop - LayoutConstants.spaceXS - spare / 3 - Self.bottom * scale)
    }

    func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: origin.x + x * scale, y: origin.y + y * scale)
    }

    func points(_ length: CGFloat) -> CGFloat { length * scale }

    /// Middles of the notices, for one, two or three of them.
    static func columns(_ count: Int) -> [CGFloat] {
        switch count {
        case ...1: return [382]
        case 2:    return [268, 497]
        default:   return [179, 382, 585]
        }
    }
}

// MARK: - The screen

struct QuestBoardDone: View {
    let quests: [Quest]
    let bonus: DailyBonusReward
    /// At the level cap XP goes nowhere and is not shown.
    let earnsXp: Bool
    /// The chest was claimed this moment.
    let plays: Bool
    /// The last seal is down, or the player has left before it.
    var onOver: () -> Void = {}
    /// Pictures only: what is already open.
    var preview: Preview?

    enum Preview: Equatable { case notice(Quest), chest }

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Chest { case shut, open }
    private struct Haul: Equatable { var gold = 0, xp = 0, gems = 0 }

    @State private var sealed = 0
    @State private var chest = Chest.shut
    @State private var isWaxed = false
    @State private var isSaid = false
    @State private var haul = Haul()
    @State private var isOver = false
    @State private var near: Quest?
    @State private var tip = false
    @State private var tipTask: Task<Void, Never>?
    @State private var rats: GateLife.Run?

    private static let chestAnchor = "quest-board-chest"
    /// More than the board holds are still counted in the haul.
    private var notices: [Quest] { Array(quests.prefix(3)) }

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let size = CGSize(width: geo.size.width + insets.leading + insets.trailing,
                              height: geo.size.height + insets.top + insets.bottom)
            let layout = BoardLayout(size: size, insets: insets)
            ZStack(alignment: .topLeading) {
                room(layout)
                header(layout)
                words(layout)
                board(layout)
                footer(layout)
                if let near { closeUp(near, layout) }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .offset(x: -insets.leading, y: -insets.top)
        }
        .background(DarkFantasyTheme.bgPrimary.ignoresSafeArea())
        .task { await play() }
        .task { await life() }
        .onDisappear {
            tipTask?.cancel()
            finish()
        }
    }

    // MARK: The room

    private func room(_ layout: BoardLayout) -> some View {
        let middle = layout.at(BoardLayout.art.width / 2, BoardLayout.art.height / 2)
        return ZStack {
            // A screen wider than the painting sees more of the same wall.
            Image(decorative: "bg-quest-board")
                .resizable()
                .scaledToFill()
                .frame(width: layout.size.width, height: layout.size.height)
                .clipped()
                .overlay(DarkFantasyTheme.bgPrimary.opacity(DarkFantasyTheme.opacityOpaque))
            Image(decorative: "bg-quest-board")
                .resizable()
                .interpolation(.high)
                .frame(width: layout.points(BoardLayout.art.width), height: layout.points(BoardLayout.art.height))
                .position(middle)
            // The old papers step back behind the day's own.
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .fill(DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityDense))
                .frame(width: layout.points(571), height: layout.points(383))
                .position(layout.at(382.5, 681))
            flame(layout, x: 87, y: 590, delay: 0)
            flame(layout, x: 160, y: 960, delay: 0.5)
            flame(layout, x: 289, y: 965, delay: 1.1)
            LinearGradient(stops: shade(layout), startPoint: .top, endPoint: .bottom)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func shade(_ layout: BoardLayout) -> [Gradient.Stop] {
        let base = DarkFantasyTheme.bgAbyss
        let height = layout.size.height
        let board = layout.at(0, 450).y / height
        let shelf = layout.at(0, 1035).y / height
        return [
            .init(color: base.opacity(0.9), location: 0),
            .init(color: base.opacity(0.62), location: board * 0.85),
            .init(color: base.opacity(0), location: board),
            .init(color: base.opacity(0), location: shelf),
            .init(color: base.opacity(0.85), location: min(1, shelf + 0.08)),
            .init(color: base, location: 1)
        ]
    }

    @ViewBuilder
    private func flame(_ layout: BoardLayout, x: CGFloat, y: CGFloat, delay: Double) -> some View {
        let side = layout.points(200)
        let light = Circle()
            .fill(RadialGradient(colors: [DarkFantasyTheme.btnOrangeBright.opacity(0.42), .clear],
                                 center: .center, startRadius: 0, endRadius: side / 2))
            .frame(width: side, height: side)
            .blendMode(.plusLighter)
        Group {
            if reduceMotion {
                light
            } else {
                light.phaseAnimator([0.6, 1.0, 0.72, 0.92]) { flame, strength in
                    flame.opacity(strength)
                } animation: { _ in .easeInOut(duration: 0.55 + delay * 0.2) }
            }
        }
        .position(layout.at(x, y))
    }

    // MARK: The hero and the words

    @ViewBuilder
    private func header(_ layout: BoardLayout) -> some View {
        if let hero = appState.currentCharacter {
            // The wallet of this screen: the chest pays into it.
            UnifiedHeroWidget(character: hero, context: .hero, place: appState.questsPlace) {
                SFXManager.shared.play(.uiTap)
                appState.leaveQuests()
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .frame(width: layout.size.width)
            .offset(y: layout.headerTop)
        }
    }

    private func words(_ layout: BoardLayout) -> some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text(tr("Paid in Full", "Уплачено сполна"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityAddTraits(.isHeader)
            Text(QuestDay.words(notices: quests.count))
                .font(DarkFantasyTheme.machineNoteFace)
                .foregroundStyle(DarkFantasyTheme.medallionParchment)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .multilineTextAlignment(.center)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .frame(width: layout.size.width, height: BoardLayout.wordsHeight)
        .opacity(isSaid ? 1 : 0)
        .offset(y: layout.wordsTop)
    }

    // MARK: The board

    private func board(_ layout: BoardLayout) -> some View {
        let columns = BoardLayout.columns(notices.count)
        let tilts: [Double] = notices.count == 1 ? [-1.5] : [-3, 1.5, 3]
        return ZStack(alignment: .topLeading) {
            ForEach(Array(notices.enumerated()), id: \.element.id) { index, quest in
                notice(quest, isSealed: index < sealed, layout)
                    .rotationEffect(.degrees(tilts[index]), anchor: .top)
                    .position(layout.at(columns[index], 638))
                rewards(of: quest, layout)
                    .opacity(index < sealed ? 1 : 0)
                    .position(layout.at(columns[index], 826))
            }

            TimelineView(.periodic(from: .now, by: 60)) { timeline in
                ForgedTag(text: tr("New notices in \(QuestDay.untilReset(from: timeline.date))", "Новые дела через \(QuestDay.untilReset(from: timeline.date))"),
                          icon: "icon-hourglass", ink: DarkFantasyTheme.goldBright, height: 32, iconSide: 28)
            }
            .position(layout.at(382.5, 469))

            GateRatLane(run: rats)
                .frame(width: layout.size.width)
                .position(x: layout.size.width / 2, y: layout.at(0, 1018).y - GateRatLane.rat.height / 2)

            chestOnShelf(layout)

            if tip {
                Text(tr("Emptied and sealed. It opens again with the next notices.", "Пуст и запечатан. Откроется с новыми делами."))
                    .font(DarkFantasyTheme.machineNoteFace)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LayoutConstants.spaceMS)
                    .padding(.vertical, LayoutConstants.spaceSM)
                    .frame(width: 230)
                    .background { IronTab() }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                    .position(x: layout.size.width - LayoutConstants.screenPadding - 115, y: layout.at(0, 818).y)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    private func notice(_ quest: Quest, isSealed: Bool, _ layout: BoardLayout) -> some View {
        let width = layout.points(184)
        return Button {
            guard isOver else { return }
            SFXManager.shared.play(.scrollUnfurl)
            HapticManager.selection()
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                tip = false
                near = quest
            }
        } label: {
            NoticePaper(quest: quest, width: width, titleSize: max(16, layout.points(32)))
                .overlay {
                    Image(decorative: "slot-seal-claimed")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: width * 0.54)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                        .rotationEffect(.degrees(-14))
                        // A slam, not a press: the seal comes down from above the paper.
                        .scaleEffect(isSealed ? 1 : 2.5)
                        .opacity(isSealed ? 1 : 0)
                        .position(x: width * 0.71, y: width * 0.64)
                }
        }
        .buttonStyle(NoticePressStyle())
        .keyframeAnimator(initialValue: 0.0, trigger: isSealed) { paper, angle in
            paper.rotationEffect(.degrees(angle), anchor: .top)
        } keyframes: { _ in
            LinearKeyframe(0, duration: 0.17)
            CubicKeyframe(reduceMotion || !plays ? 0 : 3, duration: 0.08)
            CubicKeyframe(reduceMotion || !plays ? 0 : -2, duration: 0.12)
            CubicKeyframe(0, duration: 0.14)
        }
        .accessibilityLabel("\(quest.title), claimed")
        .accessibilityHint("Shows the notice")
    }

    /// Glyph over number: three rewards stand in one row, and every notice has a tab of one height.
    private func rewards(of quest: Quest, _ layout: BoardLayout) -> some View {
        // As wide as its number: equal thirds pressed "1,100" against its neighbour on an iPhone SE.
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            ForEach(spoils(gold: quest.rewardGold, xp: quest.rewardXp, gems: quest.rewardGems ?? 0)) { spoil in
                VStack(spacing: 5) {
                    Image(decorative: spoil.icon)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                    Text(spoil.text)
                        .font(DarkFantasyTheme.itemSlotTab)
                        .foregroundStyle(spoil.ink)
                        .minimumScaleFactor(0.75)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
                        .inkLine(16 * DarkFantasyTheme.numeralCapHeight)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .frame(width: layout.points(184))
        .frame(height: 50)
        .background { IronTab() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(gold: quest.rewardGold, xp: quest.rewardXp, gems: quest.rewardGems ?? 0))
    }

    private func chestOnShelf(_ layout: BoardLayout) -> some View {
        let width = layout.points(197)
        return Button {
            guard isOver else { return }
            SFXManager.shared.play(.uiTap)
            HapticManager.selection()
            showTip()
        } label: {
            ZStack(alignment: .bottom) {
                Image(decorative: "rush2-chest-gold-closed")
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width: width)
                    .opacity(chest == .shut ? 1 : 0)
                Image(decorative: "rush2-chest-gold-open")
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width: width)
                    .opacity(chest == .open ? 1 : 0)
                Image(decorative: "lore-seal")
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width: width * 0.44)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 1)
                    .scaleEffect(isWaxed ? 1 : 2.4)
                    .opacity(isWaxed ? 1 : 0)
                    .offset(x: -width * 0.02, y: -width * 0.1)
            }
            .frame(width: width, height: width * 1.035, alignment: .bottom)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4, y: 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(NoticePressStyle())
        .flightAnchor(Self.chestAnchor)
        .position(x: layout.at(601, 0).x, y: layout.at(0, 1056).y - width * 1.035 / 2)
        .accessibilityLabel("Daily chest, emptied and sealed till the next notices")
    }

    // MARK: The haul and the way on

    private func footer(_ layout: BoardLayout) -> some View {
        let width = layout.size.width - LayoutConstants.screenPadding * 2
        return ZStack(alignment: .topLeading) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("Today's Haul", "Улов дня"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                ForEach(spoils(gold: haul.gold, xp: haul.xp, gems: haul.gems, all: true)) { spoil in
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image(decorative: spoil.icon)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                        Text(spoil.text)
                            .font(DarkFantasyTheme.numeral)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(spoil.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    // The numbers take their room first, the title shrinks.
                    .layoutPriority(1)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .frame(width: width, height: BoardLayout.haulHeight)
            .forgedPanel(small: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Today's haul: \(spoken(gold: haul.gold, xp: haul.xp, gems: haul.gems))")
            .offset(x: LayoutConstants.screenPadding, y: layout.haulTop)

            Button(tr("To the Arena", "На арену")) { appState.toTheArena() }
                .buttonStyle(.primary)
                .frame(width: width)
                .opacity(isSaid ? 1 : 0)
                .allowsHitTesting(isSaid)
                .accessibilityHidden(!isSaid)
                .offset(x: LayoutConstants.screenPadding, y: layout.buttonTop)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    // MARK: A notice up close

    /// A true modal: nothing but the notice can be touched until it is put back.
    private func closeUp(_ quest: Quest, _ layout: BoardLayout) -> some View {
        let room = layout.size.height - layout.insets.top - layout.insets.bottom - 150
        let width = min(316, layout.size.width - 60, room / NoticePaper.aspect)
        return ZStack {
            DarkFantasyTheme.bgAbyss.opacity(0.95)
            VStack(spacing: LayoutConstants.spaceMD) {
                NoticePaper(quest: quest, width: width, titleSize: 30, isWhole: true, line: quest.epitaph)
                    .overlay {
                        Image(decorative: "slot-seal-claimed")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: width * 0.32)
                            .rotationEffect(.degrees(-14))
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 3)
                            .position(x: width * 0.77, y: width * 0.78)
                    }
                    .rotationEffect(.degrees(-1))
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForEach(spoils(gold: quest.rewardGold, xp: quest.rewardXp, gems: quest.rewardGems ?? 0)) { spoil in
                        ForgedTag(text: spoil.text, icon: spoil.icon, ink: spoil.ink, height: 32)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(gold: quest.rewardGold, xp: quest.rewardXp, gems: quest.rewardGems ?? 0))
                Button(tr("Close", "Закрыть"), action: putBack)
                    .buttonStyle(.ghost)
                    .frame(width: 200)
            }
            .padding(.top, layout.insets.top)
            .padding(.bottom, layout.insets.bottom)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .contentShape(Rectangle())
        .onTapGesture(perform: putBack)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, putBack)
        .transition(.opacity)
        .zIndex(1)
    }

    private func putBack() {
        withAnimation(.easeIn(duration: MotionConstants.fast)) { near = nil }
    }

    private func showTip() {
        withAnimation(.easeOut(duration: MotionConstants.fast)) { tip = true }
        tipTask?.cancel()
        tipTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: MotionConstants.fast)) { tip = false }
        }
    }

    // MARK: Spoils

    private struct Spoil: Identifiable {
        let icon: String
        let amount: Int
        let ink: Color
        var id: String { icon }
        var text: String { amount.formatted(.number.locale(Locale(identifier: "en_US"))) }
    }

    /// `all`: a zero that is still counting up keeps its place.
    private func spoils(gold: Int, xp: Int, gems: Int, all: Bool = false) -> [Spoil] {
        var list: [Spoil] = []
        if gold > 0 || all { list.append(Spoil(icon: "icon-gold", amount: gold, ink: DarkFantasyTheme.goldBright)) }
        if xp > 0 || all, earnsXp { list.append(Spoil(icon: "icon-xp", amount: xp, ink: DarkFantasyTheme.xpRing)) }
        if gems > 0 || all { list.append(Spoil(icon: "icon-gems", amount: gems, ink: DarkFantasyTheme.cyan)) }
        return list
    }

    private func spoken(gold: Int, xp: Int, gems: Int) -> String {
        var parts: [String] = []
        if gold > 0 { parts.append(tr("\(gold) gold", "\(gold) золота")) }
        if xp > 0, earnsXp { parts.append(tr("\(xp) XP", "\(xp) опыта")) }
        if gems > 0 { parts.append(tr("\(gems) gems", "\(gems) \(ruPlural(gems, "камень", "камня", "камней"))")) }
        return parts.joined(separator: ", ")
    }

    private func count(_ quest: Quest) {
        haul.gold += quest.rewardGold
        haul.xp += quest.rewardXp
        haul.gems += quest.rewardGems ?? 0
    }

    private var wholeHaul: Haul {
        Haul(gold: quests.reduce(bonus.gold) { $0 + $1.rewardGold },
             xp: quests.reduce(bonus.xp) { $0 + $1.rewardXp },
             gems: quests.reduce(bonus.gems) { $0 + ($1.rewardGems ?? 0) })
    }

    // MARK: The clock

    private func play() async {
        guard !isOver else { return }
        guard plays, !reduceMotion else {
            if plays { payOut() }
            finish()
            switch preview {
            case .notice(let quest): near = quest
            case .chest: tip = true
            case nil: break
            }
            return
        }
        SFXManager.shared.preload([.stampSlam, .waxStamp, .chestOpen, .chestClose, .coinDrop, .coinsJingle])
        do {
            try await Task.sleep(for: .seconds(0.5))
            for (index, quest) in notices.enumerated() {
                withAnimation(.easeIn(duration: 0.17)) { sealed = index + 1 }
                try await Task.sleep(for: .seconds(0.17))
                // Never `.sealStamp`: that file is the victory trumpets.
                SFXManager.shared.play(.stampSlam)
                HapticManager.heavy()
                withAnimation(.easeOut(duration: MotionConstants.fast)) { count(quest) }
                try await Task.sleep(for: .seconds(0.13))
                SFXManager.shared.play(.waxStamp)
                try await Task.sleep(for: .seconds(0.27))
            }
            try await Task.sleep(for: .seconds(0.2))
            chest = .open
            SFXManager.shared.play(.chestOpen)
            withAnimation(.easeOut(duration: MotionConstants.normal)) { haul = wholeHaul }
            try await Task.sleep(for: .seconds(0.2))
            payOut()
            try await Task.sleep(for: .seconds(2.0))
            chest = .shut
            SFXManager.shared.play(.chestClose)
            try await Task.sleep(for: .seconds(0.3))
            withAnimation(.easeIn(duration: 0.17)) { isWaxed = true }
            try await Task.sleep(for: .seconds(0.17))
            SFXManager.shared.play(.stampSlam)
            HapticManager.heavy()
            try await Task.sleep(for: .seconds(0.13))
            SFXManager.shared.play(.waxStamp)
            try await Task.sleep(for: .seconds(0.25))
        } catch {
            // Left in the middle: `onDisappear` has put everything in its place.
            return
        }
        withAnimation(.easeOut(duration: MotionConstants.normal)) { finish() }
    }

    /// The chest's money goes to the wallet, its XP to the hero. Both are his already: the wallet
    /// was only holding the number back (`CurrencyFlightCenter.withhold`).
    private func payOut() {
        let flights = appState.currencyFlights
        flights.release()
        flights.gain(.gold, amount: bonus.gold, from: Self.chestAnchor)
        flights.gain(.gems, amount: bonus.gems, from: Self.chestAnchor)
        if earnsXp, bonus.xp > 0 {
            flights.carry([FlightSpoil(picture: Image(decorative: "icon-xp"), pieces: 3)], from: Self.chestAnchor)
        }
    }

    /// The board as it is left for the rest of the day.
    private func finish() {
        guard !isOver else { return }
        isOver = true
        sealed = notices.count
        chest = .shut
        isWaxed = true
        isSaid = true
        haul = wholeHaul
        appState.currencyFlights.release()
        onOver()
    }

    /// Now and then something runs along the shelf.
    private func life() async {
        guard !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 8...15)))
            guard !Task.isCancelled else { return }
            rats = GateLife.Run(start: .now, toRight: Bool.random(), pair: Int.random(in: 0..<3) == 0)
            try? await Task.sleep(for: .seconds(5))
            // The lane's clock runs only while somebody is on it.
            rats = nil
        }
    }
}

// MARK: - Pieces

/// The iron count tab stretched to any size, corners kept.
private struct IronTab: View {
    var body: some View {
        Image(decorative: "slot-tab-count")
            .resizable(capInsets: EdgeInsets(top: 9, leading: 10, bottom: 9, trailing: 10), resizingMode: .stretch)
            .interpolation(.high)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 2, y: 2)
    }
}

private struct NoticePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.08 : 0)
            .offset(y: configuration.isPressed ? 1 : 0)
    }
}

/// One notice: the nailed parchment, the quest's scene in its ruled window, the name under it.
/// `isWhole`: up close, with the task and what came of it.
private struct NoticePaper: View {
    /// `reward-bounty-notice`, 200 × 283 pt.
    static let aspect: CGFloat = 1.415

    let quest: Quest
    let width: CGFloat
    let titleSize: CGFloat
    var isWhole = false
    var line: String?

    var body: some View {
        let height = width * Self.aspect
        ZStack {
            Image(decorative: "reward-bounty-notice")
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 3)
            if let art = quest.bannerArt {
                let side = width * 0.7
                // The subject stands near the banner's right end.
                Color.clear
                    .frame(width: side, height: side * 0.975)
                    .overlay(alignment: .trailing) {
                        Image(decorative: art)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(height: side * 0.975)
                            .fixedSize(horizontal: true, vertical: false)
                            .offset(x: side * 0.15)
                    }
                    .clipped()
                    .saturation(0.8)
                    .position(x: width / 2, y: height * 0.397)
            }
            VStack(spacing: LayoutConstants.spaceXS) {
                Text(quest.title)
                    .font(Font.custom(DarkFantasyTheme.displayFace, size: titleSize))
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .lineLimit(isWhole ? 1 : 2)
                    .minimumScaleFactor(0.75)
                if isWhole {
                    Text(quest.description)
                        .font(DarkFantasyTheme.machineNoteFace)
                        .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    if let line {
                        Text(line)
                            .font(DarkFantasyTheme.machineNoteFace)
                            .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                    }
                }
            }
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.85)
            // Up close the lines are long: clear of the torn edge and the turned corner.
            .frame(width: width * (isWhole ? 0.76 : 0.84), height: height * 0.27)
            .position(x: width / 2, y: height * 0.81)
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
    }
}

// MARK: - The way in and out

extension AppState {
    /// Opens the day's quests and remembers where from, as `openHero(from:)` does.
    func openQuests(from place: HeroPlace = .city) {
        questsPlace = place
        mainPath.append(AppRoute.dailyQuests)
    }

    /// The Library, with nothing in hand.
    func openLibrary(from place: HeroPlace = .city) {
        questsPlace = place
        mainPath.append(AppRoute.library)
    }

    /// What the day's quests have to give right now. The chest counts only once the server has
    /// said whether it was taken.
    var dayRewards: Int {
        guard let quests = cachedTypedQuests, !quests.isEmpty else { return 0 }
        let isChestReady = cachedDailyBonusReward != nil && !cachedBonusClaimedToday && quests.allSatisfy(\.rewardClaimed)
        return quests.filter(\.canClaim).count + (isChestReady ? 1 : 0)
    }

    /// The medallion on the finished board.
    func leaveQuests() {
        guard !mainPath.isEmpty else { return }
        switch questsPlace {
        case .map, .fight: mainPath.removeLast(1)
        case .city: mainPath = NavigationPath()
        }
    }

    /// Back from the arena leads to the city, not to a board with nothing left on it.
    fileprivate func toTheArena() {
        var path = NavigationPath()
        path.append(AppRoute.arena)
        mainPath = path
    }
}
