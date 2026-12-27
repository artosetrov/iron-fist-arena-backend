import SwiftUI

/// The dungeon's page: a low banner of its living land with everything about the
/// place in one group, then a lair per boss (`BossLair`), his room with him in it,
/// and what he pays and drops. The story is in the Library: the Book in the banner's
/// corner opens the dungeon's page (Art, 2026-12-27; it was a Lore tab here).
/// Opens from the map card, the trail and the room.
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
    @State private var bookLink: LoreLink?

    // MARK: - Body

    var body: some View {
        ZStack {
            DarkFantasyTheme.livingDark
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    header
                    lairs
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
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.35),
                    .init(color: DarkFantasyTheme.livingDark, location: 0.98),
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(dungeon.name)
                        .font(DarkFantasyTheme.worldName)
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    HStack(spacing: LayoutConstants.spaceMD) {
                        fact("Level", "\(dungeon.minLevel)–\(dungeon.maxLevel)")
                        fact("Energy", "\(dungeon.energyCost)")
                        fact("Slain", "\(slainCount) of \(totalBosses)")
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    if let summary {
                        Text(summary.text)
                            .font(DarkFantasyTheme.worldLevel)
                            .foregroundStyle(summary.isGood ? DarkFantasyTheme.worldCleared : DarkFantasyTheme.worldInkClosed)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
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

    // MARK: - Lairs

    /// Ten painted lairs: only those near the screen are drawn.
    private var lairs: some View {
        LazyVStack(spacing: 0) {
            ForEach(dungeon.bosses) { boss in
                BossLair(boss: boss, dungeonId: dungeon.id, state: state(of: boss),
                         isKeeper: boss.id == totalBosses, onBook: { openBook(boss) }) {
                    spoils(of: boss)
                }
            }
        }
    }

    /// "4 items here beat what you wear." nil when the drops are not known.
    private var summary: (text: String, isGood: Bool)? {
        let items = dungeon.bosses.flatMap(\.trophies)
        guard !items.isEmpty else { return nil }
        // The bag is still loading: the line keeps its place, so the name does not jump.
        guard let judge = LootJudge(appState) else { return (" ", false) }
        let better = items.filter { judge.fit(of: $0).isUpgrade }.count
        switch better {
        case 0: return ("Nothing here beats what you wear.", false)
        case 1: return ("1 item here beats what you wear.", true)
        default: return ("\(better) items here beat what you wear.", true)
        }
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

    private static let bannerHeight: CGFloat = 216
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
