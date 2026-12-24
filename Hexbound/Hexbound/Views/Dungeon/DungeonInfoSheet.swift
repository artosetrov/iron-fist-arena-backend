import SwiftUI

/// The dungeon's sheet (canvas board Б6, 2026-12-20): its trail as a banner
/// with the name, level / energy / bosses on forged tags, your path as the
/// boss medallions, rewards on painted slots, the lore on parchment.
struct DungeonInfoSheet: View {

    let dungeon: DungeonInfo
    var defeatedCount: Int = 0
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

    // MARK: - Body

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgDungeonGradient
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: LayoutConstants.sectionGap) {
                    header
                    tagsRow
                    pathSection
                    lootSection
                    loreSection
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
                LootPreviewSheet(loot: openLoot) {
                    withAnimation(MotionConstants.snappy) { self.openLoot = nil }
                }
                .transition(.opacity)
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
            ForgedTag(text: "\(totalBosses) BOSSES", ink: DarkFantasyTheme.textSecondary, height: 30)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Your path

    private var pathSection: some View {
        let bosses = dungeon.bosses
        let done = min(defeatedCount, bosses.count)
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            StatGroupHeader("Your path")
            BossPathRow(
                bosses: bosses,
                state: { index in
                    index < done ? .defeated : (index == done ? .current : .locked)
                },
                selectedIndex: done
            ) { _ in }
            .allowsHitTesting(false)
            HStack {
                Text("\(done) of \(totalBosses) defeated")
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer(minLength: LayoutConstants.spaceSM)
                if let next = bosses[safe: done] {
                    Text("Next: ").foregroundStyle(DarkFantasyTheme.textSecondary)
                        + Text(next.name).foregroundStyle(DarkFantasyTheme.textPrimary).bold()
                } else {
                    Text("All cleared").foregroundStyle(DarkFantasyTheme.textStatusGood)
                }
            }
            .font(DarkFantasyTheme.body)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    // MARK: - Loot

    /// Every item of the dungeon with the boss that holds it and the chance the
    /// server rolls (Art, 2026-12-24: "show what drops in the dungeon").
    private var lootSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            StatGroupHeader("Loot")
            ForEach(dungeon.bosses) { boss in
                ForEach(boss.trophies) { loot in
                    lootRow(loot, from: "Boss \(boss.id) · \(boss.name)")
                }
            }
            if let gear = dungeon.bosses.first?.randomGear, let last = dungeon.bosses.last?.randomGear {
                lootRow(gear, from: "Any boss · \(last.chanceText ?? "") from the last")
            }
        }
    }

    private func lootRow(_ loot: LootPreview, from boss: String) -> some View {
        Button {
            HapticManager.light()
            withAnimation(MotionConstants.snappy) { openLoot = loot }
        } label: {
            HStack(spacing: LayoutConstants.spaceMS) {
                LootSlot(loot: loot, side: 52)
                VStack(alignment: .leading, spacing: 0) {
                    Text(loot.name)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(loot.isRandomGear ? DarkFantasyTheme.textPrimary : loot.rarity.color)
                    Text(boss)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                Text(loot.chanceText ?? "")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .fixedSize()
            }
            .padding(.leading, LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceXS + 2)
            .background(ForgedPanel(small: true))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(loot.name), \(loot.chanceText ?? ""), \(boss)"))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Lore

    private var loreSection: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            StatGroupHeader("Lore")
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                Text(dungeon.description)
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

    // MARK: - Extended Lore

    private var extendedLore: String {
        switch dungeon.id {
        case "training_camp":
            return "Generations of warriors have trained here, their sweat and blood seeping into the very stones. The arena's current master, the Arena Warden, tests all who seek to prove themselves worthy of entering the deeper dungeons. Only those who conquer all ten trials may advance to face the true horrors that await below."
        case "desecrated_catacombs":
            return "The catacombs were once a sacred burial ground for the noble houses of the old kingdom. When the Lich King Verath rose from death, he corrupted the sacred wards and turned the dead against the living. Now the tunnels writhe with restless spirits and undead horrors, all serving the will of their skeletal overlord."
        case "volcanic_forge":
            return "Long ago, the dwarven smiths of the Molten Clan built their greatest forge within the heart of an active volcano. When the mountain erupted, the forge absorbed the primal fire, creating a self-sustaining inferno. The creatures within have been tempered by millennia of heat, making them nearly indestructible. At its core, Pyrox the Eternal burns with the fury of creation itself."
        default:
            return "A dangerous place filled with powerful enemies and valuable treasure."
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
