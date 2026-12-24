import SwiftUI

// Another player's profile, the part you see first (2026-12-24, Art: "he should
// walk in and be blown away: look at the rival's gear, his avatar, what
// background, what frame"). The rival stands large in the frame he wears, his
// hall is the room behind the whole screen, his gear hangs on both sides.

/// The rival in his frame with his gear on both sides. A rival who wears nothing
/// gets the whole width instead of ten empty sockets.
struct RivalStage: View {
    let profile: OpponentProfile
    let onTapItem: (Item) -> Void

    private static let left = ["helmet", "chest", "legs", "weapon", "ring"]
    private static let right = ["amulet", "gloves", "boots", "relic", "belt"]

    private var gear: [Item] { profile.equipment ?? [] }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            if gear.isEmpty {
                hero(width: LayoutConstants.rivalHeroAloneWidth, aspect: LayoutConstants.rivalHeroAloneAspect)
                Text("Wears no gear. Fights bare-handed.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderName)
                    .subtleShadow()
            } else {
                HStack(alignment: .center, spacing: LayoutConstants.spaceXS) {
                    column(Self.left)
                    hero(width: LayoutConstants.rivalHeroWidth, aspect: LayoutConstants.rivalHeroAspect)
                        .frame(maxWidth: .infinity)
                    column(Self.right)
                }
            }
            wardrobe
        }
    }

    private func hero(width: CGFloat, aspect: CGFloat) -> some View {
        HeroDollPortrait(
            name: profile.characterName,
            characterClass: profile.characterClass,
            avatar: profile.avatar,
            level: profile.level,
            frameKey: profile.portraitFrameKey,
            prestige: profile.prestigeLevel,
            seed: profile.id,
            hall: profile.heroHallKey,
            size: CGSize(width: width, height: width * aspect)
        ) {
            CharacterPortraitRankInfo(rank: profile.pvpRank, rating: profile.pvpRating)
        }
    }

    // MARK: - Gear

    private func column(_ slots: [String]) -> some View {
        VStack(spacing: LayoutConstants.inventoryRowGap) {
            ForEach(slots, id: \.self) { slot($0) }
        }
    }

    @ViewBuilder
    private func slot(_ key: String) -> some View {
        let side = LayoutConstants.rivalSlot
        let socket = EquipmentViewModel.slotAssets[key]
        if let item = gear.worn(in: key) {
            ItemCardView(item: item, context: .equipment(slotAsset: socket)) { onTapItem(item) }
                .frame(width: side, height: side)
        } else {
            ItemCardView(
                rarity: .common, imageKey: nil, imageUrl: nil, fallbackIcon: "",
                context: .equipment(slotAsset: socket)
            ) { }
            .frame(width: side, height: side)
            .opacity(0.6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // MARK: - What he wears

    /// The hall and the frame by name: what a player buys has to be seen.
    private var wardrobe: some View {
        let hall = ForgedTag(text: "Hall: \(Self.title(profile.heroHallKey))", ink: DarkFantasyTheme.ladderName, height: 28)
        let frame = ForgedTag(text: "Frame: \(Self.title(PortraitFrameArt.worn(profile.portraitFrameKey).key))", ink: DarkFantasyTheme.ladderName, height: 28)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: LayoutConstants.spaceSM) { hall; frame }
            VStack(spacing: LayoutConstants.spaceXS) { hall; frame }
        }
    }

    /// "war-chamber" → "War Chamber". The catalogs with the names are the
    /// owner's own requests; the keys say the same words.
    private static func title(_ key: String) -> String {
        key.replacingOccurrences(of: "-", with: " ").capitalized
    }
}

/// You against him, number by number, on one forged panel.
struct RivalComparison: View {
    struct Line: Identifiable {
        let icon: String?
        let name: String
        let mine: Double
        let theirs: Double
        var format: (Double) -> String = { "\(Int($0))" }
        var id: String { name }
    }

