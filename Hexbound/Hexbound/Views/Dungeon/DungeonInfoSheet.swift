import SwiftUI

/// The dungeon's page: a low banner of its living land with everything about the
/// place in one group, then the bosses as cards, two in a row (`BossLairCard`). A tap
/// opens the lair over the page (`BossLair`): his room, his line, what he pays and drops. The story is in the Library: the Book in the banner's
/// corner opens the dungeon's page (Art, 2026-12-27; it was a Lore tab here).
/// Opens from the map card, the trail and the room.
struct DungeonInfoSheet: View {

    let dungeon: DungeonInfo
    var defeatedCount: Int = 0
    /// On a free lap: who is slain, as places 1…10. The others all wait.
    var slainPlaces: Set<Int>? = nil
    /// Optional enter callback. When non-nil the sticky "ENTER DUNGEON" CTA is shown.
    var onEnter: (() -> Void)? = nil
    /// The boss (1…10) whose lair is open from the start (`DuelPreviewView`).
    var opensLair: Int? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    // MARK: - Derived

    private var currentStamina: Int { appState.currentCharacter?.currentStamina ?? 0 }
    private var themeColor: Color { dungeon.themeColor }
    private var totalBosses: Int { dungeon.totalBosses }
    /// The item whose card is open.
    @State private var openLoot: LootPreview?
    /// The boss whose lair is open over the page.
    @State private var openLair: BossInfo?
    @State private var bookLink: LoreLink?

    // MARK: - Body

