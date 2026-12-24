import SwiftUI

/// Modal sheet showing loot item details when tapped from boss card
struct LootPreviewSheet: View {
    let loot: LootPreview
    /// The boss that holds it.
    var boss: BossInfo? = nil
    let onClose: () -> Void

    @Environment(AppState.self) private var appState

    private var fit: LootFit? { loot.isTrophy ? LootJudge(appState)?.fit(of: loot) : nil }
    private var worn: Item? { loot.isTrophy ? LootJudge(appState)?.worn(for: loot) : nil }

    private var rarityColor: Color {
        DarkFantasyTheme.rarityColor(for: loot.rarity)
    }

    var body: some View {
        ZStack {
            // Backdrop
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()
                .onTapGesture { onClose() }

            VStack(spacing: 0) {
                // Header
                HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                    // Item image — unified ItemCardView
                    ItemCardView(loot: loot, context: .preview) { }
                        .frame(width: LayoutConstants.itemCardSize, height: LayoutConstants.itemCardSize)

                    // Info
                    VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                        Text(loot.name)
                            .font(DarkFantasyTheme.cardTitle)
                            .foregroundStyle(rarityColor)
                            .lineLimit(2)

                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text(loot.rarity.rawValue.capitalized)
                                .font(DarkFantasyTheme.body.weight(.semibold))
                                .foregroundStyle(rarityColor)
                                .padding(.horizontal, LayoutConstants.spaceXS)
                                .padding(.vertical, LayoutConstants.space2XS)
                                .background(
                                    Capsule().fill(rarityColor.opacity(0.15))
                                )
                                .overlay(
                                    Capsule().stroke(rarityColor.opacity(0.4), lineWidth: 1)
                                )
                        }

                        if let kind = loot.kindLine {
                            Text(kind)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)
                        }
                    }

                    Spacer(minLength: 0)

                    // Close button
                    Button { onClose() } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.closeButton)
                    .accessibilityLabel("Close loot preview")
                }
                .padding(LayoutConstants.cardPadding)

                // Divider
                Rectangle()
                    .fill(DarkFantasyTheme.borderSubtle)
                    .frame(height: 1)

                // Drop info section
                VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image("ui-dice")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 14)
                        Text("Drop Info")
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                            .tracking(1.2)
                    }

                    HStack {
                        Text(loot.chance == nil ? "Amount" : "Drop chance")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                        Spacer()
                        Text(loot.chanceText ?? loot.detail)
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }

                    details
                }
                .padding(LayoutConstants.cardPadding)

                verdict

                // Description
                if let blurb {
                    Rectangle()
                        .fill(DarkFantasyTheme.borderSubtle)
                        .frame(height: 1)

                    Text(blurb)
                        .font(DarkFantasyTheme.body.italic())
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(LayoutConstants.cardPadding)
                }
            }
            .background(
                RadialGlowBackground(
                    baseColor: DarkFantasyTheme.bgSecondary,
                    glowColor: DarkFantasyTheme.bgTertiary,
                    glowIntensity: 0.4,
                    cornerRadius: LayoutConstants.modalRadius
                )
            )
            .surfaceLighting(cornerRadius: LayoutConstants.modalRadius, topHighlight: 0.08, bottomShadow: 0.14)
            .innerBorder(cornerRadius: LayoutConstants.modalRadius - 3, inset: 3, color: rarityColor.opacity(0.12))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.modalRadius)
                    .stroke(rarityColor.opacity(0.5), lineWidth: 2)
            )
            .cornerBrackets(color: rarityColor.opacity(0.5), length: 18, thickness: 2.0)
            .cornerDiamonds(color: rarityColor.opacity(0.4), size: 6)
            .shadow(color: rarityColor.opacity(0.18), radius: 10, y: 0)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 32, y: 8)
            .padding(.horizontal, LayoutConstants.screenPadding)
            .frame(maxHeight: UIScreen.main.bounds.height * 0.75)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Who holds it, and its stats against the worn piece.
    @ViewBuilder
    private var details: some View {
        if let boss {
            HStack {
                Text("Dropped by")
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer()
                Text("\(boss.id). \(boss.name)")
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
            }
            .font(DarkFantasyTheme.body)
        }

        ForEach(statLines, id: \.name) { stat in
            HStack {
                Text(stat.name)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer()
                if stat.value > 0 {
                    Text("+\(stat.value)")
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                }
                // Against the piece in that slot now.
                if worn != nil, stat.change != 0 {
                    Text(stat.change > 0 ? "(+\(stat.change))" : "(\(stat.change))")
                        .foregroundStyle(stat.change > 0 ? DarkFantasyTheme.textStatusGood : DarkFantasyTheme.textDanger)
                }
            }
            .font(DarkFantasyTheme.body)
        }
    }

    /// Does it suit the hero.
    @ViewBuilder
    private var verdict: some View {
        if let fit {
            Rectangle()
                .fill(DarkFantasyTheme.borderSubtle)
                .frame(height: 1)

            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(fit.short)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(fit.ink)
                Text(worn.map { "Worn now: \($0.displayName)" } ?? "Nothing worn in this slot")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(LayoutConstants.cardPadding)
        }
    }

    private struct StatLine {
        let name: String
        let value: Int
        let change: Int
    }

    /// Its stats, then the ones the worn piece has and it lacks.
    private var statLines: [StatLine] {
        let new: [String: Int] = loot.stats
        let old: [String: Int] = (worn?.effectiveStats ?? [:]).filter { $0.value != 0 }
        let keys: [String] = Set(new.keys).union(old.keys).sorted()
        let lines: [StatLine] = keys.map { key in
            let value = new[key] ?? 0
            return StatLine(name: Item.statLabels[key] ?? key.capitalized, value: value, change: value - (old[key] ?? 0))
        }
        return lines.sorted { a, b in a.value == b.value ? a.name < b.name : a.value > b.value }
    }

    private var blurb: String? {
        loot.isRandomGear
            ? "Gear for your level and class. Luck raises the chance. When nothing suits you, a shard drops instead."
            : loot.blurb
    }
}