    let me: Character
    let rival: OpponentProfile

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                ArchPortrait(avatar: me.avatar, characterClass: me.characterClass, size: CGSize(width: 40, height: 46), seed: me.id)
                Text("You").foregroundStyle(DarkFantasyTheme.statWinInk)
                Spacer(minLength: LayoutConstants.spaceSM)
                Text(rival.characterName).foregroundStyle(DarkFantasyTheme.statLossInk)
                ArchPortrait(avatar: rival.avatar, characterClass: rival.characterClass, size: CGSize(width: 40, height: 46), seed: rival.id)
            }
            .font(DarkFantasyTheme.cardTitle)
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            ForgedDivider()
            ForEach(fight) { RivalComparisonRow(line: $0) }
            ForgedDivider()
            ForEach(stats) { RivalComparisonRow(line: $0) }
        }
        .padding(18)
        .forgedPanel()
    }

    private var fight: [Line] {
        let percent: (Double) -> String = { String(format: "%.1f%%", $0) }
        return [
            Line(icon: "icon-vitality", name: "Health", mine: Double(me.maxHp), theirs: Double(rival.maxHp)),
            Line(icon: "icon-sword", name: "Attack", mine: Double(me.attackPower), theirs: Double(rival.attackPower)),
            Line(icon: "icon-shield", name: "Armor", mine: Double(me.armor ?? 0), theirs: Double(rival.armor ?? 0)),
            Line(icon: "icon-magic", name: "Magic resist", mine: Double(me.magicResist ?? 0), theirs: Double(rival.magicResist ?? 0)),
            Line(icon: "icon-crit", name: "Crit", mine: me.critChance, theirs: rival.critChance, format: percent),
            Line(icon: "icon-agility", name: "Dodge", mine: me.dodgeChance, theirs: rival.dodgeChance, format: percent),
        ]
    }

    private var stats: [Line] {
        StatGroup.allCases.flatMap(\.stats).map { stat in
            Line(icon: stat.iconAsset, name: stat.fullName, mine: Double(mine(stat)), theirs: Double(rival.statValue(for: stat)))
        }
    }

    private func mine(_ stat: StatType) -> Int {
        switch stat {
        case .strength: me.strength ?? 0
        case .agility: me.agility ?? 0
        case .vitality: me.vitality ?? 0
        case .endurance: me.endurance ?? 0
        case .intelligence: me.intelligence ?? 0
        case .wisdom: me.wisdom ?? 0
        case .luck: me.luck ?? 0
        case .charisma: me.charisma ?? 0
        }
    }
}

/// Your number · what it is · his number, over a tug of war between the two.
private struct RivalComparisonRow: View {
    let line: RivalComparison.Line

    var body: some View {
        let sum = line.mine + line.theirs
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceXS) {
                number(line.mine, wins: line.mine > line.theirs, ink: DarkFantasyTheme.statWinInk, side: .leading)
                HStack(spacing: LayoutConstants.spaceXS) {
                    if let icon = line.icon {
                        Image(decorative: icon)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 22, height: 22)
                    }
                    Text(line.name)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.statNameInk)
                }
                .fixedSize()
                number(line.theirs, wins: line.theirs > line.mine, ink: DarkFantasyTheme.statLossInk, side: .trailing)
            }
            ForgedProgressBar(
                fraction: sum > 0 ? line.mine / sum : 0.5,
                height: 16,
                tint: DarkFantasyTheme.success,
                restTint: DarkFantasyTheme.danger
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(line.name): you \(line.format(line.mine)), rival \(line.format(line.theirs))")
    }

    private func number(_ value: Double, wins: Bool, ink: Color, side: Alignment) -> some View {
        Text(line.format(value))
            .font(DarkFantasyTheme.numeral)
            .monospacedDigit()
            .foregroundStyle(wins ? ink : DarkFantasyTheme.ladderSub)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: side)
    }
}