    var body: some View {
        ZStack {
            DarkFantasyTheme.livingDark
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    header
                    cards
                    Spacer(minLength: onEnter != nil ? 120 : LayoutConstants.spaceLG)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .safeAreaInset(edge: .bottom) {
            if onEnter != nil { enterCTA }
        }
        .overlay {
            if let openLair {
                lairPage(openLair).transition(.opacity)
            }
        }
        // Over an open lair a pull down must not throw away the whole sheet: the cross closes it.
        .interactiveDismissDisabled(openLair != nil)
        .overlay {
            if let openLoot {
                LootPreviewSheet(loot: openLoot, boss: holder(of: openLoot)) {
                    withAnimation(MotionConstants.snappy) { self.openLoot = nil }
                }
                .transition(.opacity)
            }
        }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id).environment(appState)
        }
        // A seal in the Book has taken the hero elsewhere: no page over the new place.
        .onChange(of: appState.loreTravels) { dismiss() }
        .onAppear { if let opensLair { openLair = dungeon.bosses.first { $0.id == opensLair } } }
        // The bosses' rooms are in the dungeon's pack.
        .task { LivingPacks.shared.fetch(dungeon.id, isUrgent: true) }
        // The verdicts compare with what the hero wears.
        .task {
            if appState.cachedInventory == nil {
                _ = await InventoryService(appState: appState).loadInventory()
            }
        }
    }

    // MARK: - Header

    /// The land of the living dungeon, from edge to edge (`scripts/dungeon_banners.py`).
    private var banner: String? {
        let land = "dungeon-banner-" + dungeon.id.replacingOccurrences(of: "_", with: "-")
        if UIImage(named: land) != nil { return land }
        // A dungeon without a living world yet.
        return BossPit.asset(for: dungeon.id) ?? DungeonTrailConfig.config(for: dungeon.id)?.background
    }

    private var header: some View {
        Color.clear
            .frame(height: Self.bannerHeight)
            .frame(maxWidth: .infinity)
            .overlay {
                if let banner {
                    Image(decorative: banner)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                } else {
                    themeColor.opacity(0.25)
                }
            }
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.3), location: 0),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.25),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.35),
                    .init(color: DarkFantasyTheme.livingDark, location: 0.98),
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(dungeon.name.tr)
                        .font(DarkFantasyTheme.worldName)
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
                        DungeonToken(art: "duel-shield", value: "\(dungeon.minLevel)–\(dungeon.maxLevel)",
                                     caption: tr("Level", "Уровень"), isLong: true)
                        DungeonToken(art: "icon-stamina", value: "\(dungeon.energyCost)", caption: tr("Stamina", "Выносливость"),
                                     valueTint: currentStamina < dungeon.energyCost
                                         ? DarkFantasyTheme.textDanger : DarkFantasyTheme.worldInk)
                        lootToken
                    }
                    DungeonHeads(bosses: dungeon.bosses, state: state(of:),
                                 // Only a free lap sends the places: all ten have fallen before.
                                 isBeaten: { slainPlaces != nil || state(of: $0) == .defeated }, onPick: visit)
                }
                .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
                .shadow(color: DarkFantasyTheme.livingDark, radius: 8)
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceSM)
            }
            .overlay(alignment: .topLeading) {
                WorldBookLink(volume: Self.trialsVolume, isCompact: true, action: openDungeonPage)
                    // Clear of the sheet's round corner.
                    .padding(.leading, LayoutConstants.screenPadding)
                    // Level with the cross in the other corner.
                    .padding(.top, LayoutConstants.spaceSM)
                    .accessibilityLabel(Text("\(dungeon.name) in the Book"))
                    .accessibilityHint("Opens this place in the Library")
            }
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: {
                    GameGlyph("xmark")
                }
                .buttonStyle(.closeButton)
                .padding(LayoutConstants.spaceMD)
                .accessibilityLabel("Close dungeon info")
            }
    }

    /// How many things here beat what is worn; a tap opens the first boss who keeps one.
    /// The chest stands without a number until the drops and the bag are known.
    @ViewBuilder
    private var lootToken: some View {
        let judge = LootJudge(appState)
        let better = judge.map { judge in
            dungeon.bosses.flatMap(\.trophies).filter { judge.fit(of: $0).isUpgrade }.count
        }
        let keeper = judge.flatMap { judge in
            dungeon.bosses.first { $0.trophies.contains { judge.fit(of: $0).isUpgrade } }
        }
        let token = DungeonToken(
            art: "rush2-chest-iron-closed", value: better.map { "\($0)" } ?? "",
            caption: better == 1 ? tr("Upgrade", "Улучшение") : tr("Upgrades", "Улучшения"),
            captionTint: keeper == nil ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.worldCleared,
            mark: keeper == nil ? nil : .better
        )
        if let keeper {
            Button { visit(keeper) } label: { token.contentShape(Rectangle()) }
                .buttonStyle(ItemSlotPressStyle())
                .accessibilityLabel(Text(better == 1 ? "1 item here beats what you wear"
                                                     : tr("\(better ?? 0) items here beat what you wear", "Вещей лучше твоих здесь: \(better ?? 0)")))
                .accessibilityHint("Opens the lair of \(keeper.name)")
        } else {
            token
        }
    }

    // MARK: - Bosses

    /// Everyone inside, two in a row (Art, 2026-12-27). A tap opens the whole lair.
    private var cards: some View {
        let judge = LootJudge(appState)
        let nextId = dungeon.bosses.first { state(of: $0) == .current }?.id
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceMS), count: 2),
                         spacing: LayoutConstants.spaceMS) {
            ForEach(dungeon.bosses) { boss in
                Button { visit(boss) } label: {
                    BossLairCard(boss: boss, dungeonId: dungeon.id, state: state(of: boss),
                                 isNext: boss.id == nextId) {
                        cardLoot(of: boss, judge: judge)
                    }
                }
                .buttonStyle(ItemSlotPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(spokenCard(boss)))
                .accessibilityHint("Opens his lair")
                .accessibilityAddTraits(.isButton)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceMS)
    }

    /// What he keeps, in one line at the card's foot: his own things, or the chance of any gear.
    /// Before the server's list has come (or with no network): what he pays, never an empty foot
    /// (Art, 2026-12-29).
    @ViewBuilder
    private func cardLoot(of boss: BossInfo, judge: LootJudge?) -> some View {
        let own = Array(boss.trophies.prefix(2))
        HStack(spacing: own.count > 1 ? LayoutConstants.spaceMD : LayoutConstants.spaceSM) {
            ForEach(own) { loot in
                LootSlot(loot: loot, side: 46)
                    .overlay(alignment: .topTrailing) {
                        if judge?.fit(of: loot).isUpgrade == true {
                            ItemSlotMark(kind: .better, size: 20).offset(x: 8, y: -2)
                        }
                    }
                    // Two things: each carries its own chance on the lower edge of its square.
                    .overlay(alignment: .bottom) {
                        if own.count > 1, let chance = loot.chanceText {
                            Text(chance)
                                .font(DarkFantasyTheme.itemCardLabel)
                                .foregroundStyle(DarkFantasyTheme.goldBright)
                                .fixedSize()
                                .shadow(color: DarkFantasyTheme.livingDark, radius: 1)
                                .shadow(color: DarkFantasyTheme.livingDark, radius: 2, y: 1)
                                .offset(y: LayoutConstants.spaceXS)
                        }
                    }
            }
            if own.isEmpty, boss.randomGear != nil {
                Image(decorative: "rush2-chest-iron-closed")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 42, height: 42)
            }
            if own.isEmpty, boss.randomGear == nil {
                ForEach(boss.loot) { pay in
                    HStack(spacing: LayoutConstants.spaceXS) {
                        if let key = pay.resolvedImageKey {
                            Image(decorative: key)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 26, height: 26)
                        }
                        Text(pay.detail)
                            .font(DarkFantasyTheme.itemCardLabel)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .fixedSize()
                    }
                }
            }
            if own.count < 2, let chance = (own.first ?? boss.randomGear)?.chanceText {
                Text(chance)
                    .font(DarkFantasyTheme.dungeonChance)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
    }

    private func spokenCard(_ boss: BossInfo) -> String {
        let own = boss.trophies.map { [$0.name, $0.chanceText].compactMap { $0 }.joined(separator: " ") }
        return ([boss.name, tr("level \(boss.level)", "уровень \(boss.level)")] + (state(of: boss) == .defeated ? ["slain"] : []) + own)
            .joined(separator: ", ")
    }

    private func visit(_ boss: BossInfo) {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        withAnimation(MotionConstants.snappy) { openLair = boss }
    }

    /// The lair over the page, a true modal: nothing of the page shows or answers under it.
    private func lairPage(_ boss: BossInfo) -> some View {
        ZStack(alignment: .topTrailing) {
            DarkFantasyTheme.livingDark
                .ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                BossLair(boss: boss, dungeonId: dungeon.id, state: state(of: boss),
                         isKeeper: boss.id == totalBosses, onBook: { openBook(boss) }) {
                    spoils(of: boss)
                }
            }
            .ignoresSafeArea(edges: .top)
            Button {
                withAnimation(MotionConstants.snappy) { openLair = nil }
            } label: {
                GameGlyph("xmark")
            }
            .buttonStyle(.closeButton)
            .padding(LayoutConstants.spaceMD)
            .accessibilityLabel("Close the lair")
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { openLair = nil }
    }

    private func state(of boss: BossInfo) -> BossState {
        if let slainPlaces { return slainPlaces.contains(boss.id) ? .defeated : .current }
        return boss.id <= defeatedCount ? .defeated : boss.id == defeatedCount + 1 ? .current : .locked
    }

    private func holder(of loot: LootPreview) -> BossInfo? {
        dungeon.bosses.first { $0.loot.contains(loot) }
    }

    /// The dungeon's own page in the Book: open to whoever asks here, as from its card on the map.
    private func openDungeonPage() {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        let entry = LorePlace.dungeon(dungeon.id).entryId
        LoreKnown.learn(entry)
        bookLink = LoreLink(id: entry)
    }

    private func openBook(_ boss: BossInfo) {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        bookLink = boss.askBook(in: dungeon)
    }

    /// His own things by name, then what every win pays.
    private func spoils(of boss: BossInfo) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForEach(boss.trophies) { trophyRow($0) }
            if let nest = boss.nest { nestRow(nest) }
            if let held = boss.finger { fingerRow(held) }
            HStack(spacing: LayoutConstants.spaceSM) {
                payout(icon: "icon-gold", text: LootPreview.bossGold(boss), spoken: "gold")
                Spacer(minLength: 0)
                payout(icon: "icon-xp", text: LootPreview.bossXP(boss) + tr(" XP", " опыта"), spoken: "")
                Spacer(minLength: 0)
                if let gear = boss.randomGear {
                    Button { open(gear) } label: {
                        payout(icon: "rush2-chest-iron-closed", text: tr("\(gear.chanceText ?? "") any gear", "\(gear.chanceText ?? "") любая вещь"), spoken: "")
                            .frame(minHeight: LayoutConstants.touchMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ItemSlotPressStyle())
                    .accessibilityHint("Shows what it is")
                }
            }
        }
    }

    private func open(_ loot: LootPreview) {
        HapticManager.light()
        withAnimation(MotionConstants.snappy) { openLoot = loot }
    }

    private func payout(icon: String, text: String, spoken: String) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(text)
                .font(DarkFantasyTheme.itemCardValue)
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(text) \(spoken)"))
    }

    /// The thing he keeps: the shop's square with its mark against what is worn, its
    /// name, the verdict, the chance. The rest is on the card a tap opens.
    private func trophyRow(_ loot: LootPreview) -> some View {
        let fit = LootJudge(appState)?.fit(of: loot)
        return Button { open(loot) } label: {
            HStack(spacing: LayoutConstants.spaceMD) {
                LootSlot(loot: loot, side: Self.tileSide)
                    .overlay(alignment: .topTrailing) {
                        if let fit {
                            ItemSlotMark(kind: fit.mark, size: Self.tileSide * 0.34)
                                .offset(x: 5, y: -5)
                        }
                    }
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(loot.name.tr)
                        .font(DarkFantasyTheme.itemCardNameLong)
                        .foregroundStyle(DarkFantasyTheme.itemCardTint(for: loot.rarity))
                        .lineLimit(2)
                    Text(fit?.short ?? loot.kindLine ?? "")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(fit?.isUpgrade == true ? DarkFantasyTheme.textStatusGood : DarkFantasyTheme.textSecondary)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(loot.chanceText ?? "")
                    .font(DarkFantasyTheme.itemCardName)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(ItemSlotPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text([loot.name, loot.chanceText, loot.kindLine, fit?.short]
            .compactMap { $0 }.joined(separator: ", ")))
        .accessibilityHint("Shows the item")
        .accessibilityAddTraits(.isButton)
    }

    /// The nest for the dice he leaves once: whose death it remembers and the chance of it.
    private func nestRow(_ nest: BossNest) -> some View {
        HStack(spacing: LayoutConstants.spaceMD) {
            DiceNestImage(key: nest.key, side: Self.tileSide)
                .shadow(color: nest.itemRarity.color.opacity(0.45), radius: Self.tileSide / 8)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(nest.name.tr)
                    .font(DarkFantasyTheme.itemCardNameLong)
                    .foregroundStyle(DarkFantasyTheme.itemCardTint(for: nest.itemRarity))
                Text(tr("Dice nest, drops once", "Гнездо для костей, падает один раз"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(nest.lore)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text("\(nest.chance)%")
                .font(DarkFantasyTheme.itemCardName)
                .foregroundStyle(DarkFantasyTheme.goldBright)
        }
        .accessibilityElement(children: .combine)
    }

    /// The finger of the Right Hand he holds: what it is for and how surely it comes.
    private func fingerRow(_ held: FingerHolder) -> some View {
        HStack(spacing: LayoutConstants.spaceMD) {
            HandFingerImage(finger: held.finger, side: Self.tileSide)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(held.finger.title)
                    .font(DarkFantasyTheme.itemCardNameLong)
                    .foregroundStyle(DarkFantasyTheme.itemCardTint(for: .legendary))
                Text(tr("Five open the Dragon's Lair", "Пять открывают Логово дракона"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(held.terms)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Enter CTA (sticky bottom)

    private var enterCTA: some View {
        Button {
            HapticManager.medium()
            dismiss()
            onEnter?()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("Enter Dungeon", "Войти в подземелье"))
                HStack(spacing: LayoutConstants.space2XS) {
                    Image("icon-stamina")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                    Text("\(dungeon.energyCost)")
                }
                .opacity(currentStamina >= dungeon.energyCost ? 1 : 0.6)
            }
        }
        .buttonStyle(.primary)
        .accessibilityLabel(Text("Enter dungeon, costs \(dungeon.energyCost) stamina"))
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.vertical, LayoutConstants.spaceMS)
        .background(
            LinearGradient(
                colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.95)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private static let bannerHeight: CGFloat = 248
    /// Trials and their keepers stand in the fifth volume (`LoreVolume.volumes`).
    private static let trialsVolume = 4
    private static let tileSide: CGFloat = 84
}

private extension LootFit {
    /// The stud on the item's square.
    var mark: ItemSlotMark.Kind {
        switch self {
        case .foreign: return .locked
        case .later(_, let isUpgrade): return isUpgrade ? .better : .worse
        case .upgrade: return .better
        case .weaker: return .worse
        }
    }
}

// MARK: - Facts as things

/// One fact of the dungeon as a thing with its number painted over it, not a line of
/// words (Art, 2026-12-27: "show the level, the energy and the rest in a cooler way").
private struct DungeonToken: View {
    let art: String
    let value: String
    let caption: String
    var valueTint = DarkFantasyTheme.worldInk
    var captionTint = DarkFantasyTheme.worldInkClosed
    /// "10–20" has to stay inside its shield.
    var isLong = false
    var mark: ItemSlotMark.Kind?

    private static let side: CGFloat = 56
    private static let width: CGFloat = 92

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Image(decorative: art)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: Self.side, height: Self.side)
                .overlay {
                    Text(value)
                        .font(isLong ? DarkFantasyTheme.itemCardLabel : DarkFantasyTheme.dungeonChance)
                        .foregroundStyle(valueTint)
                        .lineLimit(1)
                        .fixedSize()
                        .shadow(color: DarkFantasyTheme.livingDark, radius: 1)
                        .shadow(color: DarkFantasyTheme.livingDark, radius: 2, y: 1)
                }
                .overlay(alignment: .topTrailing) {
                    if let mark {
                        ItemSlotMark(kind: mark, size: 24).offset(x: 10, y: -2)
                    }
                }
            Text(caption)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(captionTint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: Self.width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(caption) \(value)"))
    }
}

/// Everyone who waits inside, on one chain: a check on the beaten, the slain grey, the
/// next one big in gold, those behind him still in the dark. The chain is red-hot as far
/// as the hero has come. A tap opens that boss's lair.
private struct DungeonHeads: View {
    let bosses: [BossInfo]
    let state: (BossInfo) -> BossState
    /// Now or on a lap before.
    let isBeaten: (BossInfo) -> Bool
    let onPick: (BossInfo) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The checks land head by head when the page opens.
    @State private var isStruck = false

    private static let head: CGFloat = 32
    private static let nextHead: CGFloat = 40
    private static let row: CGFloat = 44

    /// On a free lap several wait at once: only the first is next.
    private var nextId: Int? { bosses.first { state($0) == .current }?.id }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(bosses) { boss in
                Button { onPick(boss) } label: {
                    face(boss)
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.row)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(boss.name), \(spoken(boss))"))
                .accessibilityHint("Opens his lair")
            }
        }
        .background { chain }
        .onAppear { isStruck = true }
    }

    private var chain: some View {
        HStack(spacing: 0) {
            ForEach(bosses) { boss in
                Color.clear
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .trailing) {
                        if boss.id != bosses.last?.id {
                            Image(decorative: state(boss) == .defeated ? "world-chain-hot" : "world-chain")
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 18)
                                // Half of the link lies in the next one's place.
                                .offset(x: 9)
                        }
                    }
            }
        }
        .accessibilityHidden(true)
    }

    private func face(_ boss: BossInfo) -> some View {
        let state = self.state(boss)
        let isNext = boss.id == nextId
        let side = isNext ? Self.nextHead : Self.head
        return BossArtImage(boss: boss, kind: .portrait, style: BossArtStyle(state), contentMode: .fill)
            // Close to the face: a whole bust is a smudge at this size.
            .frame(width: side * 1.35, height: side * 1.35, alignment: .top)
            .frame(width: side, height: side, alignment: .top)
            .background(DarkFantasyTheme.worldSocket)
            .clipShape(Circle())
            .overlay {
                Circle().strokeBorder(isNext ? DarkFantasyTheme.worldLine : DarkFantasyTheme.worldSocketRim, lineWidth: 2)
            }
            .shadow(color: isNext ? DarkFantasyTheme.worldLine.opacity(0.8) : .clear, radius: 6)
            .overlay(alignment: .bottomTrailing) {
                if isBeaten(boss) {
                    BeatenCheck()
                        .opacity(isStruck ? 1 : 0)
                        .offset(x: isStruck ? 3 : 9, y: isStruck ? 4 : -2)
                        .animation(reduceMotion ? nil : MotionConstants.snappy.delay(0.3 + Double(boss.id) * MotionConstants.cardStagger),
                                   value: isStruck)
                }
            }
    }

    private func spoken(_ boss: BossInfo) -> String {
        switch state(boss) {
        case .defeated: "slain"
        case .current: isBeaten(boss) ? tr("beaten before, stands again", "уже бит, стоит снова") : tr("waits for you", "ждёт тебя")
        case .locked: tr("not reached yet", "пока не дойти")
        }
    }
}

// MARK: - Loot slot

/// A drop on the painted item slot: leather bed, its rarity's frame.
struct LootSlot: View {
    let loot: LootPreview
    let side: CGFloat

    var body: some View {
        ZStack {
            Image("slot-bed")
                .resizable()
                .interpolation(.high)
            if let key = loot.resolvedImageKey, UIImage(named: key) != nil {
                Image(key)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(side * 0.15)
            } else {
                GameGlyph(loot.icon)
                    .font(DarkFantasyTheme.iconMedium)
                    .foregroundStyle(loot.rarity.color)
            }
            Image("slot-frame-\(loot.rarity.rawValue)")
                .resizable()
                .interpolation(.high)
        }
        .frame(width: side, height: side)
        .shadow(color: loot.rarity == .common ? .clear : loot.rarity.color.opacity(0.45), radius: side / 8)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
        .accessibilityHidden(true)
    }
}