// MARK: - Does it suit the hero

/// The answer to "is it any good to me" for a drop.
enum LootFit: Equatable {
    /// Another class's gear, by its lock or by its stats.
    case foreign(String)
    /// The hero is below its level.
    case later(level: Int, isUpgrade: Bool)
    case upgrade
    case weaker

    /// Wearable now or later, and better than what is worn.
    var isUpgrade: Bool {
        switch self {
        case .upgrade: return true
        case .later(_, let isUpgrade): return isUpgrade
        case .foreign, .weaker: return false
        }
    }

    var short: String {
        switch self {
        case .foreign(let why): return why
        case .later(let level, let isUpgrade): return "\(isUpgrade ? "Suits you" : "Wearable") from level \(level)"
        case .upgrade: return "Better than yours"
        case .weaker: return "Weaker than yours"
        }
    }

    var ink: Color {
        switch self {
        case .foreign: return DarkFantasyTheme.textDanger
        case .later: return DarkFantasyTheme.textWarning
        case .upgrade: return DarkFantasyTheme.textStatusGood
        case .weaker: return DarkFantasyTheme.textSecondary
        }
    }
}

/// Weighs a drop for the hero on screen. Same class matrix and level rule as
/// the server's equip; a stat that does nothing for the class counts for
/// nothing, so a wand is no upgrade for a warrior however big its numbers.
@MainActor
struct LootJudge {
    private let hero: Character
    private let inventory: [Item]

    /// nil until the hero and his bag are loaded.
    init?(_ appState: AppState) {
        guard let hero = appState.currentCharacter, let inventory = appState.cachedInventory else { return nil }
        self.hero = hero
        self.inventory = inventory
    }

    func worn(for loot: LootPreview) -> Item? {
        inventory.first { $0.isEquipped == true && $0.itemType.rawValue == loot.itemTypeRaw }
    }

    func fit(of loot: LootPreview) -> LootFit {
        if !Character.canWear(characterClass: hero.characterClass.rawValue, restriction: loot.classRestriction) {
            return .foreign("\((loot.classRestriction ?? "").capitalized) only")
        }
        // Its biggest number does nothing for him; a weapon has to hit with his stat.
        if let top = loot.stats.max(by: { $0.value < $1.value })?.key,
           idleStats.contains(top) || (loot.itemTypeRaw == "weapon" && Self.damageStats.contains(top) && top != damageStat) {
            switch top {
            case "int": return .foreign("Made for a mage")
            case "agi": return .foreign("Made for a rogue")
            default: return .foreign("Made for a warrior or a tank")
            }
        }
        let isUpgrade = power(loot.stats) > power(worn(for: loot)?.effectiveStats ?? [:])
        if let level = loot.level, hero.gearLevel < level { return .later(level: level, isUpgrade: isUpgrade) }
        return isUpgrade ? .upgrade : .weaker
    }

    private static let damageStats: Set<String> = ["str", "agi", "int"]

    private var damageStat: String {
        switch hero.characterClass {
        case .warrior, .tank: return "str"
        case .rogue: return "agi"
        case .mage: return "int"
        }
    }

    /// Damage stats of other classes (backend combat.ts: warrior and tank hit
    /// with STR, rogue with AGI, mage with INT). AGI also dodges and crits, so
    /// it is never idle.
    private var idleStats: Set<String> {
        switch hero.characterClass {
        case .warrior, .tank: return ["int"]
        case .rogue: return ["str", "int"]
        case .mage: return ["str"]
        }
    }

    /// The server's weights (item-balance.ts, DEFAULT_POWER_STAT_WEIGHTS).
    private static let weights: [String: Double] = [
        "str": 1, "agi": 1, "int": 1, "vit": 0.8, "end": 0.7, "wis": 0.7, "luk": 0.5, "cha": 0.3,
    ]

    private func power(_ stats: [String: Int]) -> Double {
        stats.reduce(0) { sum, stat in
            idleStats.contains(stat.key) ? sum : sum + Double(stat.value) * (Self.weights[stat.key] ?? 0)
        }
    }
}

extension LootPreview {
    /// "Weapon · Level 6"
    var kindLine: String? {
        guard isTrophy else { return nil }
        return [itemTypeRaw.capitalized, level.map { "Level \($0)" }].compactMap { $0 }.joined(separator: " · ")
    }
}
