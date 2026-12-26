import SwiftUI

/// The dungeon's page: its living land as the banner, then two tabs (Art,
/// 2026-12-24). Loot: a lair per boss (`BossLair`), his room with him in it, and
/// what he pays and drops (redone 2026-12-26). Lore: the place's story on parchment
/// and everyone who waits inside. Opens from the map card, the trail and the room.
struct DungeonInfoSheet: View {

    let dungeon: DungeonInfo
    var defeatedCount: Int = 0
    /// On a free lap: who is slain, as places 1…10. The others all wait.
    var slainPlaces: Set<Int>? = nil
    /// Optional enter callback. When non-nil the sticky "ENTER DUNGEON" CTA is shown.
    var onEnter: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    // MARK: - Derived

    private var currentStamina: Int { appState.currentCharacter?.currentStamina ?? 0 }
    private var themeColor: Color { dungeon.themeColor }
    private var totalBosses: Int { dungeon.totalBosses }
    /// The item whose card is open.
    @State private var openLoot: LootPreview?
    @State private var tab = 0
    @State private var bookLink: LoreLink?

    // MARK: - Body

    var body: some View {
        ZStack {
            DarkFantasyTheme.livingDark
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: LayoutConstants.spaceMD) {
                    header
                    TabSwitcher(tabs: ["LOOT", "LORE"], selectedIndex: $tab)
                        .padding(.horizontal, LayoutConstants.screenPadding)
                    if tab == 0 {
                        lootSection
                    } else {
                        Group {
                            loreSection
                            residents
                        }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                    }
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
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.5),
                    .init(color: DarkFantasyTheme.livingDark, location: 0.98),
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: LayoutConstants.space2XS) {
                    Text(dungeon.name)
                        .font(DarkFantasyTheme.bossNameHero)
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                    HStack(spacing: LayoutConstants.spaceMD) {
                        fact("Level", "\(dungeon.minLevel)–\(dungeon.maxLevel)")
                        fact("Energy", "\(dungeon.energyCost)")
                        fact("Slain", "\(slainCount) of \(totalBosses)")
                    }
                }
                .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
                .shadow(color: DarkFantasyTheme.livingDark, radius: 8)
                .padding(.horizontal, LayoutConstants.screenPadding)
            }
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.closeButton)
                .padding(LayoutConstants.spaceMD)
                .accessibilityLabel("Close dungeon info")
            }
    }

    private var slainCount: Int { dungeon.bosses.filter { state(of: $0) == .defeated }.count }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(label).foregroundStyle(DarkFantasyTheme.worldInkClosed)
            Text(value).foregroundStyle(DarkFantasyTheme.worldLine)
        }
        .font(DarkFantasyTheme.worldLevel)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Loot

    private var lootSection: some View {
        VStack(spacing: 0) {
            if let summary {
                Text(summary)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LayoutConstants.screenPadding)
            }
            // Ten painted lairs: only those near the screen are drawn.
            LazyVStack(spacing: 0) {
                ForEach(dungeon.bosses) { boss in
                    BossLair(boss: boss, dungeonId: dungeon.id, state: state(of: boss),
                             isKeeper: boss.id == totalBosses, onBook: { openBook(boss) }) {
                        spoils(of: boss)
                    }
                }
            }
        }
    }

    /// "4 items here beat what you wear." nil until the drops are known.
    private var summary: String? {
        let items = dungeon.bosses.flatMap(\.trophies)
        guard !items.isEmpty, let judge = LootJudge(appState) else { return nil }
        let better = items.filter { judge.fit(of: $0).isUpgrade }.count
        switch better {
        case 0: return "Nothing here beats what you wear."
        case 1: return "1 item here beats what you wear."
        default: return "\(better) items here beat what you wear."
        }
    }

    private func state(of boss: BossInfo) -> BossState {
        if let slainPlaces { return slainPlaces.contains(boss.id) ? .defeated : .current }
        return boss.id <= defeatedCount ? .defeated : boss.id == defeatedCount + 1 ? .current : .locked
    }

    private func bossLine(_ boss: BossInfo) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            BossMedallion(boss: boss, state: state(of: boss), size: 38)
            VStack(alignment: .leading, spacing: 0) {
                Text(boss.name)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text("Boss \(boss.id) · Level \(boss.level)")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func holder(of loot: LootPreview) -> BossInfo? {
        dungeon.bosses.first { $0.loot.contains(loot) }
    }

    /// His page in the Book. The dungeon's page and those of the bosses on the way
    /// open to whoever asks here, a keeper's stays under wax till the level.
    private func openBook(_ boss: BossInfo) {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        let entry = boss.bookEntry(in: dungeon.id)
        if entry == LorePlace.dungeon(dungeon.id).entryId || boss.id != totalBosses { LoreKnown.learn(entry) }
        bookLink = LoreLink(id: entry)
    }

    /// His own things by name, then what every win pays.
    private func spoils(of boss: BossInfo) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForEach(boss.trophies) { trophyRow($0) }
            HStack(spacing: LayoutConstants.spaceSM) {
                payout(icon: "icon-gold", text: LootPreview.bossGold(floor: boss.id), spoken: "gold")
                Spacer(minLength: 0)
                payout(icon: "icon-xp", text: LootPreview.bossXP(floor: boss.id) + " XP", spoken: "")
                Spacer(minLength: 0)
                if let gear = boss.randomGear {
                    Button { open(gear) } label: {
                        payout(icon: "rush2-chest-iron-closed", text: "\(gear.chanceText ?? "") any gear", spoken: "")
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
                    Text(loot.name)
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

    // MARK: - Lore

    private var loreSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                Text(WorldMap.lore[dungeon.id] ?? dungeon.description)
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.scrollParchmentInk)
                    .lineSpacing(4)
                Text(extendedLore)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.scrollParchmentInk)
                    .lineSpacing(4)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(LayoutConstants.spaceMD + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Image(decorative: "scroll-parchment")
                    .resizable(capInsets: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14), resizingMode: .stretch)
                    .interpolation(.high)
                    .dualShadow(glowColor: .clear, depth: .panel)
            }
        }
    }

    /// Everyone inside, in the order they are met.
    private var residents: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            StatGroupHeader("Who waits inside")
            ForEach(dungeon.bosses) { boss in
                VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                    bossLine(boss)
                    Text(BossPlace.of(dungeon.id, boss: boss.id)?.lore ?? boss.description)
                        .font(DarkFantasyTheme.tale)
                        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Enter CTA (sticky bottom)

    private var enterCTA: some View {
        Button {
            HapticManager.medium()
            dismiss()
            onEnter?()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("Enter Dungeon")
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
        .accessibilityLabel(Text("Enter dungeon, costs \(dungeon.energyCost) energy"))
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

    private static let bannerHeight: CGFloat = 360
    private static let tileSide: CGFloat = 84

    // MARK: - Extended Lore

    private var extendedLore: String {
        switch dungeon.id {
        case "training_camp":
            return "Generations of warriors have trained here, their sweat and blood seeping into the very stones. The arena's current master, Bragg Bonebreaker, tests all who seek to prove themselves worthy of entering the deeper dungeons. Only those who conquer all ten trials may advance to face the true horrors that await below."
        case "desecrated_catacombs":
            return "The catacombs were once a sacred burial ground for the noble houses of the old kingdom. When the Lich King Verath rose from death, he corrupted the sacred wards and turned the dead against the living. Now the tunnels writhe with restless spirits and undead horrors, all serving the will of their skeletal overlord."
        case "volcanic_forge":
            return "Long ago, the dwarven smiths of the Molten Clan built their greatest forge within the heart of an active volcano. When the mountain erupted, the forge absorbed the primal fire, creating a self-sustaining inferno. The creatures within have been tempered by millennia of heat, making them nearly indestructible. At its core, Pyrox the Eternal burns with the fury of creation itself."
        case "fungal_grotto":
            return "Swamp folk came down here for mushrooms and stayed for the quiet. Now they stand between the stalks with caps growing from their shoulders, and every one of them breathes in time with the rest. Mycora at the bottom does not hate you. She has simply run out of room, and you look like good soil."
        case "scorched_mines":
            return "The deeper the shaft went, the warmer the walls grew, and the company paid double for warm stone. On the last day a pick went through into something red, and the light came up faster than the lift. Magroth took the foreman's chair. The shifts were never called off, so the dead still clock in."
        case "frozen_abyss":
            return "Four thousand soldiers marched under the glacier with torches, drums and a month of bread. They meant to wait for the Hex to pass overhead. It never came looking. The cold did, and Iskarn counted them one by one as the drums stopped. On still nights the ice keeps the beat."
        case "realm_of_light":
            return "Pilgrims crossed the world to kneel here, and the light healed them, and went on healing them until nothing was left to heal. The monks learned to cast no shadow. What beats inside Lumenar, the Heart of the Ray, is the last piece of the god that has not noticed he is dead."
        case "shadow_realm":
            return "The city was built around this gate, and nobody wrote down why. Those who go through say the streets on the other side are the same ones, only everyone has turned to look at you. Nyxul knows your name already. He learned it the first time you threw the dice."
        default:
            return "Nobody who came back agreed on what is down there."
        }
    }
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
