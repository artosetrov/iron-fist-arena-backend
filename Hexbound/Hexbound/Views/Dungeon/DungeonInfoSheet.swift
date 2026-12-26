import SwiftUI

/// The dungeon's page: its trail as a banner with the name, level / energy /
/// bosses on forged tags, then two tabs (Art, 2026-12-24). Loot: a card per
/// boss with his picture, and under it what he pays and drops, the items as
/// the shop's squares marked better or worse than what is worn (Art, 2026-12-25).
/// Lore: the place's story on parchment and everyone who waits inside. Opens
/// from the map card, the trail and the boss room.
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

    // MARK: - Body

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgDungeonGradient
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: LayoutConstants.sectionGap) {
                    header
                    tagsRow
                    TabSwitcher(tabs: ["LOOT", "LORE"], selectedIndex: $tab)
                    if tab == 0 {
                        lootSection
                    } else {
                        loreSection
                        residents
                    }
                    Spacer(minLength: onEnter != nil ? 120 : LayoutConstants.spaceLG)
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, LayoutConstants.spaceMD)
            }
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
        // The verdicts compare with what the hero wears.
        .task {
            if appState.cachedInventory == nil {
                _ = await InventoryService(appState: appState).loadInventory()
            }
        }
    }

    // MARK: - Header (canvas board Б6, 2026-12-20)

    /// The dungeon's painted trail as a banner, its name over the foot of it.
    private var header: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let trail = DungeonTrailConfig.config(for: dungeon.id)?.background, UIImage(named: trail) != nil {
                    Image(trail)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                } else {
                    themeColor.opacity(0.25)
                }
            }
            .frame(height: Self.bannerHeight)
            .frame(maxWidth: .infinity)
            .clipped()
            .overlay {
                LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.92)],
                               startPoint: .center, endPoint: .bottom)
            }
            .accessibilityHidden(true)

            Text(dungeon.name)
                .font(DarkFantasyTheme.title)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, LayoutConstants.spaceMD)
                .padding(.bottom, LayoutConstants.spaceMS)
        }
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
        .padding(LayoutConstants.spaceSM)
        .background(ForgedPanel(small: true))
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.closeButton)
            .padding(LayoutConstants.spaceMS)
            .accessibilityLabel("Close dungeon info")
        }
    }

    private var tagsRow: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForgedTag(text: "LV \(dungeon.minLevel)–\(dungeon.maxLevel)", ink: DarkFantasyTheme.gold, height: 30)
            ForgedTag(text: "\(dungeon.energyCost) ENERGY", icon: "icon-stamina", ink: DarkFantasyTheme.xpRing, height: 30)
            ForgedTag(text: "\(min(defeatedCount, totalBosses))/\(totalBosses) BOSSES", ink: DarkFantasyTheme.textSecondary, height: 30)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Loot

    private var lootSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMD) {
            if let summary {
                Text(summary)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            // Ten painted lairs: only those near the screen are drawn.
            LazyVStack(spacing: LayoutConstants.spaceMD) {
                ForEach(dungeon.bosses) { bossCard($0) }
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
        loot.isRandomGear ? nil : dungeon.bosses.first { $0.loot.contains(loot) }
    }

    /// His picture, then gold, XP and the items.
    private func bossCard(_ boss: BossInfo) -> some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            bossPicture(boss)
            HStack(spacing: LayoutConstants.spaceLG) {
                payout(icon: "icon-gold", amount: LootPreview.bossGold(floor: boss.id), label: "gold",
                       ink: DarkFantasyTheme.goldBright)
                payout(icon: "icon-xp", amount: LootPreview.bossXP(floor: boss.id), label: "XP",
                       ink: DarkFantasyTheme.xpRing)
            }
            HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                ForEach(boss.trophies) { lootTile($0) }
                if let gear = boss.randomGear { lootTile(gear) }
            }
            .padding(.bottom, LayoutConstants.spaceXS)
        }
        .frame(maxWidth: .infinity)
        .padding(LayoutConstants.spaceSM)
        .background(ForgedPanel(small: true))
    }

    /// The boss in his own corner of the dungeon. Always lit: this page is for
    /// choosing whom to go after.
    private func bossPicture(_ boss: BossInfo) -> some View {
        ZStack(alignment: .bottom) {
            BossLairBackdrop(dungeonId: dungeon.id, bossIndex: boss.id)
            BossArtImage(boss: boss, kind: .full)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.bottom, LayoutConstants.spaceLG)
            LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.92)],
                           startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom)
            VStack(spacing: 0) {
                Text(boss.name)
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text("Boss \(boss.id) · Level \(boss.level)")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.bottom, LayoutConstants.spaceSM)
        }
        .frame(height: Self.pictureHeight)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
        .overlay(alignment: .topTrailing) {
            if state(of: boss) == .defeated {
                Image(decorative: "slot-seal-claimed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                    .padding(LayoutConstants.spaceSM)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(boss.name), boss \(boss.id), level \(boss.level)"
            + (state(of: boss) == .defeated ? ", defeated" : "")))
        .accessibilityAddTraits(.isHeader)
    }

    private func payout(icon: String, amount: String, label: String, ink: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(amount)
                .font(DarkFantasyTheme.dungeonChance)
                .foregroundStyle(ink)
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// The shop's square: the item, its mark against what is worn, its chance.
    /// The rest is on the card a tap opens.
    private func lootTile(_ loot: LootPreview) -> some View {
        let fit = loot.isTrophy ? LootJudge(appState)?.fit(of: loot) : nil
        return Button {
            HapticManager.light()
            withAnimation(MotionConstants.snappy) { openLoot = loot }
        } label: {
            VStack(spacing: LayoutConstants.space2XS) {
                LootSlot(loot: loot, side: Self.tileSide)
                    .overlay(alignment: .topTrailing) {
                        if let fit {
                            ItemSlotMark(kind: fit.mark, size: Self.tileSide * 0.34)
                                .offset(x: 5, y: -5)
                        }
                    }
                Text(loot.chanceText ?? "")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                if case .later(let level, _)? = fit {
                    Text("From lv \(level)")
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textWarning)
                }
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
                    Text(boss.description)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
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

    private static let bannerHeight: CGFloat = 150
    private static let pictureHeight: CGFloat = 210
    private static let tileSide: CGFloat = 76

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
